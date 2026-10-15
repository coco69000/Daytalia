// lib/inscription_page.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'main.dart'; // Import pour accéder à HomeBarrePage
import 'l10n/app_localizations.dart';
import 'services/legal_service.dart';

enum AuthFlow {
  phoneInput,
  otpVerification,
  newUserInfo,
  changeNumber_EnterOld,
  changeNumber_EnterNew,
  changeNumber_VerifyNew,
  recoveryInfo,
}

class InscriptionPage extends StatefulWidget {
  final AuthFlow initialFlow;

  const InscriptionPage({super.key, this.initialFlow = AuthFlow.phoneInput});

  @override
  _InscriptionPageState createState() => _InscriptionPageState();
}

class _InscriptionPageState extends State<InscriptionPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final RegExp _e164PhonePattern = RegExp(r'^\+[1-9]\d{7,14}$');

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _firstNameController = TextEditingController(); // Prénom
  final _lastNameController = TextEditingController();  // Nom
  final _usernameController = TextEditingController();
  final _otpController = TextEditingController();

  AuthFlow _currentFlow = AuthFlow.phoneInput;
  bool _isLoading = false;
  bool _isCheckingUsername = false;
  String? _verificationId;
  bool _isExistingUser = false;
  String _usernameError = '';
  String _phoneNumber = '';
  String _countryISOCode = 'FR';
  String _oldPhoneNumber = '';
  String _newPhoneNumber = '';
  DateTime? _birthDate;
  final _birthDateController = TextEditingController();
  String? _recoveryUserUid;
  Map<String, dynamic>? _recoveryUserData;
  File? _profileImage;
  double _qualityOfLife = 50.0;
  bool _acceptTerms = false;

  @override
  void initState() {
    super.initState();
    _currentFlow = widget.initialFlow;
    if (_auth.currentUser != null && _currentFlow == AuthFlow.phoneInput) {
      _currentFlow = AuthFlow.newUserInfo;
    }
    if (_phoneNumber.isEmpty && _auth.currentUser?.phoneNumber != null) {
      _phoneNumber = _auth.currentUser!.phoneNumber!;
    }
    debugPrint('[AUTH] InscriptionPage initState with initialFlow=$_currentFlow, phone=$_phoneNumber');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _otpController.dispose();
    _birthDateController.dispose();
    super.dispose();
  }

  void _resetToStart() {
    debugPrint('[AUTH] Reset flow to start');
    if (_auth.currentUser != null) {
      _auth.signOut();
    }
    setState(() {
      _currentFlow = AuthFlow.phoneInput;
      _isLoading = false;
      _verificationId = null;
      _otpController.clear();
      _nameController.clear();
      _firstNameController.clear();
      _lastNameController.clear();
      _phoneNumber = '';
      _oldPhoneNumber = '';
      _newPhoneNumber = '';
      _birthDate = null;
      _birthDateController.clear();
      _recoveryUserUid = null;
      _recoveryUserData = null;
      _isExistingUser = false;
    });
  }

  Future<void> _selectBirthDate() async {
    final initialDate = _birthDate ?? DateTime(1995, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      helpText: AppLocalizations.of(context)?.authChooseBirthdate ?? 'Choisissez votre date de naissance',
    );

    if (picked != null && mounted) {
      setState(() {
        _birthDate = picked;
        _birthDateController.text = DateFormat('dd/MM/yyyy').format(picked);
      });
    }
  }

  Future<void> _sendOtp({
    required String phoneNumber,
    required AuthFlow nextFlow,
  }) async {
    final normalizedPhoneNumber = _normalizePhoneNumber(phoneNumber);
    debugPrint('[AUTH] _sendOtp requested: raw=$phoneNumber normalized=$normalizedPhoneNumber nextFlow=$nextFlow');
    if (!_isValidE164PhoneNumber(normalizedPhoneNumber)) {
      debugPrint('[AUTH] _sendOtp aborted: invalid E164 number');
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n?.authInvalidPhoneFormat ??
                  'Le numéro de téléphone doit être au format international, par exemple +33612345678.',
            ),
          ),
        );
      }
      return;
    }

    setState(() => _isLoading = true);
    debugPrint('[AUTH] _sendOtp calling verifyPhoneNumber');

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: normalizedPhoneNumber,
        verificationCompleted: (credential) async {
          debugPrint('[AUTH] verificationCompleted triggered');
          if (!mounted) return;
          await _signInAndNavigate(credential);
          if (mounted) setState(() => _isLoading = false);
        },
        verificationFailed: (FirebaseAuthException e) {
          if (!mounted) return;
          debugPrint('[AUTH] verificationFailed: ${e.code} — ${e.message}');
          setState(() => _isLoading = false);
          final errPrefix = AppLocalizations.of(context)?.authErrorPrefix ?? 'Erreur :';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$errPrefix ${e.message ?? e.code}'),
              duration: const Duration(seconds: 6),
            ),
          );
        },
        codeSent: (verificationId, resendToken) {
          if (!mounted) return;
          debugPrint('[AUTH] codeSent: verificationId=$verificationId resendToken=$resendToken');
          setState(() {
            _verificationId = verificationId;
            _currentFlow = nextFlow;
            _isLoading = false;
          });
        },
        codeAutoRetrievalTimeout: (verificationId) {
          debugPrint('[AUTH] codeAutoRetrievalTimeout: verificationId=$verificationId');
          if (mounted) _verificationId = verificationId;
        },
      );
      debugPrint('[AUTH] verifyPhoneNumber returned without throwing');
    } catch (e) {
      debugPrint('[AUTH] _sendOtp error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _verifyOtpAndProceed() async {
    debugPrint('[AUTH] _verifyOtpAndProceed called, flow=$_currentFlow');
    if (_otpController.text.isEmpty || _verificationId == null) return;
    setState(() => _isLoading = true);

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: _otpController.text,
      );
      if (_currentFlow == AuthFlow.otpVerification) {
        debugPrint('[AUTH] OTP flow: signing in with credential');
        await _signInAndNavigate(credential);
      } else if (_currentFlow == AuthFlow.changeNumber_VerifyNew) {
        debugPrint('[AUTH] OTP flow: change number verification path');
        if (mounted) {
          setState(() {
            _currentFlow = AuthFlow.recoveryInfo;
            _nameController.text =
                (_recoveryUserData?['name'] as String? ?? '').trim();
            _usernameController.text =
                (_recoveryUserData?['username'] as String? ?? '').trim();
            final birthValue = _recoveryUserData?['birthDate'];
            if (birthValue is Timestamp) {
              _birthDate = birthValue.toDate();
              _birthDateController.text = DateFormat(
                'dd/MM/yyyy',
              ).format(_birthDate!);
            }
          });
        }
      }
    } catch (e) {
      debugPrint('[AUTH] _verifyOtpAndProceed error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authOtpInvalidOrExpired ??
                'Code OTP invalide ou expiré.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _checkPhoneAndSendOtp() async {
    debugPrint('[AUTH] _checkPhoneAndSendOtp called with phone=$_phoneNumber');
    if (_phoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authEnterPhonePrompt ??
                'Veuillez entrer votre numéro de téléphone.',
          ),
        ),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      debugPrint('[AUTH] Searching Firestore for phoneNumber=$_phoneNumber');
      final userQuery =
          await _firestore
              .collection('users')
              .where('phoneNumber', isEqualTo: _phoneNumber)
              .limit(1)
              .get();
      debugPrint('[AUTH] Firestore result: ${userQuery.docs.length} doc(s) found');
      setState(() {
        _isExistingUser = userQuery.docs.isNotEmpty;
      });
    } catch (e) {
      debugPrint('[AUTH] Firestore query error: $e');
      setState(() => _isExistingUser = false);
    }
    await _sendOtp(
      phoneNumber: _phoneNumber,
      nextFlow: AuthFlow.otpVerification,
    );
  }

  Future<void> _checkRecoveryOldNumber() async {
    if (_oldPhoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authEnterOldPhonePrompt ??
                'Veuillez entrer votre ancien numéro.',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final userQuery =
          await _firestore
              .collection('users')
              .where('phoneNumber', isEqualTo: _oldPhoneNumber)
              .limit(1)
              .get();

      if (userQuery.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.authNoAccountFoundOldPhone ??
                  'Aucun compte trouvé avec cet ancien numéro.',
            ),
          ),
        );
        return;
      }

      final doc = userQuery.docs.first;
      setState(() {
        _recoveryUserUid = doc.id;
        _recoveryUserData = doc.data();
        _currentFlow = AuthFlow.changeNumber_EnterNew;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authErrorOccurred ??
                'Une erreur est survenue.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _normalizePhoneNumber(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return trimmed;
    }

    final compacted = trimmed.replaceAll(RegExp(r'[\s\-()\.]+'), '');
    return compacted.startsWith('+') ? compacted : '+$compacted';
  }

  bool _isValidE164PhoneNumber(String value) {
    return _e164PhonePattern.hasMatch(value);
  }

  Future<void> _signInAndNavigate(PhoneAuthCredential credential) async {
    try {
      final userCredential = await _auth.signInWithCredential(credential);
      print('signInWithCredential OK: uid=${userCredential.user?.uid}');
      if (!mounted) return;
      if (!_isExistingUser) {
        setState(() {
          _isLoading = false;
          _currentFlow = AuthFlow.newUserInfo;
          if (_phoneNumber.isEmpty && userCredential.user?.phoneNumber != null) {
            _phoneNumber = userCredential.user!.phoneNumber!;
          }
        });
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeBarrePage()),
          (_) => false,
        );
      }
    } catch (e) {
      print('signInWithCredential error: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
      final failPrefix = AppLocalizations.of(context)?.authLoginFailedPrefix ?? 'Connexion échouée :';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$failPrefix $e'),
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  Future<void> _pickImage() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
    );
    if (pickedFile != null) {
      setState(() => _profileImage = File(pickedFile.path));
    }
  }

  Future<String> _uploadProfilePicture(String uid) async {
    if (_profileImage == null) return '';
    try {
      debugPrint('[AUTH] Uploading profile picture for uid=$uid');
      final ref = FirebaseStorage.instance
          .ref()
          .child('profile_pictures')
          .child('$uid.jpg');
      await ref.putFile(_profileImage!);
      debugPrint('[AUTH] Profile picture upload completed for uid=$uid');
      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint("[AUTH] Erreur d'upload d'image: $e");
      return '';
    }
  }

  List<String> _generateSearchKeywords(String username, String name) {
    final Set<String> keywords = {};
    void addSubstrings(String input) {
      final clean = input.toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '').trim();
      for (int i = 1; i <= clean.length; i++) {
        keywords.add(clean.substring(0, i));
      }
      final words = clean.split(RegExp(r'\s+'));
      for (final word in words) {
        for (int i = 1; i <= word.length; i++) {
          keywords.add(word.substring(0, i));
        }
      }
    }
    addSubstrings(username);
    addSubstrings(name);
    return keywords.where((k) => k.isNotEmpty).toList();
  }

  Future<void> _createAccount() async {
    debugPrint('[AUTH] _createAccount called');

    // VÉRIFICATION OBLIGATOIRE DES CGU / CONFIDENTIALITÉ (Apple UGC & RGPD)
    if (!_acceptTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authMustAcceptTerms ??
                'Vous devez accepter les Conditions d\'utilisation (EULA) et la Politique de confidentialité.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate() || _usernameError.isNotEmpty) return;
    setState(() => _isLoading = true);

    final user = _auth.currentUser;
    if (user == null) {
      debugPrint('[AUTH] _createAccount aborted: no current user');
      _resetToStart();
      return;
    }

    try {
      debugPrint('[AUTH] Creating profile for uid=${user.uid}');
      String profileImageUrl = await _uploadProfilePicture(user.uid);
      final batch = _firestore.batch();

      final userData = {
        'uid': user.uid,
        'phoneNumber': _phoneNumber.isNotEmpty ? _phoneNumber : (user.phoneNumber ?? ''),
        'firstName': _firstNameController.text.trim(),
        'lastName': _lastNameController.text.trim(),
        'name': '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}'.trim(),
        'username': _usernameController.text.toLowerCase().trim(),
        'searchKeywords': _generateSearchKeywords(
          _usernameController.text.trim(),
          '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}',
        ),
        'birthDate':
            _birthDate != null ? Timestamp.fromDate(_birthDate!) : null,
        'country': _countryISOCode,
        'createdAt': FieldValue.serverTimestamp(),
        'mondialPublicKey': false,
        'profileImageUrl': profileImageUrl,
        'qualiteDeVieActuelle': _qualityOfLife.toInt(),
        'qualityOfLife': _qualityOfLife.toInt(),
        'accountBlocked': false,
        'recoveryStatus': 'none',
        'notificationPrefs': {
          'post_amis': true,
          'demande_amis': true,
          'mentions_tags': true,
          'commentaires': true,
          'reactions': true,
          'amis_retour': true,
          'post_populaire': true,
          'recommandations': true,
          'memories': true,
        },
      };

      batch.set(_firestore.collection('users').doc(user.uid), userData);

      batch.set(
        _firestore
            .collection('usernames')
            .doc(_usernameController.text.toLowerCase().trim()),
        {'uid': user.uid},
      );

      await batch.commit();
      debugPrint('[AUTH] Account profile created and batch committed for uid=${user.uid}');

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeBarrePage()),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('[AUTH] _createAccount error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.authProfileCreationError ??
                  "Erreur lors de la création du profil.",
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitRecoveryRequest() async {
    if (!_formKey.currentState!.validate() || _birthDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authCompleteRequiredFields ??
                'Complétez tous les champs requis.',
          ),
        ),
      );
      return;
    }

    if (_recoveryUserUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authAccountToRecoverNotFound ??
                'Compte à récupérer introuvable.',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final requestData = {
        'oldUserUid': _recoveryUserUid,
        'oldPhoneNumber': _oldPhoneNumber,
        'newPhoneNumber': _newPhoneNumber,
        'name': _nameController.text.trim(),
        'username': _usernameController.text.toLowerCase().trim(),
        'birthDate': Timestamp.fromDate(_birthDate!),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      };

      await _firestore.collection('recovery_requests').add(requestData);
      await _sendRecoveryEmailDraft(requestData);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.authRecoveryRequestSent ??
                'Demande envoyée. Votre compte sera débloqué après validation Firebase.',
          ),
        ),
      );
      _resetToStart();
    } catch (e) {
      if (mounted) {
        final errPrefix = AppLocalizations.of(context)?.authRecoveryErrorPrefix ?? 'Erreur lors de l\'envoi de la demande :';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$errPrefix $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendRecoveryEmailDraft(Map<String, dynamic> requestData) async {
    final subject = Uri.encodeComponent(AppLocalizations.of(context)?.authRecoveryEmailSubject ?? 'Demande de récupération Daytalia');
    final body = Uri.encodeComponent(
      'Nouvelle demande de récupération Daytalia\n\n'
      'UID: ${requestData['oldUserUid']}\n'
      'Ancien numéro: ${requestData['oldPhoneNumber']}\n'
      'Nouveau numéro: ${requestData['newPhoneNumber']}\n'
      'Nom Prénom: ${requestData['name']}\n'
      'Pseudo: ${requestData['username']}\n'
      'Date de naissance: ${DateFormat('dd/MM/yyyy').format(_birthDate!)}\n',
    );
    final uri = Uri.parse(
      'mailto:corentinparrel2@gmail.com?subject=$subject&body=$body',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _checkUsername(String username) async {
    if (username.length < 3) return;
    setState(() => _isCheckingUsername = true);
    final doc =
        await _firestore
            .collection('usernames')
            .doc(username.toLowerCase())
            .get();
    if (mounted) {
      setState(() {
        _usernameError = doc.exists ? (AppLocalizations.of(context)?.authUsernameTaken ?? 'Ce pseudo est déjà pris') : '';
        _isCheckingUsername = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode ? Colors.black : const Color(0xFFF8F9FA);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: _buildCurrentFlow(isDarkMode),
              ),
            ),
            if (_currentFlow != AuthFlow.phoneInput)
              Positioned(
                top: 10,
                left: 10,
                child: IconButton(
                  icon: Icon(
                    Icons.arrow_back,
                    color: isDarkMode ? Colors.white : Colors.black87,
                  ),
                  onPressed: _resetToStart,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentFlow(bool isDarkMode) {
    switch (_currentFlow) {
      case AuthFlow.phoneInput:
        return _buildPhoneInputUI(isDarkMode);
      case AuthFlow.otpVerification:
        return _buildOtpUI(isDarkMode: isDarkMode, phoneNumber: _phoneNumber);
      case AuthFlow.newUserInfo:
        return _buildNewUserInfoUI(isDarkMode);
      case AuthFlow.changeNumber_EnterOld:
        return _buildEnterPhoneUI(isDarkMode: isDarkMode, isOldNumber: true);
      case AuthFlow.changeNumber_EnterNew:
        return _buildEnterPhoneUI(isDarkMode: isDarkMode, isOldNumber: false);
      case AuthFlow.changeNumber_VerifyNew:
        return _buildOtpUI(
          isDarkMode: isDarkMode,
          phoneNumber: _newPhoneNumber,
        );
      case AuthFlow.recoveryInfo:
        return _buildRecoveryInfoUI(isDarkMode);
    }
  }

  Widget _buildPhoneInputUI(bool isDarkMode) {
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final subtitleColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final cardColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final themeColor = Theme.of(context).colorScheme.primary;
    final btnTextColor = Theme.of(context).colorScheme.onPrimary;

    return Container(
      constraints: const BoxConstraints(maxWidth: 520),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow:
            isDarkMode
                ? []
                : [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
      ),
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppLocalizations.of(context)?.authEnterPhoneTitle ??
                'Entrez votre numéro pour continuer',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context)?.authEnterPhoneSubtitle ??
                'Recevez un code pour vous connecter ou démarrer la création de votre compte.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),
          const SizedBox(height: 32),
          IntlPhoneField(
            style: TextStyle(color: textColor),
            dropdownTextStyle: TextStyle(color: textColor),
            dropdownIcon: Icon(Icons.arrow_drop_down, color: textColor),
            decoration: InputDecoration(
              labelText: AppLocalizations.of(context)?.authPhoneNumberLabel ?? 'Numéro de téléphone',
              labelStyle: TextStyle(color: subtitleColor),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color:
                      isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color:
                      isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: themeColor),
              ),
            ),
            initialCountryCode: 'FR',
            onChanged: (phone) {
              _phoneNumber = phone.completeNumber;
              _countryISOCode = phone.countryISOCode;
            },
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
                backgroundColor: themeColor,
              foregroundColor: btnTextColor,
              elevation: 0,
            ),
            onPressed: _isLoading ? null : _checkPhoneAndSendOtp,
            child:
                _isLoading
                    ? SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(
                        color: btnTextColor,
                        strokeWidth: 2,
                      ),
                    )
                    : Text(
                      AppLocalizations.of(context)?.authContinueBtn ?? 'Continuer',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
          ),
          const SizedBox(height: 16),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: subtitleColor),
            onPressed:
                () => setState(
                  () => _currentFlow = AuthFlow.changeNumber_EnterOld,
                ),
            child: Text(AppLocalizations.of(context)?.authRecoverAccountBtn ?? 'Récupérer mon compte'),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                "En continuant, vous confirmez avoir plus de 13 ans et accepter nos ",
                textAlign: TextAlign.center,
                style: TextStyle(color: subtitleColor, fontSize: 11, height: 1.3),
              ),
              GestureDetector(
                onTap: () => LegalService.openTerms(context),
                child: Text(
                  AppLocalizations.of(context)?.authTermsEula ?? "Conditions d'utilisation (EULA)",
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
              Text(
                AppLocalizations.of(context)?.authAndThe ?? " et la ",
                style: TextStyle(color: subtitleColor, fontSize: 11, height: 1.3),
              ),
              GestureDetector(
                onTap: () => LegalService.openPrivacy(context),
                child: Text(
                  AppLocalizations.of(context)?.authPrivacyPolicyLink ?? "Politique de confidentialité",
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
              Text(
                ".",
                style: TextStyle(color: subtitleColor, fontSize: 11, height: 1.3),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEnterPhoneUI({
    required bool isDarkMode,
    required bool isOldNumber,
  }) {
    final l10n = AppLocalizations.of(context);
    final hintText =
        isOldNumber
            ? (l10n?.authEnterOldNumberTitle ?? 'Entrez le numéro associé à votre compte')
            : (l10n?.authEnterNewNumberTitle ?? 'Entrez votre nouveau numéro');

    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final subtitleColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final cardColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final themeColor = Theme.of(context).colorScheme.primary;
    final btnTextColor = Theme.of(context).colorScheme.onPrimary;

    return Container(
      constraints: const BoxConstraints(maxWidth: 520),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow:
            isDarkMode
                ? []
                : [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
      ),
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            isOldNumber ? Icons.restore_rounded : Icons.verified_user_outlined,
            color: textColor,
            size: 48,
          ),
          const SizedBox(height: 24),
          Text(
            hintText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isOldNumber
                ? (l10n?.authOldNumberSubtitle ?? 'Nous allons identifier le compte associé à ce numéro.')
                : (l10n?.authNewNumberSubtitle ?? 'Nous allons envoyer un code sur votre nouveau numéro.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),
          const SizedBox(height: 32),
          IntlPhoneField(
            style: TextStyle(color: textColor),
            dropdownTextStyle: TextStyle(color: textColor),
            dropdownIcon: Icon(Icons.arrow_drop_down, color: textColor),
            decoration: InputDecoration(
              labelText: AppLocalizations.of(context)?.authPhoneNumberLabel ?? 'Numéro de téléphone',
              labelStyle: TextStyle(color: subtitleColor),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color:
                      isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color:
                      isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: themeColor),
              ),
            ),
            initialCountryCode: 'FR',
            onChanged: (phone) {
              if (isOldNumber) {
                _oldPhoneNumber = phone.completeNumber;
              } else {
                _newPhoneNumber = phone.completeNumber;
              }
            },
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
                backgroundColor: themeColor,
              foregroundColor: btnTextColor,
              elevation: 0,
            ),
            onPressed:
                _isLoading
                    ? null
                    : () async {
                      if (isOldNumber) {
                        await _checkRecoveryOldNumber();
                      } else {
                        if (_newPhoneNumber.isEmpty) return;
                        await _sendOtp(
                          phoneNumber: _newPhoneNumber,
                          nextFlow: AuthFlow.changeNumber_VerifyNew,
                        );
                      }
                    },
            child:
                _isLoading
                    ? SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(
                        color: btnTextColor,
                        strokeWidth: 2,
                      ),
                    )
                    : Text(
                      isOldNumber
                          ? (l10n?.authContinueBtn ?? 'Continuer')
                          : (l10n?.authSendCodeBtn ?? 'Envoyer le code'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpUI({required bool isDarkMode, required String phoneNumber}) {
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final subtitleColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final btnColor = isDarkMode ? Colors.white : Colors.black87;
    final btnTextColor = isDarkMode ? Colors.black : Colors.white;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${AppLocalizations.of(context)?.authOtpSentTo ?? 'Entrez le code envoyé au'}\n$phoneNumber',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, color: textColor),
        ),
        const SizedBox(height: 32),
        TextFormField(
          controller: _otpController,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            letterSpacing: 8,
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context)?.authVerificationCodeLabel ?? 'Code de vérification',
            labelStyle: TextStyle(
              color: subtitleColor,
              letterSpacing: 0,
              fontSize: 14,
              fontWeight: FontWeight.normal,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: btnColor),
            ),
          ),
        ),
        const SizedBox(height: 32),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            backgroundColor: btnColor,
            foregroundColor: btnTextColor,
            elevation: 0,
          ),
          onPressed: _isLoading ? null : _verifyOtpAndProceed,
          child:
              _isLoading
                  ? SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(
                      color: btnTextColor,
                      strokeWidth: 2,
                    ),
                  )
                  : Text(
                    AppLocalizations.of(context)?.authVerifyBtn ?? 'Vérifier',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
        ),
      ],
    );
  }

  Widget _buildRecoveryInfoUI(bool isDarkMode) {
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final subtitleColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final btnColor = isDarkMode ? Colors.white : Colors.black87;
    final btnTextColor = isDarkMode ? Colors.black : Colors.white;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppLocalizations.of(context)?.authFinalizeRecoveryTitle ?? 'Finalisez la récupération de votre compte',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context)?.authFinalizeRecoverySubtitle ??
                'Le nouveau numéro a été vérifié. Complétez les informations pour envoyer la demande de déblocage.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),
          const SizedBox(height: 32),
          _buildTextField(
            controller: _nameController,
            label: AppLocalizations.of(context)?.authFullNameLabel ?? 'Nom Prénom',
            icon: Icons.person_outline,
            isDarkMode: isDarkMode,
            validator:
                (v) =>
                    (v == null || v.trim().isEmpty)
                        ? (AppLocalizations.of(context)?.authFullNameRequired ?? 'Veuillez entrer votre nom et prénom')
                        : null,
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: _selectBirthDate,
            child: AbsorbPointer(
              child: _buildTextField(
                controller: _birthDateController,
                label: AppLocalizations.of(context)?.authBirthDateLabel ?? 'Date de naissance',
                icon: Icons.cake_outlined,
                isDarkMode: isDarkMode,
                validator:
                    (_) =>
                        _birthDate == null
                            ? (AppLocalizations.of(context)?.authBirthDateRequired ?? 'Veuillez choisir votre date de naissance')
                            : null,
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _usernameController,
            label: AppLocalizations.of(context)?.authUsernameLabel ?? 'Pseudo',
            icon: Icons.alternate_email,
            isDarkMode: isDarkMode,
            onChanged: _checkUsername,
            errorText: _usernameError.isEmpty ? null : _usernameError,
            suffixIcon:
                _isCheckingUsername
                    ? Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: btnColor,
                        ),
                      ),
                    )
                    : null,
            validator: (v) {
              final l10n = AppLocalizations.of(context);
              if (v == null || v.isEmpty) return l10n?.authUsernameRequired ?? 'Veuillez entrer un pseudo';
              if (v.length < 3)
                return l10n?.authUsernameMinLength ?? 'Le pseudo doit faire au moins 3 caractères';
              if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v))
                return l10n?.authUsernameInvalidFormat ?? 'Format invalide (lettres, chiffres, _ )';
              return null;
            },
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDarkMode ? Colors.grey.shade900 : Colors.grey.shade200,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              AppLocalizations.of(context)?.authRecoveryEmailNotice ??
                  'Votre demande sera envoyée à corentinparrel2@gmail.com et enregistrée dans Firebase en attente de validation.',
              style: TextStyle(color: subtitleColor, height: 1.4, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              backgroundColor: btnColor,
              foregroundColor: btnTextColor,
              elevation: 0,
            ),
            onPressed: _isLoading ? null : _submitRecoveryRequest,
            child:
                _isLoading
                    ? SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(
                        color: btnTextColor,
                        strokeWidth: 2,
                      ),
                    )
                    : Text(
                      AppLocalizations.of(context)?.authSendRecoveryRequestBtn ?? 'Envoyer ma demande',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewUserInfoUI(bool isDarkMode) {
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final subtitleColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final btnColor = isDarkMode ? Colors.white : Colors.black87;
    final btnTextColor = isDarkMode ? Colors.black : Colors.white;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppLocalizations.of(context)?.authFinalizeSignupTitle ?? 'Finalisez votre inscription',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context)?.authFinalizeSignupSubtitle ??
                'Créez votre profil pour personnaliser votre espace Daytalia.',
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),
          const SizedBox(height: 32),
          Center(
            child: GestureDetector(
              onTap: _pickImage,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 56,
                    backgroundColor:
                        isDarkMode
                            ? Colors.grey.shade800
                            : Colors.grey.shade200,
                    backgroundImage:
                        _profileImage != null
                            ? FileImage(_profileImage!)
                            : null,
                    child:
                        _profileImage == null
                            ? Icon(
                              Icons.person,
                              color:
                                  isDarkMode
                                      ? Colors.grey.shade600
                                      : Colors.grey.shade400,
                              size: 48,
                            )
                            : null,
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: btnColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDarkMode ? Colors.black : Colors.white,
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        Icons.camera_alt,
                        color: btnTextColor,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _firstNameController,
                  label: AppLocalizations.of(context)?.authFirstNameLabel ?? 'Prénom',
                  icon: Icons.person_outline,
                  isDarkMode: isDarkMode,
                  validator: (v) => (v == null || v.trim().isEmpty) ? (AppLocalizations.of(context)?.authRequiredField ?? 'Requis') : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _lastNameController,
                  label: AppLocalizations.of(context)?.authLastNameLabel ?? 'Nom',
                  icon: Icons.badge_outlined,
                  isDarkMode: isDarkMode,
                  validator: (v) => (v == null || v.trim().isEmpty) ? (AppLocalizations.of(context)?.authRequiredField ?? 'Requis') : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: _selectBirthDate,
            child: AbsorbPointer(
              child: _buildTextField(
                controller: _birthDateController,
                label: AppLocalizations.of(context)?.authBirthDateLabel ?? 'Date de naissance',
                icon: Icons.cake_outlined,
                isDarkMode: isDarkMode,
                validator:
                    (_) =>
                        _birthDate == null
                            ? (AppLocalizations.of(context)?.authBirthDateRequired ?? 'Veuillez choisir votre date de naissance')
                            : null,
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _usernameController,
            label: AppLocalizations.of(context)?.authUsernameLabel ?? 'Pseudo',
            icon: Icons.alternate_email,
            isDarkMode: isDarkMode,
            onChanged: _checkUsername,
            errorText: _usernameError.isEmpty ? null : _usernameError,
            suffixIcon:
                _isCheckingUsername
                    ? Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: btnColor,
                        ),
                      ),
                    )
                    : null,
            validator: (v) {
              final l10n = AppLocalizations.of(context);
              if (v == null || v.isEmpty) return l10n?.authUsernameRequired ?? 'Veuillez entrer un pseudo';
              if (v.length < 3)
                return l10n?.authUsernameMinLength ?? 'Le pseudo doit faire au moins 3 caractères';
              if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v))
                return l10n?.authUsernameInvalidFormat ?? 'Format invalide (lettres, chiffres, _ )';
              return null;
            },
          ),
          const SizedBox(height: 32),
          Text(
            "${AppLocalizations.of(context)?.authCurrentQualityOfLife ?? 'Votre qualité de vie actuelle :'} ${_qualityOfLife.toInt()}",
            style: TextStyle(
              fontSize: 16,
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: btnColor,
              inactiveTrackColor:
                  isDarkMode ? Colors.grey.shade800 : Colors.grey.shade300,
              thumbColor: btnColor,
              overlayColor: btnColor.withOpacity(0.2),
            ),
            child: Slider(
              value: _qualityOfLife,
              min: 0,
              max: 100,
              divisions: 100,
              label: _qualityOfLife.round().toString(),
              onChanged:
                  (double value) => setState(() => _qualityOfLife = value),
            ),
          ),
          const SizedBox(height: 24),

          // --- ACCEPTATION DES CONDITIONS GÉNÉRALES ET CONFIDENTIALITÉ ---
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Checkbox(
                value: _acceptTerms,
                activeColor: btnColor,
                checkColor: btnTextColor,
                onChanged: (val) {
                  setState(() => _acceptTerms = val ?? false);
                },
              ),
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      AppLocalizations.of(context)?.authAcceptPrefix ?? "J'accepte les ",
                      style: TextStyle(color: subtitleColor, fontSize: 13),
                    ),
                    GestureDetector(
                      onTap: () => LegalService.openTerms(context),
                      child: Text(
                        AppLocalizations.of(context)?.authTermsEula ?? "Conditions d'utilisation (EULA)",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    Text(
                      AppLocalizations.of(context)?.authAndThe ?? " et la ",
                      style: TextStyle(color: subtitleColor, fontSize: 13),
                    ),
                    GestureDetector(
                      onTap: () => LegalService.openPrivacy(context),
                      child: Text(
                        AppLocalizations.of(context)?.authPrivacyPolicyLink ?? "Politique de confidentialité",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              backgroundColor: btnColor,
              foregroundColor: btnTextColor,
              elevation: 0,
            ),
            onPressed: _isLoading ? null : _createAccount,
            child:
                _isLoading
                    ? SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(
                        color: btnTextColor,
                        strokeWidth: 2,
                      ),
                    )
                    : Text(
                      AppLocalizations.of(context)?.authFinishSignupBtn ?? "Terminer l'inscription",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDarkMode,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
    String? errorText,
    Widget? suffixIcon,
  }) {
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final subtitleColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final borderColor =
        isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300;
    final focusedColor = isDarkMode ? Colors.white : Colors.black87;

    return TextFormField(
      controller: controller,
      style: TextStyle(color: textColor),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: subtitleColor),
        prefixIcon: Icon(icon, color: subtitleColor),
        suffixIcon: suffixIcon,
        errorText: errorText,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: focusedColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.red),
        ),
      ),
      validator: validator,
      onChanged: onChanged,
    );
  }
}
