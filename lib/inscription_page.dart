// lib/inscription_page.dart

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'main.dart'; // Import pour accéder à HomeBarrePage
import 'l10n/app_localizations.dart';
import 'services/legal_service.dart';
import 'services/device_service.dart';

enum AuthFlow {
  phoneInput,
  otpVerification,
  newUserInfo,
  changeNumber_EnterOld,
  changeNumber_EnterNew,
  changeNumber_VerifyNew,
  recoveryInfo,
  emailInput, // NOUVEAU
  emailOtpVerify, // NOUVEAU
}

class InscriptionPage extends StatefulWidget {
  final AuthFlow initialFlow;

  const InscriptionPage({super.key, this.initialFlow = AuthFlow.phoneInput});

  @override
  _InscriptionPageState createState() => _InscriptionPageState();
}

class _InscriptionPageState extends State<InscriptionPage> {
  static const MethodChannel _smsConsentChannel = MethodChannel(
    'daytalia/sms_consent',
  );
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final RegExp _e164PhonePattern = RegExp(r'^\+[1-9]\d{7,14}$');

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _firstNameController = TextEditingController(); // Prénom
  final _lastNameController = TextEditingController(); // Nom
  final _usernameController = TextEditingController();
  final _otpController = TextEditingController();
  final _emailController = TextEditingController();
  final _emailOtpController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _useEmailPassword = false;
  bool _obscurePassword = true;

  AuthFlow _currentFlow = AuthFlow.phoneInput;
  bool _isLoading = false;
  bool _isVerifyingOtp = false;
  String? _pendingSmsCode;
  bool _isCheckingUsername = false;
  String? _verificationId;
  bool _isExistingUser = false;
  String _usernameError = '';
  String _phoneNumber = '';
  String _countryISOCode = 'FR';
  String _oldPhoneNumber = '';
  String _newPhoneNumber = '';
  bool _recoveryHasEmail = false;
  String? _recoveryMaskedEmail;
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
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _smsConsentChannel.setMethodCallHandler(_handleSmsConsentCallback);
    }
    debugPrint(
      '[AUTH] InscriptionPage initState with initialFlow=$_currentFlow, phone=$_phoneNumber',
    );
  }

  Future<dynamic> _handleSmsConsentCallback(MethodCall call) async {
    if (call.method == 'onSmsCodeReceived') {
      final raw = (call.arguments as String?)?.trim() ?? '';
      final code = raw.replaceAll(RegExp(r'\D'), '');
      debugPrint('[AUTH] SMS consent code received: ${code.length} digit(s)');
      if (!mounted || code.isEmpty) return;

      if (_verificationId == null) {
        _pendingSmsCode = code;
        return;
      }

      if (_currentFlow == AuthFlow.otpVerification ||
          _currentFlow == AuthFlow.changeNumber_VerifyNew) {
        setState(() {
          _otpController.text = code;
          _otpController.selection = TextSelection.fromPosition(
            TextPosition(offset: code.length),
          );
        });
        if (!_isLoading && !_isVerifyingOtp && _verificationId != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_isLoading && !_isVerifyingOtp) {
              _verifyOtpAndProceed();
            }
          });
        }
      }
    }
  }

  Future<void> _startSmsConsentListener() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _smsConsentChannel.invokeMethod<void>('startListening');
      debugPrint('[AUTH] SMS User Consent listener started');
    } catch (e) {
      debugPrint('[AUTH] Failed to start SMS User Consent listener: $e');
    }
  }

  Future<void> _stopSmsConsentListener() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _smsConsentChannel.invokeMethod<void>('stopListening');
    } catch (e) {
      debugPrint('[AUTH] Failed to stop SMS User Consent listener: $e');
    }
  }

  @override
  void dispose() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _smsConsentChannel.setMethodCallHandler(null);
      _stopSmsConsentListener();
    }
    _nameController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _otpController.dispose();
    _emailController.dispose();
    _emailOtpController.dispose();
    _passwordController.dispose();
    _birthDateController.dispose();
    super.dispose();
  }

  Future<void> _resetToStart() async {
    debugPrint('[AUTH] Reset flow to start');
    await _stopSmsConsentListener();
    if (_auth.currentUser != null) {
      await _auth.signOut();
    }
    if (!mounted) return;
    setState(() {
      _currentFlow = AuthFlow.phoneInput;
      _isLoading = false;
      _isVerifyingOtp = false;
      _pendingSmsCode = null;
      _verificationId = null;
      _otpController.clear();
      _nameController.clear();
      _firstNameController.clear();
      _lastNameController.clear();
      _usernameController.clear();
      _usernameError = '';
      _isCheckingUsername = false;
      _profileImage = null;
      _acceptTerms = false;
      _emailController.clear();
      _emailOtpController.clear();
      _passwordController.clear();
      _useEmailPassword = false;
      _obscurePassword = true;
      _phoneNumber = '';
      _oldPhoneNumber = '';
      _newPhoneNumber = '';
      _recoveryHasEmail = false;
      _recoveryMaskedEmail = null;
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
      helpText:
          AppLocalizations.of(context)?.authChooseBirthdate ??
          'Choisissez votre date de naissance',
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
    debugPrint(
      '[AUTH] _sendOtp requested: raw=$phoneNumber normalized=$normalizedPhoneNumber nextFlow=$nextFlow',
    );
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

    setState(() {
      _isLoading = true;
      _isVerifyingOtp = false;
      _pendingSmsCode = null;
    });
    debugPrint('[AUTH] _sendOtp calling verifyPhoneNumber');

    // Démarre l'écoute Android SMS User Consent avant l'envoi du SMS
    await _startSmsConsentListener();

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: normalizedPhoneNumber,
        // IMPORTANT : sur Android, timeout=0 désactive le BroadcastReceiver interne
        // de Firebase Auth (SMS_RETRIEVED) qui crashe avec un NullPointerException
        // (zzafu.zza / Matcher.reset(null)) quand SMS User Consent est actif.
        // Le remplissage automatique est géré proprement par SMS User Consent + AutofillHints.oneTimeCode.
        timeout:
            (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                ? Duration.zero
                : const Duration(seconds: 60),
        verificationCompleted: (credential) async {
          debugPrint(
            '[AUTH] verificationCompleted triggered (nextFlow=$nextFlow)',
          );
          await _stopSmsConsentListener();
          if (!mounted || _isVerifyingOtp) return;
          _isVerifyingOtp = true;
          FocusManager.instance.primaryFocus?.unfocus();
          TextInput.finishAutofillContext(shouldSave: false);
          if (nextFlow == AuthFlow.changeNumber_VerifyNew) {
            try {
              final credResult = await _auth.signInWithCredential(credential);
              if (credResult.additionalUserInfo?.isNewUser == true) {
                await credResult.user?.delete();
              } else {
                await _auth.signOut();
              }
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
                  _isLoading = false;
                });
              }
            } catch (e) {
              debugPrint('[AUTH] verificationCompleted recovery error: $e');
              if (mounted) setState(() => _isLoading = false);
            } finally {
              _isVerifyingOtp = false;
            }
          } else {
            try {
              await _signInAndNavigate(credential);
            } finally {
              _isVerifyingOtp = false;
              if (mounted) setState(() => _isLoading = false);
            }
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          if (!mounted) return;
          debugPrint('[AUTH] verificationFailed: ${e.code} — ${e.message}');
          _stopSmsConsentListener();
          setState(() => _isLoading = false);
          final errPrefix =
              AppLocalizations.of(context)?.authErrorPrefix ?? 'Erreur :';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$errPrefix ${e.message ?? e.code}'),
              duration: const Duration(seconds: 6),
            ),
          );
        },
        codeSent: (verificationId, resendToken) {
          if (!mounted) return;
          debugPrint(
            '[AUTH] codeSent: verificationId=$verificationId resendToken=$resendToken',
          );
          FocusManager.instance.primaryFocus?.unfocus();
          final pendingCode = _pendingSmsCode;
          _pendingSmsCode = null;
          setState(() {
            _verificationId = verificationId;
            _currentFlow = nextFlow;
            _isLoading = false;
            if (pendingCode != null && pendingCode.isNotEmpty) {
              _otpController.text = pendingCode;
              _otpController.selection = TextSelection.fromPosition(
                TextPosition(offset: pendingCode.length),
              );
            }
          });
          if (pendingCode != null &&
              pendingCode.length == 6 &&
              !_isVerifyingOtp) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_isLoading && !_isVerifyingOtp) {
                _verifyOtpAndProceed();
              }
            });
          }
        },
        codeAutoRetrievalTimeout: (verificationId) {
          debugPrint(
            '[AUTH] codeAutoRetrievalTimeout: verificationId=$verificationId',
          );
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
    final smsCode = _otpController.text.trim();
    if (smsCode.isEmpty || _verificationId == null || _isVerifyingOtp) return;
    _isVerifyingOtp = true;
    FocusManager.instance.primaryFocus?.unfocus();
    TextInput.finishAutofillContext(shouldSave: false);
    setState(() => _isLoading = true);

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: smsCode,
      );
      if (_currentFlow == AuthFlow.otpVerification) {
        debugPrint('[AUTH] OTP flow: signing in with credential');
        await _stopSmsConsentListener();
        await _signInAndNavigate(credential);
      } else if (_currentFlow == AuthFlow.changeNumber_VerifyNew) {
        debugPrint('[AUTH] OTP flow: change number verification path');
        // Valide réellement le code OTP auprès de Firebase Auth avant de passer à l'étape suivante
        final credResult = await _auth.signInWithCredential(credential);
        await _stopSmsConsentListener();
        if (credResult.additionalUserInfo?.isNewUser == true) {
          // Supprime le compte Auth temporaire pour libérer le nouveau numéro côté serveur
          await credResult.user?.delete();
        } else {
          await _auth.signOut();
        }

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
      _isVerifyingOtp = false;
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
      debugPrint(
        '[AUTH] Firestore result: ${userQuery.docs.length} doc(s) found',
      );
      if (!mounted) return;
      setState(() {
        _isExistingUser = userQuery.docs.isNotEmpty;
      });
    } catch (e) {
      debugPrint('[AUTH] Firestore query error: $e');
      if (!mounted) return;
      setState(() => _isExistingUser = false);
    }
    await _sendOtp(
      phoneNumber: _phoneNumber,
      nextFlow: AuthFlow.otpVerification,
    );
  }

  Future<void> _checkRecoveryOldNumber() async {
    final normalizedOldPhone = _normalizePhoneNumber(_oldPhoneNumber);
    debugPrint(
      '[AUTH] _checkRecoveryOldNumber called: raw=$_oldPhoneNumber normalized=$normalizedOldPhone',
    );
    if (normalizedOldPhone.isEmpty) {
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

    if (!_isValidE164PhoneNumber(normalizedOldPhone)) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n?.authInvalidPhoneFormat ??
                'Le numéro de téléphone doit être au format international, par exemple +33612345678.',
          ),
        ),
      );
      return;
    }

    _oldPhoneNumber = normalizedOldPhone;
    setState(() => _isLoading = true);
    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'preparePhoneChange',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
      );
      final result = await callable.call({
        'oldPhoneNumber': normalizedOldPhone,
      });

      final data = Map<String, dynamic>.from(result.data as Map);
      debugPrint(
        '[AUTH] preparePhoneChange success: hasEmail=${data['hasEmail']}',
      );
      if (!mounted) return;
      setState(() {
        _newPhoneNumber = '';
        _recoveryHasEmail = data['hasEmail'] == true;
        _recoveryMaskedEmail = data['maskedEmail'] as String?;
        _currentFlow = AuthFlow.changeNumber_EnterNew;
      });
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        '[AUTH] preparePhoneChange FirebaseFunctionsException: code=${e.code} message=${e.message}',
      );
      if (!mounted) return;
      final msg =
          (e.message != null && e.message!.trim().isNotEmpty)
              ? e.message!.trim()
              : 'Impossible de vérifier ce numéro (${e.code}).';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
    } catch (e) {
      debugPrint('[AUTH] preparePhoneChange error: $e');
      if (!mounted) return;
      final err = e.toString().replaceAll(RegExp(r'\[.*?\]'), '').trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            err.isNotEmpty
                ? err
                : 'Une erreur est survenue. Veuillez réessayer.',
          ),
          backgroundColor: Colors.red,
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
    final withPlus = compacted.startsWith('+') ? compacted : '+$compacted';
    // Corrige les numéros français saisis avec un 0 initial (ex: +330612345678 -> +33612345678)
    final frLeadingZero = RegExp(r'^\+330([1-9]\d{8})$').firstMatch(withPlus);
    if (frLeadingZero != null) {
      return '+33${frLeadingZero.group(1)}';
    }
    return withPlus;
  }

  bool _isValidE164PhoneNumber(String value) {
    return _e164PhonePattern.hasMatch(value);
  }

  Future<void> _signInAndNavigate(PhoneAuthCredential credential) async {
    try {
      final userCredential = await _auth.signInWithCredential(credential);
      final uid = userCredential.user?.uid;
      print('signInWithCredential OK: uid=$uid');
      if (uid == null) throw Exception('UID utilisateur introuvable');

      // Toujours vérifier l'existence du profil APRÈS authentification (règles Firestore)
      final userDoc = await _firestore.collection('users').doc(uid).get();
      final bool profileExists = userDoc.exists;
      if (!mounted) return;

      if (!profileExists) {
        setState(() {
          _isExistingUser = false;
          _isLoading = false;
          _currentFlow = AuthFlow.newUserInfo;
          if (_phoneNumber.isEmpty &&
              userCredential.user?.phoneNumber != null) {
            _phoneNumber = userCredential.user!.phoneNumber!;
          }
        });
      } else {
        setState(() => _isExistingUser = true);
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeBarrePage()),
          (_) => false,
        );
      }
    } catch (e) {
      print('signInWithCredential error: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
      final failPrefix =
          AppLocalizations.of(context)?.authLoginFailedPrefix ??
          'Connexion échouée :';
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
    if (pickedFile != null && mounted) {
      setState(() => _profileImage = File(pickedFile.path));
    }
  }

  Future<String> _uploadProfilePicture(String uid) async {
    if (_profileImage == null) return '';
    try {
      debugPrint('[AUTH] Uploading profile picture for uid=$uid');
      final ref = FirebaseStorage.instance
          .ref()
          .child('profile_images')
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
      final clean =
          input.toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '').trim();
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

    if (!_formKey.currentState!.validate() ||
        _usernameError.isNotEmpty ||
        _isCheckingUsername) {
      return;
    }
    setState(() => _isLoading = true);

    final user = _auth.currentUser;
    if (user == null) {
      debugPrint('[AUTH] _createAccount aborted: no current user');
      await _resetToStart();
      return;
    }

    try {
      debugPrint('[AUTH] Creating profile for uid=${user.uid}');
      final normalizedUsername = _usernameController.text.toLowerCase().trim();
      String profileImageUrl = await _uploadProfilePicture(user.uid);
      final deviceFingerprint = await DeviceService.getDeviceFingerprint();

      final userData = {
        'uid': user.uid,
        'phoneNumber':
            _phoneNumber.isNotEmpty ? _phoneNumber : (user.phoneNumber ?? ''),
        if (user.email != null && user.email!.isNotEmpty) ...{
          'email': user.email!.trim().toLowerCase(),
          'emailVerified': user.emailVerified,
        },
        'firstName': _firstNameController.text.trim(),
        'lastName': _lastNameController.text.trim(),
        'name':
            '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}'
                .trim(),
        'username': normalizedUsername,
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
        'deviceFingerprint': deviceFingerprint,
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

      final usernameRef = _firestore
          .collection('usernames')
          .doc(normalizedUsername);
      final userRef = _firestore.collection('users').doc(user.uid);

      await _firestore.runTransaction((tx) async {
        final existingUsername = await tx.get(usernameRef);
        if (existingUsername.exists &&
            existingUsername.data()?['uid'] != user.uid) {
          throw StateError('USERNAME_TAKEN');
        }
        tx.set(userRef, userData);
        tx.set(usernameRef, {'uid': user.uid});
      });
      debugPrint(
        '[AUTH] Account profile created and transaction committed for uid=${user.uid}',
      );

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeBarrePage()),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('[AUTH] _createAccount error: $e');
      if (mounted) {
        final isTaken = e.toString().contains('USERNAME_TAKEN');
        if (isTaken) {
          setState(() {
            _usernameError =
                AppLocalizations.of(context)?.authUsernameTaken ??
                'Ce pseudo est déjà pris';
          });
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isTaken
                  ? (AppLocalizations.of(context)?.authUsernameTaken ??
                      'Ce pseudo est déjà pris')
                  : (AppLocalizations.of(context)?.authProfileCreationError ??
                      "Erreur lors de la création du profil."),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signInWithEmailPassword() async {
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.invalidEmailError ??
                'Veuillez entrer une adresse e-mail valide.',
          ),
        ),
      );
      return;
    }
    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez entrer votre mot de passe.'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final uid = cred.user?.uid;
      if (uid == null) throw Exception('UID utilisateur introuvable');
      final userDoc = await _firestore.collection('users').doc(uid).get();
      if (!mounted) return;

      if (userDoc.exists) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeBarrePage()),
          (_) => false,
        );
      } else {
        setState(() {
          _currentFlow = AuthFlow.newUserInfo;
        });
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      String message;
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          message = 'Adresse e-mail ou mot de passe incorrect.';
          break;
        case 'invalid-email':
          message = 'Adresse e-mail invalide.';
          break;
        case 'too-many-requests':
          message = 'Trop de tentatives. Réessayez plus tard.';
          break;
        default:
          message = e.message ?? 'Connexion impossible.';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceAll(RegExp(r'\[.*?\]'), '').trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message.isNotEmpty ? message : 'Connexion impossible.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendPasswordReset() async {
    final email = _emailController.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.invalidEmailError ??
                'Entrez d\'abord votre adresse e-mail valide.',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await FirebaseFunctions.instance
          .httpsCallable('sendPasswordResetEmailBrevo')
          .call({'email': email});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Un e-mail de réinitialisation a été envoyé à $email (pensez à vérifier vos spams).',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 6),
        ),
      );
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      String msg;
      switch (e.code) {
        case 'invalid-argument':
          msg = 'Adresse e-mail invalide.';
          break;
        case 'resource-exhausted':
          msg = 'Veuillez patienter une minute avant de réessayer.';
          break;
        default:
          msg = e.message ?? 'Impossible d\'envoyer l\'e-mail de réinitialisation.';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      String msg;
      switch (e.code) {
        case 'user-not-found':
          msg = 'Aucun compte trouvé avec cette adresse e-mail.';
          break;
        case 'invalid-email':
          msg = 'Adresse e-mail invalide.';
          break;
        case 'too-many-requests':
          msg = 'Trop de demandes. Veuillez patienter avant de réessayer.';
          break;
        default:
          msg = e.message ?? 'Impossible d\'envoyer l\'e-mail.';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendEmailOtp() async {
    final email = _emailController.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.invalidEmailError ??
                'Veuillez entrer une adresse e-mail valide.',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'sendEmailLoginOtp',
      );
      await callable.call({'email': email});
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _currentFlow = AuthFlow.emailOtpVerify;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      final cleanErr = e.toString().replaceAll(RegExp(r'\[.*?\]'), '').trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(cleanErr), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _verifyEmailOtpAndLogin() async {
    final email = _emailController.text.trim().toLowerCase();
    final code = _emailOtpController.text.trim();

    if (code.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.enter6DigitEmailCode ??
                'Entrez le code à 6 chiffres reçu par mail.',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'verifyEmailLoginOtp',
      );
      final result = await callable.call({'email': email, 'code': code});
      final customToken = result.data['customToken'] as String?;

      if (customToken != null) {
        final cred = await _auth.signInWithCustomToken(customToken);
        final uid = cred.user?.uid;
        if (uid == null) {
          throw StateError('UID utilisateur introuvable.');
        }
        final userDoc = await _firestore.collection('users').doc(uid).get();
        if (!mounted) return;
        if (userDoc.exists) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const HomeBarrePage()),
            (_) => false,
          );
        } else {
          setState(() => _currentFlow = AuthFlow.newUserInfo);
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Code invalide ou expiré.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      final cleanErr = e.toString().replaceAll(RegExp(r'\[.*?\]'), '').trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(cleanErr), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ÉTAPE 2 : Soumission finale et validation de l'ensemble des critères de changement de numéro
  Future<void> _submitPhoneChangeVerification() async {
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

    if (_recoveryHasEmail && _emailOtpController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.pleaseEnterEmailCode ??
                'Veuillez entrer le code reçu par e-mail.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final deviceFingerprint = await DeviceService.getDeviceFingerprint();
      final birthDateStr = DateFormat('yyyy-MM-dd').format(_birthDate!);

      final callable = FirebaseFunctions.instance.httpsCallable(
        'verifyAndApplyPhoneChange',
      );
      final result = await callable.call({
        'oldPhoneNumber': _oldPhoneNumber,
        'newPhoneNumber': _newPhoneNumber,
        'username': _usernameController.text.trim(),
        'fullName': _nameController.text.trim(),
        'birthDate': birthDateStr,
        'emailOtpCode':
            _recoveryHasEmail ? _emailOtpController.text.trim() : null,
        'deviceFingerprint': deviceFingerprint,
      });

      final customToken = result.data['customToken'] as String?;
      if (customToken != null) {
        // Connexion immédiate au compte mis à jour
        await _auth.signInWithCustomToken(customToken);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)?.phoneUpdatedWelcome ??
                    'Numéro mis à jour avec succès ! Bienvenue.',
              ),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const HomeBarrePage()),
            (_) => false,
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      final rawError = e.toString().replaceAll(RegExp(r'\[.*?\]'), '').trim();

      if (rawError.contains('DEVICE_MISMATCH:')) {
        // CAS D'ERREUR D'APPAREIL : Affichage d'un dialogue d'information avec option mail
        final message = rawError.replaceAll('DEVICE_MISMATCH:', '').trim();
        _showDeviceMismatchDialog(message);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(rawError), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Dialogue d'alerte spécifique en cas de changement d'appareil sans e-mail
  void _showDeviceMismatchDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) {
        final l10n = AppLocalizations.of(ctx);
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.phonelink_erase_rounded, color: Colors.red),
              const SizedBox(width: 8),
              Expanded(
                child: Text(l10n?.accountSecurityTitle ?? "Sécurité du compte"),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message, style: const TextStyle(fontSize: 14, height: 1.4)),
              const SizedBox(height: 16),
              Text(
                "Support : contact@daytalia.com",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(ctx).colorScheme.primary,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n?.closeBtn ?? "Fermer"),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.email_outlined, size: 18),
              label: Text(l10n?.writeToSupportBtn ?? "Écrire au support"),
              onPressed: () async {
                Navigator.pop(ctx);
                final Uri emailUri = Uri(
                  scheme: 'mailto',
                  path: 'contact@daytalia.com',
                  queryParameters: {
                    'subject': 'Assistance changement de numéro Daytalia',
                    'body':
                        'Bonjour,\n\nJe souhaite changer mon numéro de téléphone mais je n\'ai plus accès à mon ancien appareil.\nAncien numéro : $_oldPhoneNumber\nNouveau numéro : $_newPhoneNumber\nPseudo : ${_usernameController.text}\n\nMerci.',
                  },
                );
                if (await canLaunchUrl(emailUri)) {
                  await launchUrl(emailUri);
                }
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _checkUsername(String username) async {
    final cleaned = username.trim().toLowerCase();
    if (cleaned.length < 3) {
      if (_usernameError.isNotEmpty || _isCheckingUsername) {
        setState(() {
          _usernameError = '';
          _isCheckingUsername = false;
        });
      }
      return;
    }
    setState(() => _isCheckingUsername = true);
    try {
      final doc = await _firestore.collection('usernames').doc(cleaned).get();
      if (!mounted) return;
      // Ignorer la réponse si l'utilisateur a modifié le champ entre-temps
      if (_usernameController.text.trim().toLowerCase() != cleaned) return;
      setState(() {
        _usernameError =
            doc.exists
                ? (AppLocalizations.of(context)?.authUsernameTaken ??
                    'Ce pseudo est déjà pris')
                : '';
        _isCheckingUsername = false;
      });
    } catch (e) {
      debugPrint('[AUTH] _checkUsername error: $e');
      if (mounted && _usernameController.text.trim().toLowerCase() == cleaned) {
        setState(() => _isCheckingUsername = false);
      }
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
      case AuthFlow.emailInput:
        return _buildEmailInputUI(isDarkMode);
      case AuthFlow.emailOtpVerify:
        return _buildEmailOtpUI(isDarkMode);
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
            key: const ValueKey('login_phone_field'),
            style: TextStyle(color: textColor),
            dropdownTextStyle: TextStyle(color: textColor),
            dropdownIcon: Icon(Icons.arrow_drop_down, color: textColor),
            decoration: InputDecoration(
              labelText:
                  AppLocalizations.of(context)?.authPhoneNumberLabel ??
                  'Numéro de téléphone',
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
                      AppLocalizations.of(context)?.authContinueBtn ??
                          'Continuer',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
          ),
          const SizedBox(height: 16),
          // Bouton basculer vers e-mail
          OutlinedButton.icon(
            icon: const Icon(Icons.email_outlined),
            label: Text(
              AppLocalizations.of(context)?.loginWithEmail ??
                  'Se connecter par e-mail',
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () => setState(() => _currentFlow = AuthFlow.emailInput),
          ),
          if (!kIsWeb && Platform.isIOS) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              icon: const Icon(Icons.apple, size: 22),
              label: const Text('Continuer avec Apple'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: () async {
                try {
                  final appleProvider = AppleAuthProvider()
                    ..addScope('email')
                    ..addScope('name');
                  final cred = await FirebaseAuth.instance.signInWithProvider(appleProvider);
                  if (cred.user != null && mounted) {
                    setState(() {});
                  }
                } on FirebaseAuthException catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.message ?? 'Connexion Apple impossible.')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Connexion Apple impossible: $e')),
                    );
                  }
                }
              },
            ),
          ],
          const SizedBox(height: 12),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: subtitleColor),
            onPressed:
                () => setState(
                  () => _currentFlow = AuthFlow.changeNumber_EnterOld,
                ),
            child: Text(
              AppLocalizations.of(context)?.authRecoverAccountBtn ??
                  'Récupérer mon compte',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                AppLocalizations.of(context)?.authOver13Prefix ??
                    "En continuant, vous confirmez avoir plus de 13 ans et accepter nos ",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: subtitleColor,
                  fontSize: 11,
                  height: 1.3,
                ),
              ),
              GestureDetector(
                onTap: () => LegalService.openTerms(context),
                child: Text(
                  AppLocalizations.of(context)?.authTermsEula ??
                      "Conditions d'utilisation (EULA)",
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
                style: TextStyle(
                  color: subtitleColor,
                  fontSize: 11,
                  height: 1.3,
                ),
              ),
              GestureDetector(
                onTap: () => LegalService.openPrivacy(context),
                child: Text(
                  AppLocalizations.of(context)?.authPrivacyPolicyLink ??
                      "Politique de confidentialité",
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
                style: TextStyle(
                  color: subtitleColor,
                  fontSize: 11,
                  height: 1.3,
                ),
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
            ? (l10n?.authEnterOldNumberTitle ??
                'Entrez le numéro associé à votre compte')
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
                ? (l10n?.authOldNumberSubtitle ??
                    'Nous allons identifier le compte associé à ce numéro.')
                : (l10n?.authNewNumberSubtitle ??
                    'Nous allons envoyer un code sur votre nouveau numéro.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, height: 1.4),
          ),
          const SizedBox(height: 32),
          IntlPhoneField(
            key: ValueKey(
              isOldNumber ? 'recovery_old_phone' : 'recovery_new_phone',
            ),
            style: TextStyle(color: textColor),
            dropdownTextStyle: TextStyle(color: textColor),
            dropdownIcon: Icon(Icons.arrow_drop_down, color: textColor),
            decoration: InputDecoration(
              labelText:
                  AppLocalizations.of(context)?.authPhoneNumberLabel ??
                  'Numéro de téléphone',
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
                        if (_newPhoneNumber.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                l10n?.authEnterPhonePrompt ??
                                    'Veuillez entrer votre numéro de téléphone.',
                              ),
                            ),
                          );
                          return;
                        }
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

    final otpField = TextFormField(
      controller: _otpController,
      autofocus: true,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      maxLength: 6,
      textAlign: TextAlign.center,
      onFieldSubmitted: (_) {
        if (!_isLoading && !_isVerifyingOtp && _verificationId != null) {
          _verifyOtpAndProceed();
        }
      },
      onChanged: (value) {
        if (value.trim().length == 6 &&
            !_isLoading &&
            !_isVerifyingOtp &&
            _verificationId != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_isLoading && !_isVerifyingOtp) {
              _verifyOtpAndProceed();
            }
          });
        }
      },
      style: TextStyle(
        fontSize: 24,
        letterSpacing: 8,
        color: textColor,
        fontWeight: FontWeight.bold,
      ),
      decoration: InputDecoration(
        counterText: '',
        labelText:
            AppLocalizations.of(context)?.authVerificationCodeLabel ??
            'Code de vérification',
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
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${AppLocalizations.of(context)?.authOtpSentTo ?? 'Entrez le code envoyé au'}\n$phoneNumber',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, color: textColor),
        ),
        const SizedBox(height: 32),
        AutofillGroup(
          onDisposeAction: AutofillContextAction.cancel,
          child: otpField,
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
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
        ),
      ],
    );
  }

  Widget _buildEmailInputUI(bool isDarkMode) {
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
                    color: Colors.black.withValues(alpha: 0.05),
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
            _useEmailPassword
                ? Icons.lock_outline_rounded
                : Icons.mark_email_read_outlined,
            size: 48,
            color: themeColor,
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.of(context)?.loginWithEmail ??
                "Connexion par e-mail",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _useEmailPassword
                ? "Connectez-vous avec votre adresse e-mail et votre mot de passe."
                : (AppLocalizations.of(context)?.enterEmailForLoginCode ??
                    "Entrez l'adresse e-mail associée à votre compte pour recevoir un code de connexion."),
            textAlign: TextAlign.center,
            style: TextStyle(color: subtitleColor, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color:
                  isDarkMode ? Colors.grey.shade800 : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _useEmailPassword = false),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: !_useEmailPassword
                            ? (isDarkMode ? Colors.grey.shade700 : Colors.white)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: !_useEmailPassword && !isDarkMode
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : [],
                      ),
                      child: Text(
                        'Code par e-mail',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: !_useEmailPassword
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color: !_useEmailPassword ? textColor : subtitleColor,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _useEmailPassword = true),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _useEmailPassword
                            ? (isDarkMode ? Colors.grey.shade700 : Colors.white)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: _useEmailPassword && !isDarkMode
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : [],
                      ),
                      child: Text(
                        'Mot de passe',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: _useEmailPassword
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color: _useEmailPassword ? textColor : subtitleColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            style: TextStyle(color: textColor),
            decoration: InputDecoration(
              labelText:
                  AppLocalizations.of(context)?.emailAddressLabel ??
                  "Adresse e-mail",
              prefixIcon: const Icon(Icons.email_outlined),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          if (_useEmailPassword) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              style: TextStyle(color: textColor),
              decoration: InputDecoration(
                labelText: "Mot de passe",
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isLoading ? null : _sendPasswordReset,
                child: Text(
                  "Mot de passe oublié ?",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: themeColor,
                  ),
                ),
              ),
            ),
          ] else
            const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              backgroundColor: themeColor,
              foregroundColor: btnTextColor,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: _isLoading
                ? null
                : (_useEmailPassword
                    ? _signInWithEmailPassword
                    : _sendEmailOtp),
            child:
                _isLoading
                    ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: btnTextColor,
                        strokeWidth: 2,
                      ),
                    )
                    : Text(
                      _useEmailPassword
                          ? "Se connecter"
                          : (AppLocalizations.of(context)?.sendCode ??
                              "Envoyer le code"),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => setState(() => _currentFlow = AuthFlow.phoneInput),
            child: Text(
              AppLocalizations.of(context)?.loginWithPhone ??
                  "Se connecter avec un numéro",
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailOtpUI(bool isDarkMode) {
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final cardColor = isDarkMode ? Colors.grey.shade900 : Colors.white;

    return Container(
      constraints: const BoxConstraints(maxWidth: 520),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppLocalizations.of(context)?.codeReceivedByEmailTitle ??
                "Code reçu par e-mail",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(
                  context,
                )?.enter6DigitCodeSentTo(_emailController.text.trim()) ??
                "Veuillez saisir le code à 6 chiffres envoyé à ${_emailController.text.trim()}",
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _emailOtpController,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              letterSpacing: 8,
              fontWeight: FontWeight.bold,
            ),
            decoration: InputDecoration(
              hintText: "000000",
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: _isLoading ? null : _verifyEmailOtpAndLogin,
            child:
                _isLoading
                    ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                    : Text(
                      AppLocalizations.of(context)?.authVerifyBtn ??
                          "Vérifier et se connecter",
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecoveryInfoUI(bool isDarkMode) {
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final subtitleColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final btnColor = Theme.of(context).colorScheme.primary;
    final btnTextColor = Colors.white;

    return Container(
      constraints: const BoxConstraints(maxWidth: 520),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey.shade900 : Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(28),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppLocalizations.of(context)?.identityVerificationTitle ??
                  "Vérification d'identité",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(
                    context,
                  )?.confirmSignupInfoToTransfer(_newPhoneNumber ?? '') ??
                  "Pour transférer votre compte vers votre nouveau numéro ($_newPhoneNumber), confirmez vos informations d'inscription.",
              textAlign: TextAlign.center,
              style: TextStyle(color: subtitleColor, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 24),

            // 1. Nom et Prénom
            _buildTextField(
              controller: _nameController,
              label:
                  AppLocalizations.of(context)?.fullNameLabel ??
                  "Nom et Prénom",
              icon: Icons.person_outline,
              isDarkMode: isDarkMode,
              validator:
                  (v) =>
                      (v == null || v.trim().isEmpty)
                          ? (AppLocalizations.of(
                                context,
                              )?.pleaseEnterFullName ??
                              "Veuillez entrer votre nom et prénom")
                          : null,
            ),
            const SizedBox(height: 14),

            // 2. Nom d'utilisateur (Pseudo)
            _buildTextField(
              controller: _usernameController,
              label:
                  AppLocalizations.of(context)?.usernamePseudoLabel ??
                  "Nom d'utilisateur (Pseudo)",
              icon: Icons.alternate_email,
              isDarkMode: isDarkMode,
              validator:
                  (v) =>
                      (v == null || v.trim().isEmpty)
                          ? (AppLocalizations.of(
                                context,
                              )?.pleaseEnterUsername ??
                              "Veuillez entrer votre pseudo")
                          : null,
            ),
            const SizedBox(height: 14),

            // 3. Date de naissance
            GestureDetector(
              onTap: _selectBirthDate,
              child: AbsorbPointer(
                child: _buildTextField(
                  controller: _birthDateController,
                  label:
                      AppLocalizations.of(context)?.birthDateLabel ??
                      "Date de naissance",
                  icon: Icons.cake_outlined,
                  isDarkMode: isDarkMode,
                  validator:
                      (_) =>
                          _birthDate == null
                              ? (AppLocalizations.of(
                                    context,
                                  )?.pleaseChooseBirthDate ??
                                  "Veuillez choisir votre date de naissance")
                              : null,
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 4. Si un e-mail est associé : Saisie du code reçu par e-mail
            if (_recoveryHasEmail) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.mark_email_read_outlined,
                          color: Theme.of(context).colorScheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppLocalizations.of(context)?.codeSentToEmail(
                                  _recoveryMaskedEmail ?? '',
                                ) ??
                                "Code envoyé à ${_recoveryMaskedEmail ?? 'votre e-mail'}",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _emailOtpController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        letterSpacing: 6,
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: InputDecoration(
                        hintText:
                            AppLocalizations.of(context)?.sixDigitCodeHint ??
                            "Code à 6 chiffres",
                        hintStyle: TextStyle(
                          letterSpacing: 0,
                          fontSize: 14,
                          color: subtitleColor,
                        ),
                        filled: true,
                        fillColor: isDarkMode ? Colors.black26 : Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator:
                          (v) =>
                              (v == null || v.trim().length != 6)
                                  ? (AppLocalizations.of(
                                        context,
                                      )?.sixDigitCodeRequired ??
                                      "Code à 6 chiffres requis")
                                  : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ] else ...[
              // Aucun e-mail : rappel discret de la vérification matérielle
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:
                      isDarkMode
                          ? Colors.white.withOpacity(0.04)
                          : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      color: Colors.green.shade600,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(
                              context,
                            )?.deviceFingerprintCheckInProgress ??
                            "Vérification de sécurité par empreinte d'appareil en cours.",
                        style: TextStyle(fontSize: 12, color: subtitleColor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            const SizedBox(height: 10),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                backgroundColor: btnColor,
                foregroundColor: btnTextColor,
              ),
              onPressed: _isLoading ? null : _submitPhoneChangeVerification,
              child:
                  _isLoading
                      ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                      : Text(
                        AppLocalizations.of(context)?.validatePhoneChangeBtn ??
                            "Valider le changement de numéro",
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
            ),
          ],
        ),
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
            AppLocalizations.of(context)?.authFinalizeSignupTitle ??
                'Finalisez votre inscription',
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
                  label:
                      AppLocalizations.of(context)?.authFirstNameLabel ??
                      'Prénom',
                  icon: Icons.person_outline,
                  isDarkMode: isDarkMode,
                  validator:
                      (v) =>
                          (v == null || v.trim().isEmpty)
                              ? (AppLocalizations.of(
                                    context,
                                  )?.authRequiredField ??
                                  'Requis')
                              : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _lastNameController,
                  label:
                      AppLocalizations.of(context)?.authLastNameLabel ?? 'Nom',
                  icon: Icons.badge_outlined,
                  isDarkMode: isDarkMode,
                  validator:
                      (v) =>
                          (v == null || v.trim().isEmpty)
                              ? (AppLocalizations.of(
                                    context,
                                  )?.authRequiredField ??
                                  'Requis')
                              : null,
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
                label:
                    AppLocalizations.of(context)?.authBirthDateLabel ??
                    'Date de naissance',
                icon: Icons.cake_outlined,
                isDarkMode: isDarkMode,
                validator:
                    (_) =>
                        _birthDate == null
                            ? (AppLocalizations.of(
                                  context,
                                )?.authBirthDateRequired ??
                                'Veuillez choisir votre date de naissance')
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
              if (v == null || v.isEmpty)
                return l10n?.authUsernameRequired ??
                    'Veuillez entrer un pseudo';
              if (v.length < 3)
                return l10n?.authUsernameMinLength ??
                    'Le pseudo doit faire au moins 3 caractères';
              if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v))
                return l10n?.authUsernameInvalidFormat ??
                    'Format invalide (lettres, chiffres, _ )';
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
                      AppLocalizations.of(context)?.authAcceptPrefix ??
                          "J'accepte les ",
                      style: TextStyle(color: subtitleColor, fontSize: 13),
                    ),
                    GestureDetector(
                      onTap: () => LegalService.openTerms(context),
                      child: Text(
                        AppLocalizations.of(context)?.authTermsEula ??
                            "Conditions d'utilisation (EULA)",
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
                        AppLocalizations.of(context)?.authPrivacyPolicyLink ??
                            "Politique de confidentialité",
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
                      AppLocalizations.of(context)?.authFinishSignupBtn ??
                          "Terminer l'inscription",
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
