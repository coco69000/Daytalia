import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import 'dart:ui'; // Requis pour ImageFilter.blur
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'home_page.dart';
import 'memories_page.dart';
import 'inscription_page.dart';
import 'journee_page.dart';
import 'souvenir_page.dart';
import 'main.dart';
import 'journee_model.dart';
import 'souvenir_model.dart';
import 'onboarding_tutorial_page.dart';
import 'theme_manager.dart';
import 'l10n/app_localizations.dart';
import 'services/feedback_service.dart';
import 'services/legal_service.dart';
import 'services/rate_app_service.dart';
import 'services/share_app_service.dart';

const Map<String, String> kSupportedLanguages = {
  'fr': 'Français',
  'en': 'English',
  'es': 'Español',
  'de': 'Deutsch',
  'it': 'Italiano',
  'pt': 'Português',
  'nl': 'Nederlands',
  'ru': 'Русский',
  'pl': 'Polski',
  'uk': 'Українська',
  'sv': 'Svenska',
  'da': 'Dansk',
  'nb': 'Norsk (Bokmål)',
  'fi': 'Suomi',
  'el': 'Ελληνικά',
  'cs': 'Čeština',
  'ro': 'Română',
  'hu': 'Magyar',
  'tr': 'Türkçe',
  'bg': 'Български',
  'hr': 'Hrvatski',
  'sr': 'Српски',
  'sk': 'Slovenčina',
  'lt': 'Lietuvių',
  'lv': 'Latviešu',
  'et': 'Eesti',
  'sl': 'Slovenščina',
  'sq': 'Shqip',
  'bs': 'Bosanski',
  'mk': 'Македонски',
  'is': 'Íslenska',
  'ca': 'Català',
  'ja': '日本語',
  'ko': '한국어',
};

// Structures de données pour les options (utilisées dans la personnalisation)
class _ColorOption {
  final String value;
  final Color color;
  final String label;
  final bool isVip;

  _ColorOption(this.value, this.color, this.label, {this.isVip = false});
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  _ProfilePageState createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  late User _currentUser;
  late Future<void> _loadDataFuture;

  // Données du profil utilisateur
  String _name = '';
  String _username = '';
  String _bio = '';
  String _profileImageUrl = '';
  bool _isVip = false;
  int _likeCount = 0;
  // Variables pour les amis
  int _friendCount = 0;
  List<String> _myFriends = [];

  // Définition du nombre d'emplacements d'épingles
  final int _totalPinSlots = 7;
  final int _nonVipPinSlots = 3;

  // Contrôleurs & Pickers
  final TextEditingController _bioController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  File? _imageFile;

  // Préférences
  Brightness _appBrightness = Brightness.light;
  String _iaPreference = 'ressenti';
  String _selectedLanguage = 'fr';
  bool _profileCardBlurEnabled = false;
  String? _userEmail;
  bool _emailVerified = false;

  String _normalizeLangCode(String lang) {
    final l = lang.trim().toLowerCase();
    switch (l) {
      case 'français':
      case 'fr':
        return 'fr';
      case 'english':
      case 'en':
        return 'en';
      case 'español':
      case 'es':
        return 'es';
      case 'deutsch':
      case 'de':
        return 'de';
      case 'italiano':
      case 'it':
        return 'it';
      case 'português':
      case 'pt':
        return 'pt';
      case 'nederlands':
      case 'nl':
        return 'nl';
      case 'русский':
      case 'ru':
        return 'ru';
      case 'polski':
      case 'pl':
        return 'pl';
      case 'українська':
      case 'uk':
        return 'uk';
      case 'svenska':
      case 'sv':
        return 'sv';
      case 'dansk':
      case 'da':
        return 'da';
      case 'norsk':
      case 'nb':
      case 'no':
        return 'nb';
      case 'suomi':
      case 'fi':
        return 'fi';
      case 'ελληνικά':
      case 'el':
        return 'el';
      case 'čeština':
      case 'cs':
        return 'cs';
      case 'română':
      case 'ro':
        return 'ro';
      case 'magyar':
      case 'hu':
        return 'hu';
      case 'türkçe':
      case 'tr':
        return 'tr';
      case 'български':
      case 'bg':
        return 'bg';
      case 'hrvatski':
      case 'hr':
        return 'hr';
      case 'српски':
      case 'sr':
        return 'sr';
      case 'slovenčina':
      case 'sk':
        return 'sk';
      case 'lietuvių':
      case 'lt':
        return 'lt';
      case 'latviešu':
      case 'lv':
        return 'lv';
      case 'eesti':
      case 'et':
        return 'et';
      case 'slovenščina':
      case 'sl':
        return 'sl';
      case 'shqip':
      case 'sq':
        return 'sq';
      case 'bosanski':
      case 'bs':
        return 'bs';
      case 'македонски':
      case 'mk':
        return 'mk';
      case 'íslenska':
      case 'is':
        return 'is';
      case 'català':
      case 'ca':
        return 'ca';
      case '日本語':
      case 'ja':
        return 'ja';
      case '한국어':
      case 'ko':
        return 'ko';
      default:
        return kSupportedLanguages.containsKey(l) ? l : 'fr';
    }
  }

  // État
  bool _isEditingBio = false;
  List<Map<String, dynamic>?> _pinnedSouvenirs = List.filled(7, null);
  List<Map<String, dynamic>?> _pinnedJournees = List.filled(7, null);

  @override
  void initState() {
    super.initState();
    _currentUser = _auth.currentUser!;
    _loadDataFuture = _loadAllInitialData();
    appBrightnessNotifier.addListener(_onBrightnessChanged);
  }

  void _onBrightnessChanged() {
    if (mounted) {
      setState(() {
        _appBrightness = appBrightnessNotifier.value;
      });
    }
  }

  @override
  void dispose() {
    appBrightnessNotifier.removeListener(_onBrightnessChanged);
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _loadAllInitialData() async {
    await _loadAllPreferences();
    await Future.wait([
      _loadUserProfile(),
      _loadPinnedItems(),
    ]);
  }

  Future<void> _loadAllPreferences() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _iaPreference = prefs.getString('iaPreference') ?? 'ressenti';
      String? themeMode = prefs.getString('themeMode');
      if (themeMode == 'dark') {
        _appBrightness = Brightness.dark;
      } else if (themeMode == 'light') {
        _appBrightness = Brightness.light;
      } else {
        _appBrightness =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
      }
      final rawLang =
          prefs.getString('selectedLanguage') ??
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      _selectedLanguage = _normalizeLangCode(rawLang);
      _profileCardBlurEnabled =
          prefs.getBool('profileCardBlurEnabled') ?? false;
    });
  }

  Future<void> _loadUserProfile() async {
    try {
      final userDocFuture =
          _firestore.collection('users').doc(_currentUser.uid).get();
      final friendsSnapFuture =
          _firestore
              .collection('friends')
              .where('users', arrayContains: _currentUser.uid)
              .get();

      final results = await Future.wait([userDocFuture, friendsSnapFuture]);
      if (!mounted) return;

      final userDoc = results[0] as DocumentSnapshot;
      final friendsSnap = results[1] as QuerySnapshot;

      final data = userDoc.data() as Map<String, dynamic>? ?? {};

      final List<String> myFriendsList = [];
      for (var doc in friendsSnap.docs) {
        final users = List<String>.from(doc.get('users') ?? []);
        final friendId = users.firstWhere(
          (id) => id != _currentUser.uid,
          orElse: () => '',
        );
        if (friendId.isNotEmpty) myFriendsList.add(friendId);
      }

      final String fullName = data['name'] ?? '';
      final String firstName =
          fullName.isNotEmpty ? fullName.split(' ').first : '';

      setState(() {
        _name = firstName;
        _username = data['username'] ?? '';
        _bio = data['bio'] ?? '';
        _profileImageUrl =
            data['profileImageUrl'] ?? data['profilePicUrl'] ?? '';
        _isVip = data['isVip'] ?? false;
        if (data.containsKey('profileCardBlurEnabled') &&
            data['profileCardBlurEnabled'] is bool) {
          _profileCardBlurEnabled = data['profileCardBlurEnabled'] as bool;
        }
        _likeCount = data['likeCount'] ?? 0;
        _bioController.text = _bio;
        _myFriends = myFriendsList;
        _friendCount = myFriendsList.length; // Nombre d'amis exact
        _userEmail = data['email'] as String? ?? '';
        _emailVerified = data['emailVerified'] as bool? ?? false;
      });
    } catch (e) {
      debugPrint('Erreur de chargement du profil : $e');
    }
  }

  Future<void> _loadPinnedItems() async {
    try {
      DocumentSnapshot userDoc =
          await _firestore.collection('users').doc(_currentUser.uid).get();
      if (!mounted) return;

      final data = userDoc.data() as Map<String, dynamic>? ?? {};

      List<dynamic> pinnedSouvenirData = data['pinnedSouvenirs'] ?? [];
      _pinnedSouvenirs = List.generate(_totalPinSlots, (i) {
        return i < pinnedSouvenirData.length && pinnedSouvenirData[i] != null
            ? Map<String, dynamic>.from(pinnedSouvenirData[i])
            : null;
      });

      List<dynamic> pinnedJourneeData = data['pinnedJournees'] ?? [];
      final filteredJournees = await Future.wait(
        List.generate(_totalPinSlots, (i) async {
          if (i >= pinnedJourneeData.length || pinnedJourneeData[i] == null) {
            return null;
          }

          final item = Map<String, dynamic>.from(pinnedJourneeData[i]);
          final itemId = item['id']?.toString();
          if (itemId == null || itemId.isEmpty) {
            return null;
          }

          final journeeDoc =
              await _firestore.collection('journees').doc(itemId).get();
          return journeeDoc.exists ? item : null;
        }),
      );

      _pinnedJournees = filteredJournees;

      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      print('Erreur de chargement des éléments épinglés : $e');
    }
  }

  Future<void> _pickAndUploadProfileImage() async {
    try {
      final pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 50,
      );
      if (pickedFile != null) {
        setState(() => _imageFile = File(pickedFile.path));
        await _uploadProfileImage(_imageFile!);
      }
    } catch (e) {
      print('Erreur de sélection ou d\'upload d\'image : $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    }
  }

  Future<void> _uploadProfileImage(File image) async {
    try {
      final String filePath = 'profile_images/${_currentUser.uid}.jpg';
      final Reference ref = _storage.ref().child(filePath);
      final UploadTask uploadTask = ref.putFile(image);
      final TaskSnapshot snapshot = await uploadTask;
      final String downloadUrl = await snapshot.ref.getDownloadURL();
      await _firestore.collection('users').doc(_currentUser.uid).update({
        'profileImageUrl': downloadUrl,
      });
      if (mounted) {
        setState(() {
          _profileImageUrl = downloadUrl;
          _imageFile = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.photoUpdated ??
                  'Photo mise à jour !',
            ),
          ),
        );
      }
    } catch (e) {
      print('Erreur d\'upload : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.failurePrefix(e.toString()) ??
                  'Échec: $e',
            ),
          ),
        );
      }
    }
  }

  Future<void> _updateBio() async {
    try {
      await _firestore.collection('users').doc(_currentUser.uid).update({
        'bio': _bioController.text,
      });
      if (mounted) {
        setState(() {
          _bio = _bioController.text;
          _isEditingBio = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.bioUpdated ?? 'Bio mise à jour !',
            ),
          ),
        );
      }
    } catch (e) {
      print('Erreur mise à jour bio : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.failurePrefix(e.toString()) ??
                  'Échec: $e',
            ),
          ),
        );
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════════════
  // GESTION DU CLIC SUR UNE ÉPINGLE
  // ═══════════════════════════════════════════════════════════════════════
  Future<void> _handlePinTap(
    Map<String, dynamic> pinnedData,
    String itemType,
  ) async {
    // Affiche un loader pendant la récupération des données complètes
    bool loaderOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    ).whenComplete(() => loaderOpen = false);

    try {
      final docId = pinnedData['id'];

      if (itemType == 'journee') {
        final doc = await _firestore.collection('journees').doc(docId).get();
        if (!mounted) return;
        if (loaderOpen) {
          loaderOpen = false;
          Navigator.pop(context); // Ferme le loader
        }

        if (doc.exists) {
          final journee = JourneeModel.fromFirestore(doc);
          _showJourneeDetailDialog(journee);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)?.journeeNotFound ??
                    'Journée introuvable (peut-être supprimée).',
              ),
            ),
          );
        }
      } else {
        final doc = await _firestore.collection('souvenirs').doc(docId).get();
        if (!mounted) return;
        if (loaderOpen) {
          loaderOpen = false;
          Navigator.pop(context); // Ferme le loader
        }

        if (doc.exists) {
          final souvenir = SouvenirModel.fromFirestore(doc);
          _showSouvenirDetailDialog(souvenir);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)?.souvenirNotFound ??
                    'Souvenir introuvable (peut-être supprimé).',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        if (loaderOpen) {
          loaderOpen = false;
          Navigator.pop(context); // Ferme le loader en cas d'erreur
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════════════
  // POPUP JOURNEE (Identique à home_page)
  // ═══════════════════════════════════════════════════════════════════════
  void _showJourneeDetailDialog(JourneeModel journee) {
    final isDark = _appBrightness == Brightness.dark;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 280),
      transitionBuilder: (ctx, anim1, anim2, child) {
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim1, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.90, end: 1.0).animate(
              CurvedAnimation(parent: anim1, curve: Curves.easeOutBack),
            ),
            child: child,
          ),
        );
      },
      pageBuilder: (ctx, anim1, anim2) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14.0, sigmaY: 14.0),
          child: Material(
            color: Colors.black.withValues(alpha: 0.55),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.85,
                      maxWidth: MediaQuery.of(context).size.width,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey.shade900 : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black38,
                            blurRadius: 24,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // ── Header ──
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${journee.date.day.toString().padLeft(2, '0')}/'
                                    '${journee.date.month.toString().padLeft(2, '0')}/'
                                    '${journee.date.year}',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          isDark
                                              ? Colors.white
                                              : Colors.black87,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: AppLocalizations.of(context)?.edit ?? 'Modifier',
                                  icon: Icon(
                                    Icons.edit_outlined,
                                    color: Theme.of(ctx).colorScheme.primary,
                                  ),
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    _modifierJournee(journee);
                                  },
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.close,
                                    color:
                                        isDark
                                            ? Colors.grey.shade400
                                            : Colors.grey.shade600,
                                  ),
                                  onPressed: () => Navigator.of(ctx).pop(),
                                ),
                              ],
                            ),
                          ),
                          // ── Content ──
                          Flexible(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                10,
                                20,
                                20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (journee.emoji != null) ...[
                                    Text(
                                      journee.emoji!,
                                      style: const TextStyle(fontSize: 36),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  Text(
                                    journee.texte1 ?? '',
                                    style: TextStyle(
                                      fontSize: _calculateFontSize(
                                        journee.texte1 ?? '',
                                      ),
                                      height: 1.65,
                                      color:
                                          isDark
                                              ? Colors.grey.shade100
                                              : Colors.black87,
                                    ),
                                  ),
                                  if (journee.note != null) ...[
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.star_rounded,
                                          color: Colors.amber,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Note : ${journee.note}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.blueGrey.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  if (journee.photoUrls.isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    SizedBox(
                                      height: 120,
                                      child: ListView.builder(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: journee.photoUrls.length,
                                        itemBuilder:
                                            (_, i) => Padding(
                                              padding: const EdgeInsets.only(
                                                right: 8,
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                child: Image.network(
                                                  journee.photoUrls[i],
                                                  width: 120,
                                                  height: 120,
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  ],
                                  if ((journee.motsCles ?? []).isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children:
                                          (journee.motsCles ?? [])
                                              .map(
                                                (k) => Chip(
                                                  label: Text(
                                                    k,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  padding: EdgeInsets.zero,
                                                ),
                                              )
                                              .toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════════
  // POPUP SOUVENIR (Identique à home_page)
  // ═══════════════════════════════════════════════════════════════════════
  void _showSouvenirDetailDialog(SouvenirModel souvenir) {
    final isDark = _appBrightness == Brightness.dark;

    final Map<String, Map<String, dynamic>> qualiteInfo = {
      'nostalgie': {
        'label': 'Nostalgie',
        'icon': Icons.history,
        'color': Colors.purple,
      },
      'jamaisOublie': {
        'label': 'Jamais oublié',
        'icon': Icons.favorite,
        'color': Colors.red,
      },
      'bonheur': {
        'label': 'Bonheur',
        'icon': Icons.wb_sunny_rounded,
        'color': Colors.orange,
      },
    };

    String qKey = souvenir.qualite.toString().toLowerCase();
    Map<String, dynamic> qInfo = qualiteInfo['bonheur']!; // Par défaut
    if (qKey.contains('nostalgie')) qInfo = qualiteInfo['nostalgie']!;
    if (qKey.contains('jamais')) qInfo = qualiteInfo['jamaisOublie']!;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 280),
      transitionBuilder: (ctx, anim1, anim2, child) {
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim1, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.90, end: 1.0).animate(
              CurvedAnimation(parent: anim1, curve: Curves.easeOutBack),
            ),
            child: child,
          ),
        );
      },
      pageBuilder: (ctx, anim1, anim2) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14.0, sigmaY: 14.0),
          child: Material(
            color: Colors.black.withValues(alpha: 0.55),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.85,
                      maxWidth: MediaQuery.of(context).size.width,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey.shade900 : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black38,
                            blurRadius: 24,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // ── Header ──
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${souvenir.date.day.toString().padLeft(2, '0')}'
                                    '/${souvenir.date.month.toString().padLeft(2, '0')}'
                                    '/${souvenir.date.year}',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          isDark
                                              ? Colors.white
                                              : Colors.black87,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: AppLocalizations.of(context)?.edit ?? 'Modifier',
                                  icon: Icon(
                                    Icons.edit_outlined,
                                    color: Theme.of(ctx).colorScheme.primary,
                                  ),
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    _modifierSouvenir(souvenir);
                                  },
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.close,
                                    color:
                                        isDark
                                            ? Colors.grey.shade400
                                            : Colors.grey.shade600,
                                  ),
                                  onPressed: () => Navigator.of(ctx).pop(),
                                ),
                              ],
                            ),
                          ),
                          // ── Content ──
                          Flexible(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                10,
                                20,
                                20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Qualité badge
                                  Row(
                                    children: [
                                      Icon(
                                        qInfo['icon'] as IconData,
                                        color: qInfo['color'] as Color,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        qInfo['label'] as String,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: qInfo['color'] as Color,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    souvenir.texte,
                                    style: TextStyle(
                                      fontSize: _calculateFontSize(
                                        souvenir.texte,
                                      ),
                                      height: 1.65,
                                      color:
                                          isDark
                                              ? Colors.grey.shade100
                                              : Colors.black87,
                                    ),
                                  ),
                                  if (souvenir.photoUrls.isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    SizedBox(
                                      height: 120,
                                      child: ListView.builder(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: souvenir.photoUrls.length,
                                        itemBuilder:
                                            (_, i) => Padding(
                                              padding: const EdgeInsets.only(
                                                right: 8,
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                child: Image.network(
                                                  souvenir.photoUrls[i],
                                                  width: 120,
                                                  height: 120,
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════════
  // UTILITAIRES
  // ═══════════════════════════════════════════════════════════════════════
  double _calculateFontSize(String text) {
    if (text.length < 50) return 18.0;
    if (text.length < 100) return 16.0;
    if (text.length < 200) return 15.0;
    return 14.0;
  }

  void _modifierJournee(JourneeModel journee) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => JourneePage(journeeToEdit: journee)),
    ).then((_) => _loadPinnedItems());
  }

  void _modifierSouvenir(SouvenirModel souvenir) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SouvenirPage(souvenirToEdit: souvenir)),
    ).then((_) => _loadPinnedItems());
  }

  void _unpinItem(String itemType, int index) {
    setState(() {
      if (itemType == 'journee') {
        _pinnedJournees[index] = null;
        _savePinnedItems('pinnedJournees', _pinnedJournees);
      } else {
        _pinnedSouvenirs[index] = null;
        _savePinnedItems('pinnedSouvenirs', _pinnedSouvenirs);
      }
    });
  }

  void _showPinOptionsSheet(
    Map<String, dynamic> data,
    String itemType,
    int index,
  ) {
    showModalBottomSheet(
      context: context,
      builder:
          (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.visibility_outlined),
                  title: Text(
                    AppLocalizations.of(context)?.viewDetail ??
                        'Voir le détail',
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _handlePinTap(data, itemType);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.swap_horiz),
                  title: Text(
                    AppLocalizations.of(context)?.replacePin ??
                        'Remplacer l\'épingle',
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _selectItemToPin(index: index, itemType: itemType);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.push_pin_outlined,
                    color: Colors.red,
                  ),
                  title: Text(
                    AppLocalizations.of(context)?.unpin ?? 'Désépingler',
                    style: const TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _unpinItem(itemType, index);
                  },
                ),
              ],
            ),
          ),
    );
  }

  Future<void> _selectItemToPin({
    required int index,
    required String itemType,
  }) async {
    final selectedItem = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder:
            (context) =>
                MemoriesPage(isPinningMode: true, pinItemType: itemType),
      ),
    );

    if (selectedItem == null) return;

    final customization = await _showPinCustomizationDialog();
    if (customization == null) return;

    setState(() {
      final newItem = {
        ...selectedItem,
        'pin_shape': customization['shape'],
        'pin_color': customization['color'],
      };

      if (itemType == 'journee') {
        _pinnedJournees[index] = newItem;
        _savePinnedItems('pinnedJournees', _pinnedJournees);
      } else {
        _pinnedSouvenirs[index] = newItem;
        _savePinnedItems('pinnedSouvenirs', _pinnedSouvenirs);
      }
    });
  }

  Future<Map<String, String>?> _showPinCustomizationDialog() async {
    return showDialog<Map<String, String>>(
      context: context,
      builder: (BuildContext context) {
        String selectedShape = 'carrer';
        String selectedColor = 'bleu';

        final l10n = AppLocalizations.of(context);
        final shapes = {
          'carrer': l10n?.shapeSquare ?? 'Carré',
          'rond': l10n?.shapeRound ?? 'Rond',
          'rectangle': l10n?.shapeRectangle ?? 'Rectangle',
          'coeur': l10n?.shapeHeart ?? 'Coeur',
          'etoile': l10n?.shapeStar ?? 'Étoile',
        };
        final colors = {
          'bleu': Colors.blue,
          'vert': Colors.green,
          'rouge': Colors.red,
          'jaune': Colors.yellow,
          'violet': Colors.purple,
        };

        return AlertDialog(
          title: Text(l10n?.customizePin ?? 'Personnaliser l\'épingle'),
          content: SizedBox(
            width: double.maxFinite,
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setStateDialog) {
                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Quelle forme ?'),
                      DropdownButton<String>(
                        value: selectedShape,
                        onChanged: (String? newValue) {
                          setStateDialog(() => selectedShape = newValue!);
                        },
                        items:
                            shapes.keys.map<DropdownMenuItem<String>>((
                              String value,
                            ) {
                              return DropdownMenuItem<String>(
                                value: value,
                                child: Text(shapes[value]!),
                              );
                            }).toList(),
                      ),
                      const SizedBox(height: 20),
                      const Text('Quelle couleur ?'),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children:
                            colors.keys.map((String key) {
                              return GestureDetector(
                                onTap:
                                    () => setStateDialog(
                                      () => selectedColor = key,
                                    ),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: colors[key],
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color:
                                          selectedColor == key
                                              ? Theme.of(
                                                context,
                                              ).colorScheme.onSurface
                                              : Colors.transparent,
                                      width: 3,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler'),
              onPressed: () => Navigator.of(context).pop(null),
            ),
            ElevatedButton(
              child: Text(
                AppLocalizations.of(context)?.confirmBtn ?? 'Valider',
              ),
              onPressed: () {
                Navigator.of(
                  context,
                ).pop({'shape': selectedShape, 'color': selectedColor});
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _savePinnedItems(
    String fieldName,
    List<Map<String, dynamic>?> items,
  ) async {
    try {
      await _firestore.collection('users').doc(_currentUser.uid).update({
        fieldName:
            items
                .map(
                  (item) =>
                      item != null
                          ? {
                            'id': item['id'],
                            'texte': item['texte1'] ?? item['texte'],
                            'date': item['date'],
                            'pin_shape': item['pin_shape'] ?? 'carrer',
                            'pin_color': item['pin_color'] ?? 'bleu',
                          }
                          : null,
                )
                .toList(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.pinnedItemsUpdated ??
                  'Éléments épinglés mis à jour !',
            ),
          ),
        );
      }
    } catch (e) {
      print('Erreur de sauvegarde de $fieldName : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.failurePrefix(e.toString()) ??
                  'Échec: $e',
            ),
          ),
        );
      }
    }
  }

  String _formatDate(dynamic dateValue) {
    if (dateValue == null) return '';

    DateTime date;
    if (dateValue is Timestamp) {
      date = dateValue.toDate();
    } else if (dateValue is DateTime) {
      date = dateValue;
    } else {
      return '';
    }

    return 'Le ${DateFormat('d MMMM yyyy', 'fr').format(date)}';
  }

  Future<void> _showLikesPopup() async {
    bool loaderOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    ).whenComplete(() => loaderOpen = false);

    try {
      final likersSnapshot =
          await _firestore
              .collection('users')
              .doc(_currentUser.uid)
              .collection('likes')
              .orderBy('count', descending: true)
              .limit(100)
              .get();

      final likers = await Future.wait(
        likersSnapshot.docs.map((doc) async {
          final userDoc =
              await _firestore.collection('users').doc(doc.id).get();
          final userData = userDoc.data();
          final username = userData?['username'] ?? doc.data()['username'];

          return {
            'id': doc.id,
            'username': username ?? 'Utilisateur inconnu',
            'count': doc.data()['count'] ?? 0,
          };
        }),
      );

      if (!mounted) return;
      if (loaderOpen) {
        loaderOpen = false;
        Navigator.of(context).pop();
      }

      showDialog(
        context: context,
        builder: (context) {
          final isDarkMode = Theme.of(context).brightness == Brightness.dark;
          return AlertDialog(
            backgroundColor: isDarkMode ? Colors.grey[850] : Colors.white,
            title: Text(
              AppLocalizations.of(context)?.peopleWhoLikedProfile ??
                  'Personnes qui ont aimé votre profil',
            ),
            content: SizedBox(
              width: double.maxFinite,
              child:
                  likers.isEmpty
                      ? Center(
                        child: Text(
                          AppLocalizations.of(context)?.noOneLikedYet ??
                              "Personne n'a encore aimé votre profil.",
                        ),
                      )
                      : ListView.builder(
                        shrinkWrap: true,
                        itemCount: likers.length,
                        itemBuilder: (context, index) {
                          final liker = likers[index];
                          final bool isFriend = _myFriends.contains(
                            liker['id'],
                          );

                          return ListTile(
                            title: Text(liker['username'].toString()),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isFriend)
                                  Icon(
                                    CupertinoIcons.person_2_fill,
                                    color: Theme.of(context).colorScheme.primary,
                                    size: 20,
                                  ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.favorite,
                                  color: Colors.pink,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  liker['count'].toString(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
            ),
            actions: [
              TextButton(
                child: Text(AppLocalizations.of(context)?.close ?? 'Fermer'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          );
        },
      );
    } catch (e) {
      if (mounted) {
        if (loaderOpen) {
          loaderOpen = false;
          Navigator.of(context).pop();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Erreur lors du chargement des likes: $e")),
        );
      }
    }
  }

  Future<void> _manageSubscription() async {
    if (Platform.isIOS) {
      final iosUri = Uri.parse('https://apps.apple.com/account/subscriptions');
      try {
        await launchUrl(iosUri, mode: LaunchMode.externalApplication);
      } catch (e) {
        debugPrint("Impossible d'ouvrir les abonnements Apple: $e");
      }
      return;
    }

    final uri = Uri.parse(
      'https://play.google.com/store/account/subscriptions?package=com.parrel.daytalia',
    );
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        await launchUrl(
          Uri.parse('https://play.google.com/store/account/subscriptions'),
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (e) {
      debugPrint("Impossible d'ouvrir les abonnements Google Play: $e");
    }
  }

  void _showVipSubscriptionDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return _VipSubscriptionDialog(
          isVip: _isVip,
          onBuySubscription: _buyVipSubscription,
          onRestorePurchases: _restorePurchases,
          onManageSubscription: _manageSubscription,
        );
      },
    );
  }

  Future<void> _restorePurchases() async {
    try {
      final customerInfo = await Purchases.restorePurchases();
      final isVip =
          customerInfo.entitlements.all["daytalia_vip"]?.isActive == true ||
          customerInfo.entitlements.all["vip"]?.isActive == true ||
          customerInfo.activeSubscriptions.isNotEmpty;

      if (isVip) {
        if (mounted) {
          setState(() => _isVip = true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)?.purchasesRestoredSuccess ??
                    'Achats restaurés avec succès ! ✨',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)?.noActiveSubscriptionToRestore ??
                    'Aucun abonnement actif trouvé à restaurer.',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la restauration : $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _buyVipSubscription([
    Package? packageToBuy,
    String preferredPlan = 'annual',
  ]) async {
    try {
      Package? package = packageToBuy;
      if (package == null) {
        Offerings offerings = await Purchases.getOfferings();
        if (offerings.current != null &&
            offerings.current!.availablePackages.isNotEmpty) {
          package =
              preferredPlan == 'monthly'
                  ? (offerings.current!.monthly ??
                      offerings.current!.availablePackages.first)
                  : (offerings.current!.annual ??
                      offerings.current!.availablePackages.first);
        }
      }

      if (package != null) {
        final purchaseResult = await Purchases.purchasePackage(package);
        CustomerInfo customerInfo = purchaseResult.customerInfo;

        final isVip =
            customerInfo.entitlements.all["daytalia_vip"]?.isActive == true ||
            customerInfo.entitlements.all["vip"]?.isActive == true ||
            customerInfo.activeSubscriptions.isNotEmpty;

        if (isVip) {
          if (mounted) {
            setState(() => _isVip = true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  AppLocalizations.of(context)?.welcomeVipMember ??
                      "Félicitations ! Vous êtes maintenant membre VIP ✨",
                ),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "Abonnement en cours de synchronisation avec Google Play...",
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (e is PlatformException) {
        final errorCode = PurchasesErrorHelper.getErrorCode(e);
        if (errorCode == PurchasesErrorCode.purchaseCancelledError) {
          return;
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(
                    context,
                  )?.purchaseCancelledOrError(e.toString()) ??
                  "Achat annulé ou erreur : $e",
            ),
          ),
        );
      }
    }
  }

  void _showVipPopup() {
    Navigator.pop(context);
    _showVipSubscriptionDialog();
  }

  void _showVipPopupForCustomization() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          title: Row(
            children: [
              Icon(Icons.star, color: Colors.amber.shade700),
              const SizedBox(width: 10),
              Text(
                AppLocalizations.of(context)?.vipOptionTitle ?? "Option VIP",
              ),
            ],
          ),
          content: Text(
            AppLocalizations.of(context)?.vipOptionContent ??
                "Cette option est réservée aux membres VIP. Appuyez sur 'Devenir VIP' pour en savoir plus.",
          ),
          actions: <Widget>[
            TextButton(
              child: Text(AppLocalizations.of(context)?.ok ?? 'OK'),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber.shade800,
              ),
              child: Text(
                AppLocalizations.of(context)?.becomeVip ?? 'Devenir VIP',
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
                _showVipSubscriptionDialog();
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildVipAdvantage(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(bool isDarkMode) {
    final textColor = isDarkMode ? Colors.white : Colors.black;
    return Column(
      children: [
        GestureDetector(
          onTap: _pickAndUploadProfileImage,
          child: Stack(
            children: [
              CircleAvatar(
                radius: 60,
                backgroundImage:
                    _imageFile != null
                        ? FileImage(_imageFile!)
                        : (_profileImageUrl.isNotEmpty
                            ? NetworkImage(_profileImageUrl)
                            : null),
                backgroundColor:
                    isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
                child:
                    (_imageFile == null && _profileImageUrl.isEmpty)
                        ? Icon(
                          Icons.person,
                          size: 60,
                          color:
                              isDarkMode
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                        )
                        : null,
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDarkMode ? Colors.black : Colors.white,
                      width: 2,
                    ),
                  ),
                  child: const Icon(Icons.edit, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _name,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            if (_isVip)
              Padding(
                padding: const EdgeInsets.only(left: 8.0),
                child: Icon(Icons.star, color: Colors.amber.shade700, size: 24),
              ),
          ],
        ),
        Text('@$_username', style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Column(
              children: [
                Text(
                  _friendCount.toString(),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                Text(
                  AppLocalizations.of(context)?.friends ?? 'Amis',
                  style: TextStyle(
                    color: isDarkMode ? Colors.white70 : Colors.black87,
                  ),
                ),
              ],
            ),
            GestureDetector(
              onTap: _showLikesPopup,
              child: Column(
                children: [
                  Text(
                    _likeCount.toString(),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.favorite, color: Colors.pink, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        AppLocalizations.of(context)?.likes ?? 'J\'aime',
                        style: TextStyle(
                          color: isDarkMode ? Colors.white70 : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBioSection(bool isDarkMode) {
    final textColor = isDarkMode ? Colors.white70 : Colors.black87;
    final hintColor = isDarkMode ? Colors.grey.shade600 : Colors.grey;
    final iconColor = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child:
          _isEditingBio
              ? Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _bioController,
                      decoration: InputDecoration(
                        hintText:
                            AppLocalizations.of(context)?.enterBioHint ??
                            'Entrez votre bio',
                        hintStyle: TextStyle(color: hintColor),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: isDarkMode ? Colors.blueGrey : Colors.grey,
                          ),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      maxLength: 150,
                      style: TextStyle(color: textColor),
                      cursorColor: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.check, color: Colors.green.shade600),
                    onPressed: _updateBio,
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: Colors.red.shade600),
                    onPressed: () {
                      setState(() {
                        _isEditingBio = false;
                        _bioController.text = _bio;
                      });
                    },
                  ),
                ],
              )
              : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      _bio.isEmpty
                          ? (AppLocalizations.of(context)?.addBio ??
                              'Ajouter une bio')
                          : _bio,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _bio.isEmpty ? hintColor : textColor,
                        fontStyle:
                            _bio.isEmpty ? FontStyle.italic : FontStyle.normal,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.edit, size: 18, color: iconColor),
                    onPressed: () {
                      setState(() {
                        _isEditingBio = true;
                      });
                    },
                  ),
                ],
              ),
    );
  }

  Widget _buildPinnedSection({
    required String title,
    required List<Map<String, dynamic>?> items,
    required String itemType,
    required bool isDarkMode,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isDarkMode ? Colors.white : Colors.black,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 0, 16),
            child: Row(
              children: List.generate(_totalPinSlots, (index) {
                final bool isVipSlot = index >= _nonVipPinSlots;
                final Map<String, dynamic>? maybeData =
                    items.length > index ? items[index] : null;
                return _buildPinnedItemCard(
                  data: maybeData,
                  isDarkMode: isDarkMode,
                  onTap: () {
                    if (isVipSlot && !_isVip) {
                      _showVipPopupForCustomization();
                      return;
                    }
                    if (maybeData == null) {
                      _selectItemToPin(index: index, itemType: itemType);
                    } else {
                      _handlePinTap(
                        maybeData,
                        itemType,
                      ); // APPEL DU NOUVEAU POPUP
                    }
                  },
                  onLongPress:
                      (maybeData != null && !(isVipSlot && !_isVip))
                          ? () =>
                              _showPinOptionsSheet(maybeData, itemType, index)
                          : null,
                  isVipLocked: isVipSlot && !_isVip,
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPinnedItemCard({
    required Map<String, dynamic>? data,
    required bool isDarkMode,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    bool isVipLocked = false,
  }) {
    if (isVipLocked) {
      return GestureDetector(
        onTap: onTap,
        child: Container(
          width: 150,
          height: 160,
          margin: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color:
                isDarkMode
                    ? Colors.grey.shade800.withOpacity(0.5)
                    : Colors.grey.shade200.withOpacity(0.5),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.amber.shade600, width: 1.5),
          ),
          child: Center(
            child: Icon(Icons.star, color: Colors.amber.shade700, size: 50),
          ),
        ),
      );
    }

    if (data == null) {
      return GestureDetector(
        onTap: onTap,
        child: Container(
          width: 150,
          height: 160,
          margin: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Center(
            child: Icon(
              Icons.add_circle_outline,
              color: Theme.of(context).colorScheme.primary,
              size: 50,
            ),
          ),
        ),
      );
    }

    final String shape = data['pin_shape'] ?? 'carrer';
    final String color = data['pin_color'] ?? 'bleu';
    final String assetPath = 'assets/${shape}_${color}.png';

    final String contentText =
        data['texte1'] ?? data['texte'] ?? 'Contenu indisponible';
    final String contentDate = _formatDate(data['date']);

    final EdgeInsets contentPadding;
    switch (shape) {
      case 'coeur':
        contentPadding = const EdgeInsets.fromLTRB(24, 48, 24, 14);
        break;
      case 'etoile':
        contentPadding = const EdgeInsets.fromLTRB(28, 40, 28, 16);
        break;
      case 'rond':
        contentPadding = const EdgeInsets.all(22);
        break;
      default:
        contentPadding = const EdgeInsets.fromLTRB(16, 16, 16, 8);
    }

    final Color dateChipColor =
        isDarkMode
            ? Colors.white.withOpacity(0.14)
            : Colors.black.withOpacity(0.42);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        width: 150,
        height: 192,
        margin: const EdgeInsets.only(right: 16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              assetPath,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.broken_image,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: contentPadding.copyWith(
                bottom: contentPadding.bottom + 12,
              ),
              child: Align(
                alignment: Alignment.center,
                child: Text(
                  contentText,
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    height: 1.3,
                    shadows: [Shadow(blurRadius: 4.0, color: Colors.black54)],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: dateChipColor,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.18),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    contentDate,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                      shadows: [Shadow(blurRadius: 3.0, color: Colors.black87)],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showIAPersonalizationDialog() async {
    String? selectedIAPreference = await showDialog<String>(
      context: context,
      builder: (context) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        final dialogColor =
            isDarkMode ? Colors.blueGrey.shade900 : Colors.white;
        final textColor = isDarkMode ? Colors.white : Colors.black;
        final activeColor = Theme.of(context).colorScheme.primary;

        return AlertDialog(
          backgroundColor: dialogColor,
          title: Text(
            'Personnalisation de l\'IA',
            style: TextStyle(color: textColor),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                title: Text(
                  AppLocalizations.of(context)?.aiBasedOnFeeling ??
                      'IA basée sur mon ressenti',
                  style: TextStyle(color: textColor),
                ),
                value: 'ressenti',
                groupValue: _iaPreference,
                onChanged: (value) {
                  Navigator.pop(context, value);
                },
                activeColor: activeColor,
              ),
              RadioListTile<String>(
                title: Text(
                  AppLocalizations.of(context)?.aiBasedOnDayQuality ??
                      'IA basée sur ma qualité de journée',
                  style: TextStyle(color: textColor),
                ),
                value: 'qualite_journee',
                groupValue: _iaPreference,
                onChanged: (value) {
                  Navigator.pop(context, value);
                },
                activeColor: activeColor,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppLocalizations.of(context)?.cancel ?? 'Annuler',
                style: TextStyle(
                  color: isDarkMode ? Colors.red.shade300 : Colors.red,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (selectedIAPreference != null) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('iaPreference', selectedIAPreference);
      if (mounted) {
        setState(() {
          _iaPreference = selectedIAPreference;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.aiPreferenceUpdated ??
                  'Préférence IA mise à jour!',
            ),
          ),
        );
      }
    }
  }

  Future<void> _launchOnboardingTutorial() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const OnboardingTutorialPage()));
  }

  void _showPersonalizationDialog() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool currentProfileCardBlur = _profileCardBlurEnabled;
    final String initialThemeMode = prefs.getString('themeMode') ?? 'system';

    String currentThemeMode = prefs.getString('themeMode') ?? 'system';
    String selectedAppColor = prefs.getString('appColor') ?? appColorNotifier.value;
    String selectedCardColor = prefs.getString('cardColor') ?? 'bleu';
    String selectedCardAnimation =
        prefs.getString('cardAnimation') ?? 'rebondissant';
    String selectedJourneeCardColor =
        prefs.getString('journeeCardColor') ?? 'bleu';
    String selectedJourneeAnimation =
        prefs.getString('journeeAnimation') ?? 'rebondissant';
    String selectedCardDesign = prefs.getString('cardDesign') ?? 'carrer';
    String selectedJourneeCardDesign =
        prefs.getString('journeeCardDesign') ?? 'carrer';
    String selectedAnimationSpeed =
        prefs.getString('animationSpeed') ?? 'normal';
    String selectedCardSize = prefs.getString('cardSize') ?? 'normal';

    bool forceGlobalJourneeColor =
        prefs.getBool('forceGlobalJourneeColor') ?? false;
    bool forceGlobalSouvenirColor =
        prefs.getBool('forceGlobalSouvenirColor') ?? false;

    final l10n = AppLocalizations.of(context);
    final Map<String, String> animationLabels = {
      'rebondissant': l10n?.animBouncyDefault ?? 'Rebondissant (Défaut)',
      'rotation': l10n?.animRotation ?? 'Rotation',
      'changer': l10n?.animFade ?? 'Fondu',
      'flottant': l10n?.animFloatingVip ?? 'Flottant (VIP)',
      'pulsation': l10n?.animPulseVip ?? 'Pulsation (VIP)',
    };
    final Map<String, String> designLabels = {
      'carrer': l10n?.shapeSquareDefault ?? 'Carré (Défaut)',
      'rectangle': l10n?.shapeRectangle ?? 'Rectangle',
      'coeur': l10n?.shapeHeart ?? 'Coeur',
      'etoile': l10n?.shapeStarVip ?? 'Étoile (VIP)',
      'rond': l10n?.shapeRound ?? 'Rond',
    };
    final Map<String, String> speedLabels = {
      'lent': l10n?.speedSlow ?? 'Lente',
      'normal': l10n?.sizeNormalDefault ?? 'Normale (Défaut)',
      'rapide': l10n?.speedFast ?? 'Rapide',
    };
    final Map<String, String> sizeLabels = {
      'tres_petit': l10n?.sizeVerySmallVip ?? 'Très Petit (VIP)',
      'petit': l10n?.sizeSmallVip ?? 'Petit (VIP)',
      'normal': l10n?.sizeNormalShortDefault ?? 'Normal (Défaut)',
      'gros': l10n?.sizeLargeVip ?? 'Gros (VIP)',
    };
    final List<_ColorOption> colorOptions = [
      _ColorOption(
        'bleu',
        Colors.blue.shade300,
        AppLocalizations.of(context)?.blueDefault ?? 'Bleu (Défaut)',
      ),
      _ColorOption('vert', Colors.green.shade300, 'Vert'),
      _ColorOption('rouge', Colors.red.shade300, 'Rouge'),
      _ColorOption(
        'orange',
        Colors.orange.shade300,
        'Orange (VIP)',
        isVip: true,
      ),
      _ColorOption('jaune', Colors.yellow.shade400, 'Jaune (VIP)', isVip: true),
      _ColorOption(
        'violet',
        Colors.purple.shade300,
        'Violet (VIP)',
        isVip: true,
      ),
      _ColorOption('rose', Colors.pink.shade200, 'Rose (VIP)', isVip: true),
      _ColorOption('blanc', Colors.grey.shade200, 'Blanc (VIP)', isVip: true),
    ];

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateInDialog) {
            final isDialogDarkMode =
                Theme.of(context).brightness == Brightness.dark;
            final textColor = isDialogDarkMode ? Colors.white : Colors.black;
            final selectedAppColorOption = AppTheme.optionFor(selectedAppColor);
            final activeAccentColor =
                isDialogDarkMode
                    ? selectedAppColorOption.darkPrimary
                    : selectedAppColorOption.lightPrimary;
            final dialogBgColor =
                isDialogDarkMode
                    ? AppTheme.neutralDarkCardBg
                    : Colors.white;

            void updateSelection(String type, dynamic value) {
              setStateInDialog(() {
                switch (type) {
                  case 'themeMode':
                    currentThemeMode = value;
                    break;
                  case 'appColor':
                    selectedAppColor = value;
                    break;
                  case 'cardColor':
                    selectedCardColor = value;
                    break;
                  case 'cardAnimation':
                    selectedCardAnimation = value;
                    break;
                  case 'journeeColor':
                    selectedJourneeCardColor = value;
                    break;
                  case 'journeeAnimation':
                    selectedJourneeAnimation = value;
                    break;
                  case 'cardDesign':
                    selectedCardDesign = value;
                    break;
                  case 'journeeDesign':
                    selectedJourneeCardDesign = value;
                    break;
                  case 'speed':
                    selectedAnimationSpeed = value;
                    break;
                  case 'cardSize':
                    selectedCardSize = value;
                    break;
                  case 'profileBlur':
                    currentProfileCardBlur = value;
                    break;
                  case 'forceJournee':
                    forceGlobalJourneeColor = value;
                    break;
                  case 'forceSouvenir':
                    forceGlobalSouvenirColor = value;
                    break;
                }
              });
            }

            return AlertDialog(
              backgroundColor: dialogBgColor,
              title: Text(
                AppLocalizations.of(context)?.customization ??
                    'Personnalisation',
                style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionTitle(
                      AppLocalizations.of(context)?.appTheme ??
                          'Thème de l\'application',
                      textColor,
                    ),
                    _buildThemeModeSelection(
                      currentThemeMode,
                      (v) => updateSelection('themeMode', v),
                      isDialogDarkMode,
                      activeColor: activeAccentColor,
                    ),
                    const Divider(height: 24),

                    _buildSectionTitle(
                      AppLocalizations.of(context)?.appColorTitle ??
                          'Couleur de l\'application',
                      textColor,
                    ),
                    _buildAppColorSelection(
                      selectedAppColor: selectedAppColor,
                      onChanged: (v) => updateSelection('appColor', v),
                      isDarkMode: isDialogDarkMode,
                    ),
                    const Divider(height: 24),

                    _buildSectionTitle(
                      AppLocalizations.of(context)?.publicProfileBackground ??
                          'Arrière-plan du profil public',
                      textColor,
                    ),
                    SwitchListTile(
                      title: Text(
                        AppLocalizations.of(context)?.enableBlurOnCards ??
                            'Activer le flou sur les cartes',
                        style: TextStyle(color: textColor),
                      ),
                      subtitle: Text(
                        'Rend les cartes semi-transparentes et floute le fond.',
                        style: TextStyle(
                          color:
                              isDialogDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                          fontSize: 12,
                        ),
                      ),
                      value: currentProfileCardBlur,
                      onChanged: (val) => updateSelection('profileBlur', val),
                      activeColor: activeAccentColor,
                      secondary: Icon(
                        Icons.blur_on,
                        color:
                            isDialogDarkMode ? Colors.white70 : Colors.black87,
                      ),
                    ),
                    const Divider(height: 24),

                    _buildSectionTitle(
                      AppLocalizations.of(context)?.cardDesign ??
                          'Design des cartes',
                      textColor,
                    ),
                    _buildDropdown(
                      'Souvenirs',
                      designLabels,
                      selectedCardDesign,
                      (v) => updateSelection('cardDesign', v),
                      isDialogDarkMode,
                      vipOptions: ['etoile'],
                    ),
                    _buildDropdown(
                      AppLocalizations.of(context)?.journeesLabel ?? 'Journées',
                      designLabels,
                      selectedJourneeCardDesign,
                      (v) => updateSelection('journeeDesign', v),
                      isDialogDarkMode,
                      vipOptions: ['etoile'],
                    ),
                    const Divider(height: 24),

                    _buildSectionTitle(
                      AppLocalizations.of(context)?.cardColorLabel ??
                          'Couleur des cartes',
                      textColor,
                    ),
                    _buildColorGrid(
                      options: colorOptions,
                      selectedValue: selectedCardColor,
                      onChanged: (v) => updateSelection('cardColor', v),
                      isDarkMode: isDialogDarkMode,
                      title:
                          AppLocalizations.of(context)?.mySouvenirs ??
                          "Souvenirs",
                    ),
                    const SizedBox(height: 16),
                    _buildColorGrid(
                      options: colorOptions,
                      selectedValue: selectedJourneeCardColor,
                      onChanged: (v) => updateSelection('journeeColor', v),
                      isDarkMode: isDialogDarkMode,
                      title:
                          AppLocalizations.of(context)?.journeesLabel ??
                          'Journées',
                    ),
                    const Divider(height: 24),

                    _buildSectionTitle(
                      AppLocalizations.of(context)?.forceGlobalColors ??
                          'Forcer les couleurs globales',
                      textColor,
                    ),
                    SwitchListTile(
                      title: Text(
                        AppLocalizations.of(context)?.forJournees ??
                            'Pour les Journées',
                        style: TextStyle(color: textColor),
                      ),
                      subtitle: Text(
                        AppLocalizations.of(
                              context,
                            )?.ignoreLocalJourneeColors ??
                            'Ignore les couleurs locales définies dans les journées',
                        style: TextStyle(
                          color:
                              isDialogDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                          fontSize: 12,
                        ),
                      ),
                      value: forceGlobalJourneeColor,
                      onChanged: (val) => updateSelection('forceJournee', val),
                      activeColor: activeAccentColor,
                    ),
                    SwitchListTile(
                      title: Text(
                        AppLocalizations.of(context)?.forSouvenirs ??
                            'Pour les Souvenirs',
                        style: TextStyle(color: textColor),
                      ),
                      subtitle: Text(
                        AppLocalizations.of(
                              context,
                            )?.ignoreLocalSouvenirColors ??
                            'Ignore les couleurs locales définies dans les souvenirs',
                        style: TextStyle(
                          color:
                              isDialogDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                          fontSize: 12,
                        ),
                      ),
                      value: forceGlobalSouvenirColor,
                      onChanged: (val) => updateSelection('forceSouvenir', val),
                      activeColor: activeAccentColor,
                    ),

                    _buildSectionTitle(
                      'Animation des cartes',
                      textColor,
                    ),
                    _buildDropdown(
                      AppLocalizations.of(context)?.mySouvenirs ?? 'Souvenirs',
                      animationLabels,
                      selectedCardAnimation,
                      (v) => updateSelection('cardAnimation', v),
                      isDialogDarkMode,
                      vipOptions: ['flottant', 'pulsation'],
                    ),
                    _buildDropdown(
                      AppLocalizations.of(context)?.journeesLabel ?? 'Journées',
                      animationLabels,
                      selectedJourneeAnimation,
                      (v) => updateSelection('journeeAnimation', v),
                      isDialogDarkMode,
                      vipOptions: ['flottant', 'pulsation'],
                    ),
                    const Divider(height: 24),

                    _buildSectionTitle(
                      AppLocalizations.of(context)?.animationSpeed ??
                          "Vitesse d'animation",
                      textColor,
                    ),
                    _buildSelectionOptions(
                      options: speedLabels.keys.toList(),
                      labels: speedLabels,
                      selectedValue: selectedAnimationSpeed,
                      onChanged: (v) => updateSelection('speed', v),
                      isDarkMode: isDialogDarkMode,
                    ),
                    const Divider(height: 24),

                    _buildSectionTitle(
                      AppLocalizations.of(context)?.cardSize ??
                          'Taille des cartes',
                      textColor,
                    ),
                    _buildSelectionOptions(
                      options: sizeLabels.keys.toList(),
                      labels: sizeLabels,
                      selectedValue: selectedCardSize,
                      onChanged: (v) => updateSelection('cardSize', v),
                      isDarkMode: isDialogDarkMode,
                      vipOptions: ['tres_petit', 'petit', 'gros'],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(
                    AppLocalizations.of(context)?.cancel ?? 'Annuler',
                    style: TextStyle(
                      color:
                          isDialogDarkMode ? Colors.red.shade300 : Colors.red,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final bool shouldPromptRestart =
                        await _savePersonalizationPreferences(
                          themeMode: currentThemeMode,
                          appColor: selectedAppColor,
                          cardColor: selectedCardColor,
                          cardAnimation: selectedCardAnimation,
                          journeeCardColor: selectedJourneeCardColor,
                          journeeAnimation: selectedJourneeAnimation,
                          cardDesign: selectedCardDesign,
                          journeeCardDesign: selectedJourneeCardDesign,
                          animationSpeed: selectedAnimationSpeed,
                          cardSize: selectedCardSize,
                          profileCardBlurEnabled: currentProfileCardBlur,
                          forceGlobalJourneeColor: forceGlobalJourneeColor,
                          forceGlobalSouvenirColor: forceGlobalSouvenirColor,
                        );
                    if (mounted) Navigator.pop(dialogContext);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: activeAccentColor,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    AppLocalizations.of(context)?.save ?? 'Enregistrer',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showNotificationSettingsDialog() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor:
          _appBrightness == Brightness.dark ? Colors.grey[900] : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return FutureBuilder<DocumentSnapshot>(
          future: _firestore.collection('users').doc(currentUser.uid).get(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final data = snapshot.data?.data() as Map<String, dynamic>?;
            final Map<String, dynamic> prefs =
                data?['notificationPrefs'] as Map<String, dynamic>? ?? {};

            return StatefulBuilder(
              builder: (BuildContext context, StateSetter setModalState) {
                final isDark = _appBrightness == Brightness.dark;
                final textColor = isDark ? Colors.white : Colors.black;

                Widget buildToggle(String key, String label, IconData icon) {
                  return SwitchListTile(
                    title: Text(label, style: TextStyle(color: textColor)),
                    secondary: Icon(icon, color: Theme.of(context).colorScheme.primary),
                    activeColor: Theme.of(context).colorScheme.primary,
                    value: prefs[key] ?? true,
                    onChanged: (val) async {
                      final previous = prefs[key] ?? true;
                      setModalState(() => prefs[key] = val);
                      try {
                        await _firestore
                            .collection('users')
                            .doc(currentUser.uid)
                            .set({
                              'notificationPrefs': {key: val},
                            }, SetOptions(merge: true));
                      } catch (e) {
                        setModalState(() => prefs[key] = previous);
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Impossible de sauvegarder la préférence.',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
                  );
                }

                return DraggableScrollableSheet(
                  initialChildSize: 0.7,
                  maxChildSize: 0.9,
                  minChildSize: 0.4,
                  expand: false,
                  builder:
                      (_, controller) => ListView(
                        controller: controller,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Text(
                              AppLocalizations.of(context)?.notifications ??
                                  'Notifications',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          buildToggle(
                            'post_amis',
                            AppLocalizations.of(context)?.notifFriendsPosts ??
                                'Nouveaux posts de mes amis',
                            Icons.auto_stories,
                          ),
                          buildToggle(
                            'demande_amis',
                            AppLocalizations.of(context)?.notifFriendRequests ??
                                "Demandes d'amis",
                            Icons.person_add,
                          ),
                          buildToggle(
                            'amis_retour',
                            AppLocalizations.of(
                                  context,
                                )?.notifFriendsAccepted ??
                                'Amis qui m\'ont accepté',
                            Icons.how_to_reg,
                          ),
                          buildToggle(
                            'mentions_tags',
                            AppLocalizations.of(context)?.notifMentionsTags ??
                                'Mentions',
                            Icons.alternate_email,
                          ),
                          buildToggle(
                            'commentaires',
                            AppLocalizations.of(
                                  context,
                                )?.notifCommentsOnPosts ??
                                'Commentaires sur mes posts',
                            Icons.chat_bubble_outline,
                          ),
                          buildToggle(
                            'reactions',
                            AppLocalizations.of(
                                  context,
                                )?.notifReactionsOnPosts ??
                                'Réactions sur mes posts',
                            Icons.favorite_border,
                          ),
                          const Divider(),
                          buildToggle(
                            'memories',
                            AppLocalizations.of(
                                  context,
                                )?.notifMemoriesThisDay ??
                                'Memories (Ce jour-là)',
                            Icons.history,
                          ),
                          buildToggle(
                            'post_populaire',
                            AppLocalizations.of(context)?.notifPopularPosts ??
                                'Posts populaires de mes amis',
                            Icons.trending_up,
                          ),
                          buildToggle(
                            'recommandations',
                            AppLocalizations.of(
                                  context,
                                )?.notifFriendRecommendations ??
                                "Recommandations d'amis",
                            Icons.people_alt,
                          ),
                        ],
                      ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildSectionTitle(String title, Color textColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 16,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildThemeModeSelection(
    String currentThemeMode,
    ValueChanged<String> onChanged,
    bool isDarkMode, {
    Color? activeColor,
  }) {
    final radioActiveColor = activeColor ?? Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        RadioListTile<String>(
          title: Text(
            AppLocalizations.of(context)?.themeLight ?? 'Clair',
            style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
          ),
          value: 'light',
          groupValue: currentThemeMode,
          onChanged: (val) => onChanged(val!),
          activeColor: radioActiveColor,
        ),
        RadioListTile<String>(
          title: Text(
            AppLocalizations.of(context)?.themeDark ?? 'Sombre',
            style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
          ),
          value: 'dark',
          groupValue: currentThemeMode,
          onChanged: (val) => onChanged(val!),
          activeColor: radioActiveColor,
        ),
        RadioListTile<String>(
          title: Text(
            AppLocalizations.of(context)?.themeSystem ?? 'Système',
            style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
          ),
          value: 'system',
          groupValue: currentThemeMode,
          onChanged: (val) => onChanged(val!),
          activeColor: radioActiveColor,
        ),
      ],
    );
  }

  String _localizedAppColorLabel(BuildContext context, AppColorThemeOption option) {
    final l10n = AppLocalizations.of(context);
    switch (option.key) {
      case 'bleu':
        return l10n?.appColorBlue ?? option.label;
      case 'violet':
        return l10n?.appColorViolet ?? option.label;
      case 'emeraude':
        return l10n?.appColorEmerald ?? option.label;
      case 'rose':
        return l10n?.appColorRose ?? option.label;
      case 'turquoise':
        return l10n?.appColorTurquoise ?? option.label;
      case 'indigo':
        return l10n?.appColorIndigo ?? option.label;
      case 'ambre':
        return l10n?.appColorAmber ?? option.label;
      case 'corail':
        return l10n?.appColorCoral ?? option.label;
      case 'bordeaux':
        return l10n?.appColorBurgundy ?? option.label;
      default:
        return option.label;
    }
  }

  Widget _buildAppColorSelection({
    required String selectedAppColor,
    required ValueChanged<String> onChanged,
    required bool isDarkMode,
  }) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.appColorSubtitle ??
              'Bleu et Violet sont gratuits. Les autres couleurs sont réservées aux membres Premium.',
          style: TextStyle(
            fontSize: 12,
            color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 12,
          children: AppTheme.colorOptions.map((option) {
            final isSelected = selectedAppColor == option.key;
            final isLocked = option.isPremium && !_isVip;
            final swatchColor =
                isDarkMode ? option.darkPrimary : option.lightPrimary;

            return GestureDetector(
              onTap: () {
                if (isLocked) {
                  _showVipPopupForCustomization();
                } else {
                  onChanged(option.key);
                }
              },
              child: SizedBox(
                width: 72,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                swatchColor,
                                Color.lerp(swatchColor, Colors.black, 0.22)!,
                              ],
                            ),
                            border: isSelected
                                ? Border.all(
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black87,
                                    width: 3,
                                  )
                                : Border.all(
                                    color: swatchColor.withValues(alpha: 0.3),
                                    width: 1.5,
                                  ),
                            boxShadow: [
                              BoxShadow(
                                color: swatchColor.withValues(
                                  alpha: isSelected ? 0.45 : 0.2,
                                ),
                                blurRadius: isSelected ? 10 : 5,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 24,
                                )
                              : isLocked
                                  ? Container(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.black.withValues(alpha: 0.35),
                                      ),
                                      child: const Icon(
                                        Icons.lock_rounded,
                                        color: Colors.amber,
                                        size: 20,
                                      ),
                                    )
                                  : null,
                        ),
                        if (option.isPremium)
                          Positioned(
                            right: 0,
                            top: 0,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade700,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDarkMode
                                      ? Colors.black
                                      : Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.star_rounded,
                                color: Colors.white,
                                size: 10,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      option.key == 'bleu'
                          ? '${_localizedAppColorLabel(context, option)}\n(${l10n?.defaultTag ?? 'Défaut'})'
                          : _localizedAppColorLabel(context, option),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isDarkMode ? Colors.white : Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildColorGrid({
    required List<_ColorOption> options,
    required String selectedValue,
    required ValueChanged<String> onChanged,
    required bool isDarkMode,
    String? title,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Text(
            title,
            style: TextStyle(
              color: isDarkMode ? Colors.white70 : Colors.black87,
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children:
              options.map((option) {
                final isDisabled = option.isVip && !_isVip;
                return GestureDetector(
                  onTap:
                      () =>
                          isDisabled
                              ? _showVipPopupForCustomization()
                              : onChanged(option.value),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          color: option.color,
                          borderRadius: BorderRadius.circular(10),
                          border:
                              selectedValue == option.value
                                  ? Border.all(
                                    color: Theme.of(context).colorScheme.primary,
                                    width: 3,
                                  )
                                  : null,
                          boxShadow: [
                            BoxShadow(
                              color:
                                  isDarkMode
                                      ? Colors.black.withOpacity(0.3)
                                      : Colors.grey.withOpacity(0.2),
                              blurRadius: 5,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            option.label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color:
                                  option.color.computeLuminance() > 0.5
                                      ? Colors.black
                                      : Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                      if (isDisabled)
                        Container(
                          width: 70,
                          height: 70,
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.star,
                            color: Colors.amber.shade700,
                            size: 30,
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
        ),
      ],
    );
  }

  Widget _buildDropdown(
    String title,
    Map<String, String> items,
    String selectedValue,
    ValueChanged<String> onChanged,
    bool isDarkMode, {
    List<String> vipOptions = const [],
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              color: isDarkMode ? Colors.white70 : Colors.black87,
            ),
          ),
          DropdownButton<String>(
            value: selectedValue,
            dropdownColor: isDarkMode ? Colors.blueGrey.shade800 : Colors.white,
            onChanged: (String? newValue) {
              if (newValue != null) {
                if (vipOptions.contains(newValue) && !_isVip) {
                  _showVipPopupForCustomization();
                } else {
                  onChanged(newValue);
                }
              }
            },
            items:
                items.entries.map<DropdownMenuItem<String>>((entry) {
                  final bool isVip = vipOptions.contains(entry.key);
                  return DropdownMenuItem<String>(
                    value: entry.key,
                    child: Row(
                      children: [
                        Text(
                          entry.value,
                          style: TextStyle(
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                        ),
                        if (isVip) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.star,
                            size: 14,
                            color: Colors.amber.shade700,
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionOptions({
    required List<String> options,
    required Map<String, String> labels,
    required String selectedValue,
    required ValueChanged<String> onChanged,
    required bool isDarkMode,
    List<String> vipOptions = const [],
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children:
          options.map((option) {
            final isSelected = selectedValue == option;
            final isVipOption = vipOptions.contains(option);
            final bool isDisabled = isVipOption && !_isVip;

            return GestureDetector(
              onTap:
                  () =>
                      isDisabled
                          ? _showVipPopupForCustomization()
                          : onChanged(option),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color:
                      isSelected
                          ? Theme.of(context).colorScheme.primary
                          : (isDisabled
                              ? (isDarkMode
                                  ? Colors.grey.shade800
                                  : Colors.grey.shade300)
                              : (isDarkMode
                                  ? Colors.blueGrey.shade700
                                  : Colors.grey.shade200)),
                  borderRadius: BorderRadius.circular(20),
                  border:
                      isSelected
                          ? Border.all(color: Colors.white, width: 1.5)
                          : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      labels[option] ?? option.capitalize(),
                      style: TextStyle(
                        color:
                            isDisabled
                                ? Colors.grey.shade500
                                : (isSelected
                                    ? Colors.white
                                    : (isDarkMode
                                        ? Colors.white70
                                        : Colors.black87)),
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    if (isVipOption) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.star, color: Colors.amber.shade700, size: 14),
                    ],
                  ],
                ),
              ),
            );
          }).toList(),
    );
  }

  // Dans profil_page.dart, remplacez _savePersonalizationPreferences :

  Future<bool> _savePersonalizationPreferences({
    required String themeMode,
    required String appColor,
    required String cardColor,
    required String cardAnimation,
    required String journeeCardColor,
    required String journeeAnimation,
    required String cardDesign,
    required String animationSpeed,
    required String journeeCardDesign,
    required String cardSize,
    required bool profileCardBlurEnabled,
    required bool forceGlobalJourneeColor,
    required bool forceGlobalSouvenirColor,
  }) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('themeMode', themeMode);
      await prefs.setString('appColor', appColor);
      await prefs.setString('journeeCardColor', journeeCardColor);
      await prefs.setString('journeeAnimation', journeeAnimation);
      await prefs.setString('cardColor', cardColor);
      await prefs.setString('cardDesign', cardDesign);
      await prefs.setString('cardAnimation', cardAnimation);
      await prefs.setString('animationSpeed', animationSpeed);
      await prefs.setString('journeeCardDesign', journeeCardDesign);
      await prefs.setString('cardSize', cardSize);
      await prefs.setBool('forceGlobalJourneeColor', forceGlobalJourneeColor);
      await prefs.setBool('forceGlobalSouvenirColor', forceGlobalSouvenirColor);
      await prefs.setBool('profileCardBlurEnabled', profileCardBlurEnabled);

      await _firestore.collection('users').doc(_currentUser.uid).update({
        'profileCardBlurEnabled': profileCardBlurEnabled,
      });

      try {
        await _firestore.collection('users').doc(_currentUser.uid).update({
          'personalizationPreferences': {
            'themeMode': themeMode,
            'appColor': appColor,
            'cardColor': cardColor,
            'cardAnimation': cardAnimation,
            'journeeCardColor': journeeCardColor,
            'journeeAnimation': journeeAnimation,
            'cardDesign': cardDesign,
            'journeeCardDesign': journeeCardDesign,
            'animationSpeed': animationSpeed,
            'cardSize': cardSize,
            'forceGlobalJourneeColor': forceGlobalJourneeColor,
            'forceGlobalSouvenirColor': forceGlobalSouvenirColor,
          },
        });
      } catch (_) {
        print(
          'Impossible de mettre à jour personalizationPreferences dans Firestore',
        );
      }

      if (mounted) {
        // MISE À JOUR IMMÉDIATE DU NOTIFIER GLOBAL POUR QUE TOUTE L'APP CHANGE SANS REDÉMARRER
        if (themeMode == 'dark') {
          appBrightnessNotifier.value = Brightness.dark;
        } else if (themeMode == 'light') {
          appBrightnessNotifier.value = Brightness.light;
        } else {
          appBrightnessNotifier.value =
              WidgetsBinding.instance.platformDispatcher.platformBrightness;
        }
        appColorNotifier.value = appColor;

        setState(() {
          _appBrightness = appBrightnessNotifier.value;
          _profileCardBlurEnabled = profileCardBlurEnabled;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.prefsAndThemeApplied ??
                  'Préférences et thème appliqués instantanément !',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.saveFailedPrefix(e.toString()) ??
                  'Échec de l\'enregistrement: $e',
            ),
          ),
        );
      }
      return false;
    }
  }

  Future<void> _logout() async {
    try {
      await _auth.signOut();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const InscriptionPage()),
          (_) => false,
        );
      }
    } catch (e) {
      print('Erreur de déconnexion : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.logoutFailedPrefix(e.toString()) ??
                  'Échec de la déconnexion: $e',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showBlockedUsersDialog() async {
    final isDark = _appBrightness == Brightness.dark;
    List<String> blockedIds = [];
    Map<String, String> namesMap = {};

    try {
      final meDoc =
          await _firestore.collection('users').doc(_currentUser.uid).get();
      final raw = meDoc.data()?['blockedUsers'];
      if (raw is List) {
        blockedIds = raw.whereType<String>().toList();
      }
      for (final uid in blockedIds) {
        try {
          final uDoc = await _firestore.collection('users').doc(uid).get();
          final uData = uDoc.data();
          namesMap[uid] =
              (uData?['username'] as String?)?.isNotEmpty == true
                  ? '@${uData!['username']}'
                  : ((uData?['name'] as String?)?.isNotEmpty == true
                      ? uData!['name'] as String
                      : 'Utilisateur');
        } catch (_) {
          namesMap[uid] = 'Utilisateur';
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossible de charger les utilisateurs bloqués : $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (context, setDState) => AlertDialog(
                  backgroundColor: isDark ? Colors.grey[900] : Colors.white,
                  title: Text(
                    'Utilisateurs bloqués',
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  content: SizedBox(
                    width: double.maxFinite,
                    child:
                        blockedIds.isEmpty
                            ? Text(
                              'Aucun utilisateur bloqué.',
                              style: TextStyle(
                                color:
                                    isDark
                                        ? Colors.grey.shade400
                                        : Colors.grey.shade600,
                              ),
                            )
                            : ListView.separated(
                              shrinkWrap: true,
                              itemCount: blockedIds.length,
                              separatorBuilder:
                                  (_, __) => const Divider(height: 1),
                              itemBuilder: (_, index) {
                                final uid = blockedIds[index];
                                final label = namesMap[uid] ?? 'Utilisateur';
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(
                                    Icons.person_off_outlined,
                                  ),
                                  title: Text(
                                    label,
                                    style: TextStyle(
                                      color:
                                          isDark
                                              ? Colors.white
                                              : Colors.black87,
                                    ),
                                  ),
                                  trailing: TextButton(
                                    onPressed: () async {
                                      try {
                                        await _firestore
                                            .collection('users')
                                            .doc(_currentUser.uid)
                                            .update({
                                              'blockedUsers':
                                                  FieldValue.arrayRemove([uid]),
                                            });
                                        if (ctx.mounted) {
                                          setDState(() {
                                            blockedIds.remove(uid);
                                          });
                                        }
                                      } catch (e) {
                                        if (mounted) {
                                          ScaffoldMessenger.of(
                                            this.context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Erreur lors du déblocage : $e',
                                              ),
                                              backgroundColor: Colors.red,
                                            ),
                                          );
                                        }
                                      }
                                    },
                                    child: const Text('Débloquer'),
                                  ),
                                );
                              },
                            ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        AppLocalizations.of(context)?.closeBtn ?? 'Fermer',
                      ),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              AppLocalizations.of(context)?.deleteAccountConfirmTitle ??
                  'Supprimer mon compte ?',
            ),
            content: Text(
              AppLocalizations.of(context)?.deleteAccountConfirmContent ??
                  'Cette action est irréversible. Toutes vos journées, souvenirs, '
                      'photos et votre autobiographie seront définitivement supprimés.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler'),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  AppLocalizations.of(context)?.deletePermanently ??
                      'Supprimer définitivement',
                ),
              ),
            ],
          ),
    );

    if (confirm != true || !mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => const PopScope(
            canPop: false,
            child: Center(child: CircularProgressIndicator()),
          ),
    );

    try {
      final uid = _currentUser.uid;

      // 1. Tenter la suppression sécurisée via Cloud Function (évite les erreurs requires-recent-login et nettoie tout atomiquement)
      bool deletedViaCloudFunction = false;
      try {
        final callable = FirebaseFunctions.instance.httpsCallable(
          'deleteUserAccount',
        );
        await callable.call();
        deletedViaCloudFunction = true;
      } catch (cfError) {
        debugPrint(
          'Suppression via Cloud Function non aboutie ($cfError), exécution client de secours.',
        );
      }

      if (!deletedViaCloudFunction) {
        final lastSignIn = _currentUser.metadata.lastSignInTime;
        if (lastSignIn != null &&
            DateTime.now().difference(lastSignIn).inMinutes > 5) {
          throw FirebaseAuthException(
            code: 'requires-recent-login',
            message:
                'Veuillez vous reconnecter avant de supprimer votre compte.',
          );
        }
        // Fallback sécurisé :
        // 1. Supprimer les journées
        final jDocs =
            await _firestore
                .collection('journees')
                .where('userId', isEqualTo: uid)
                .get();
        for (var doc in jDocs.docs) {
          await doc.reference.delete();
        }

        // 2. Supprimer les souvenirs
        final sDocs =
            await _firestore
                .collection('souvenirs')
                .where('userId', isEqualTo: uid)
                .get();
        for (var doc in sDocs.docs) {
          await doc.reference.delete();
        }

        // 3. Supprimer les chapitres d'autobiographie
        final chapDocs =
            await _firestore
                .collection('users')
                .doc(uid)
                .collection('chapters')
                .get();
        for (var doc in chapDocs.docs) {
          await doc.reference.delete();
        }

        // 4. Supprimer les capsules temporelles (collection racine time_capsules)
        final capDocs =
            await _firestore
                .collection('time_capsules')
                .where('userId', isEqualTo: uid)
                .get();
        for (var doc in capDocs.docs) {
          await doc.reference.delete();
        }

        // 5. Libérer le pseudo
        if (_username.isNotEmpty) {
          await _firestore
              .collection('usernames')
              .doc(_username.toLowerCase())
              .delete()
              .catchError((_) {});
        }

        // 6. Supprimer le document utilisateur
        await _firestore
            .collection('users')
            .doc(uid)
            .delete()
            .catchError((_) {});

        // 7. Supprimer le compte Firebase Auth
        await _currentUser.delete();
      }

      // Purge explicite de la session locale
      await _auth.signOut();

      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop(); // fermer loader
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const InscriptionPage()),
          (_) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      if (e.code == 'requires-recent-login') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)?.reauthBeforeDeleteAccount ??
                    'Pour des raisons de sécurité, veuillez vous reconnecter avant de supprimer votre compte.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${AppLocalizations.of(context)?.errorPrefix ?? "Erreur : "}${e.message}',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${AppLocalizations.of(context)?.deleteError ?? "Erreur lors de la suppression : "}$e',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // --- DIALOGUE CHANGEMENT DE PSEUDO (1 FOIS / MOIS) ---
  void _showChangeUsernameDialog() {
    final controller = TextEditingController(text: _username);
    bool isLoading = false;
    String error = '';
    final usernameRegex = RegExp(r'^[a-zA-Z0-9_]{3,20}$');

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (context, setDState) => AlertDialog(
                  title: Text(
                    AppLocalizations.of(context)?.changeUsername ??
                        "Changer de nom d'utilisateur",
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        "Vous ne pouvez changer de pseudo qu'une seule fois tous les 30 jours.",
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: controller,
                        decoration: InputDecoration(
                          labelText:
                              AppLocalizations.of(context)?.newUsername ??
                              "Nouveau pseudo",
                          errorText: error.isEmpty ? null : error,
                          prefixIcon: const Icon(Icons.alternate_email),
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        AppLocalizations.of(context)?.cancel ?? "Annuler",
                      ),
                    ),
                    ElevatedButton(
                      onPressed:
                          isLoading
                              ? null
                              : () async {
                                final newUsername =
                                    controller.text.trim().toLowerCase();
                                if (newUsername.length < 3) {
                                  setDState(
                                    () =>
                                        error =
                                            AppLocalizations.of(
                                              context,
                                            )?.usernameMinLength ??
                                            "Le pseudo doit contenir au moins 3 caractères.",
                                  );
                                  return;
                                }
                                if (!usernameRegex.hasMatch(newUsername)) {
                                  setDState(
                                    () =>
                                        error =
                                            "Entre 3 et 20 caractères (lettres, chiffres ou _ uniquement).",
                                  );
                                  return;
                                }
                                setDState(() {
                                  isLoading = true;
                                  error = '';
                                });
                                try {
                                  final callable = FirebaseFunctions.instance
                                      .httpsCallable('updateUsername');
                                  await callable.call({
                                    'newUsername': newUsername,
                                  });
                                  if (mounted) {
                                    setState(() => _username = newUsername);
                                  }
                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                  }
                                  if (mounted) {
                                    ScaffoldMessenger.of(this.context)
                                        .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              AppLocalizations.of(
                                                this.context,
                                              )?.usernameUpdatedSuccess ??
                                                  "Nom d'utilisateur mis à jour !",
                                            ),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                  }
                                } catch (e) {
                                  if (ctx.mounted) {
                                    setDState(() {
                                      isLoading = false;
                                      error =
                                          e
                                              .toString()
                                              .replaceAll(RegExp(r'\[.*?\]'), '')
                                              .trim();
                                    });
                                  }
                                }
                              },
                      child:
                          isLoading
                              ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : Text(
                                AppLocalizations.of(context)?.save ??
                                    "Enregistrer",
                              ),
                    ),
                  ],
                ),
          ),
    ).whenComplete(() {
      Future.delayed(const Duration(milliseconds: 300), controller.dispose);
    });
  }

  // --- DIALOGUE MOT DE PASSE ---
  void _showChangePasswordDialog() {
    final controller = TextEditingController();
    bool isLoading = false;
    String error = '';

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (context, setDState) => AlertDialog(
                  title: Text(
                    AppLocalizations.of(context)?.changePassword ??
                        "Changer de mot de passe",
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: controller,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText:
                              AppLocalizations.of(context)?.newPassword ??
                              "Nouveau mot de passe",
                          errorText: error.isEmpty ? null : error,
                          prefixIcon: const Icon(Icons.lock_outline),
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        AppLocalizations.of(context)?.cancel ?? "Annuler",
                      ),
                    ),
                    ElevatedButton(
                      onPressed:
                          isLoading
                              ? null
                              : () async {
                                final newPass = controller.text.trim();
                                if (newPass.length < 6) {
                                  setDState(
                                    () =>
                                        error =
                                            AppLocalizations.of(
                                              context,
                                            )?.passwordMinLength ??
                                            "Au moins 6 caractères requis.",
                                  );
                                  return;
                                }
                                setDState(() {
                                  isLoading = true;
                                  error = '';
                                });
                                try {
                                  final callable = FirebaseFunctions.instance
                                      .httpsCallable('updateUserPassword');
                                  await callable.call({'newPassword': newPass});
                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                  }
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          AppLocalizations.of(
                                                context,
                                              )?.passwordUpdatedSuccess ??
                                              "Mot de passe mis à jour !",
                                        ),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (ctx.mounted) {
                                    setDState(() {
                                      isLoading = false;
                                      error =
                                          e
                                              .toString()
                                              .replaceAll(RegExp(r'\[.*?\]'), '')
                                              .trim();
                                    });
                                  }
                                }
                              },
                      child:
                          isLoading
                              ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : Text(
                                AppLocalizations.of(context)?.save ??
                                    "Enregistrer",
                              ),
                    ),
                  ],
                ),
          ),
    ).whenComplete(() {
      Future.delayed(const Duration(milliseconds: 300), controller.dispose);
    });
  }

  // --- DIALOGUE E-MAIL AVEC OTP ---
  void _showEmailBindingDialog() {
    final emailController = TextEditingController(text: _userEmail);
    final codeController = TextEditingController();
    bool codeSent = false;
    bool isLoading = false;
    String error = '';

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (context, setDState) => AlertDialog(
                  title: Text(
                    AppLocalizations.of(context)?.associatedEmail ??
                        "Adresse e-mail",
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!codeSent) ...[
                        Text(
                          AppLocalizations.of(
                                context,
                              )?.verificationCodeWillBeSent ??
                              "Un code de vérification vous sera envoyé par mail pour valider cette adresse.",
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText:
                                AppLocalizations.of(
                                  context,
                                )?.emailAddressLabel ??
                                "Adresse e-mail",
                            errorText: error.isEmpty ? null : error,
                            prefixIcon: const Icon(Icons.email_outlined),
                          ),
                        ),
                      ] else ...[
                        Text(
                          AppLocalizations.of(
                                context,
                              )?.enter6DigitCodeSentToEmail(
                                emailController.text.trim(),
                              ) ??
                              "Entrez le code à 6 chiffres envoyé à ${emailController.text.trim()}",
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: codeController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            letterSpacing: 6,
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: InputDecoration(
                            labelText:
                                AppLocalizations.of(
                                  context,
                                )?.verificationCodeLabel ??
                                "Code de vérification",
                            errorText: error.isEmpty ? null : error,
                          ),
                        ),
                      ],
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        AppLocalizations.of(context)?.cancel ?? "Annuler",
                      ),
                    ),
                    ElevatedButton(
                      onPressed:
                          isLoading
                              ? null
                              : () async {
                                setDState(() {
                                  isLoading = true;
                                  error = '';
                                });

                                try {
                                  if (!codeSent) {
                                    final email = emailController.text.trim();
                                    final emailRegex = RegExp(
                                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                    );
                                    if (!emailRegex.hasMatch(email)) {
                                      setDState(() {
                                        isLoading = false;
                                        error = 'Adresse e-mail invalide.';
                                      });
                                      return;
                                    }
                                    final callable = FirebaseFunctions.instance
                                        .httpsCallable('sendEmailBindingOtp');
                                    await callable.call({'email': email});
                                    if (ctx.mounted) {
                                      setDState(() {
                                        codeSent = true;
                                        isLoading = false;
                                      });
                                    }
                                  } else {
                                    final code = codeController.text.trim();
                                    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
                                      setDState(() {
                                        isLoading = false;
                                        error =
                                            'Veuillez saisir le code à 6 chiffres.';
                                      });
                                      return;
                                    }
                                    final callable = FirebaseFunctions.instance
                                        .httpsCallable('verifyAndBindEmail');
                                    final res = await callable.call({
                                      'code': code,
                                    });
                                    if (mounted) {
                                      setState(() {
                                        _userEmail = res.data['email'];
                                        _emailVerified = true;
                                      });
                                    }
                                    if (ctx.mounted) {
                                      Navigator.pop(ctx);
                                    }
                                    if (mounted) {
                                      ScaffoldMessenger.of(
                                        this.context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            AppLocalizations.of(
                                                  this.context,
                                                )?.emailVerifiedAndLinked ??
                                                "Adresse e-mail vérifiée et associée !",
                                          ),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    }
                                  }
                                } catch (e) {
                                  if (ctx.mounted) {
                                    setDState(() {
                                      isLoading = false;
                                      error =
                                          e
                                              .toString()
                                              .replaceAll(RegExp(r'\[.*?\]'), '')
                                              .trim();
                                    });
                                  }
                                }
                              },
                      child:
                          isLoading
                              ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : Text(
                                codeSent
                                    ? (AppLocalizations.of(
                                          context,
                                        )?.authVerifyBtn ??
                                        "Vérifier")
                                    : (AppLocalizations.of(context)?.sendCode ??
                                        "Envoyer le code"),
                              ),
                    ),
                    if (codeSent)
                      TextButton(
                        onPressed:
                            isLoading
                                ? null
                                : () {
                                  codeController.clear();
                                  setDState(() {
                                    codeSent = false;
                                    error = '';
                                  });
                                },
                        child: const Text('Modifier l\'e-mail'),
                      ),
                  ],
                ),
          ),
    ).whenComplete(() {
      Future.delayed(const Duration(milliseconds: 300), () {
        emailController.dispose();
        codeController.dispose();
      });
    });
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    String? subtitle,
    VoidCallback? onTap,
    Widget? trailing,
    required bool isDarkMode,
  }) {
    final textColor = isDarkMode ? Colors.white : Colors.black;
    final iconColor = Theme.of(context).colorScheme.primary;

    return ListTile(
      leading: Icon(icon, color: iconColor),
      title: Text(
        title,
        style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
      ),
      subtitle:
          subtitle != null
              ? Text(
                subtitle,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 12,
                ),
              )
              : null,
      trailing:
          trailing ??
          Icon(
            Icons.chevron_right,
            color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade700,
          ),
      onTap: onTap,
    );
  }

  void _showAboutDialog(bool isDarkMode) {
    final l10n = AppLocalizations.of(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: isDarkMode ? Colors.blueGrey.shade900 : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(Icons.auto_stories, color: primaryColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n?.about ?? 'À Propos',
                  style: TextStyle(
                    color: isDarkMode ? Colors.white : Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.aboutContent ??
                      'Daytalia : Votre journal de vie personnel, enrichi par l\'IA.',
                  style: TextStyle(
                    color: isDarkMode ? Colors.white70 : Colors.black87,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l10n?.whatsNewTitle ?? 'Nouveautés',
                  style: TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n?.whatsNewContent ??
                      '• Notation intégrée Google Play et partage simplifié\n• Centre de confidentialité clair et accessible\n• Envoi de retours et suggestions directement dans l\'app\n• Améliorations de performance et de stabilité',
                  style: TextStyle(
                    color: isDarkMode ? Colors.white70 : Colors.black87,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                l10n?.close ?? 'Fermer',
                style: TextStyle(color: primaryColor),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = _appBrightness == Brightness.dark;
    final backgroundColor = isDarkMode ? Colors.black : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        foregroundColor: textColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          _name.isNotEmpty ? _name : 'Profil',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.palette_outlined, size: 22),
            tooltip:
                AppLocalizations.of(context)?.customizeAppearance ??
                "Personnaliser l'apparence",
            onPressed: _showPersonalizationDialog,
          ),
          IconButton(
            icon: Icon(Icons.settings, color: textColor),
            onPressed: _showSettingsBottomSheet,
            tooltip:
                AppLocalizations.of(context)?.settingsTitle ?? 'Paramètres',
          ),
        ],
      ),
      body: FutureBuilder(
        future: _loadDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            print(snapshot.error);
            return Center(
              child: Text(
                "Erreur de chargement des données: ${snapshot.error}",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDarkMode ? Colors.red.shade300 : Colors.red.shade700,
                ),
              ),
            );
          }

          return SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 20),
                _buildProfileHeader(isDarkMode),
                const SizedBox(height: 20),
                _buildBioSection(isDarkMode),
                const SizedBox(height: 20),
                _buildPinnedSection(
                  title:
                      AppLocalizations.of(context)?.pinnedJournees ??
                      'Mes journées épinglées',
                  items: _pinnedJournees,
                  itemType: 'journee',
                  isDarkMode: isDarkMode,
                ),
                _buildPinnedSection(
                  title:
                      AppLocalizations.of(context)?.pinnedSouvenirs ??
                      'Mes souvenirs épinglés',
                  items: _pinnedSouvenirs,
                  itemType: 'souvenir',
                  isDarkMode: isDarkMode,
                ),
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSettingsBottomSheet() {
    final pageContext = context;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      backgroundColor:
          Theme.of(context).brightness == Brightness.dark
              ? Colors.grey[900]
              : Colors.white,
      builder: (context) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        final sheetBackgroundColor =
            isDarkMode ? Colors.grey[900] : Colors.white;
        final textColor = isDarkMode ? Colors.white : Colors.black;

        return DraggableScrollableSheet(
          initialChildSize: 0.9,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (_, controller) {
            final l10n = AppLocalizations.of(context);
            return Container(
              decoration: BoxDecoration(
                color: sheetBackgroundColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
              ),
              child: ListView(
                controller: controller,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      l10n?.settings ?? 'Paramètres',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),

                  _buildSettingTile(
                    icon: Icons.star,
                    title: l10n?.vipTitle ?? 'Abonnement VIP',
                    isDarkMode: isDarkMode,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isVip)
                          Text(
                            l10n?.vipActive ?? 'Actif',
                            style: TextStyle(
                              color: Colors.green.shade400,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right,
                          color:
                              isDarkMode
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade700,
                        ),
                      ],
                    ),
                    onTap: _showVipPopup,
                  ),

                  _buildSettingTile(
                    icon: Icons.language,
                    title: l10n?.language ?? 'Langue',
                    isDarkMode: isDarkMode,
                    trailing: DropdownButton<String>(
                      value:
                          kSupportedLanguages.containsKey(_selectedLanguage)
                              ? _selectedLanguage
                              : 'fr',
                      dropdownColor: sheetBackgroundColor,
                      menuMaxHeight: 350,
                      style: TextStyle(color: textColor),
                      icon: Icon(
                        Icons.arrow_drop_down,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      items:
                          kSupportedLanguages.entries
                              .map(
                                (entry) => DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(
                                    entry.value,
                                    style: TextStyle(color: textColor),
                                  ),
                                ),
                              )
                              .toList(),
                      onChanged: (String? langCode) async {
                        if (langCode != null) {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setString('selectedLanguage', langCode);

                          // Change la langue dans toute l'app instantanément sans redémarrer
                          appLocaleNotifier.value = Locale(langCode);

                          if (mounted) {
                            setState(() {
                              _selectedLanguage = langCode;
                            });
                          }
                          if (context.mounted) {
                            Navigator.pop(context);
                          }
                        } else {
                          if (context.mounted) Navigator.pop(context);
                        }
                      },
                    ),
                  ),

                  // Changer de nom d'utilisateur (1 mois)
                  _buildSettingTile(
                    icon: Icons.person_outline,
                    title:
                        AppLocalizations.of(context)?.changeUsername ??
                        "Nom d'utilisateur",
                    subtitle: '@$_username',
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      _showChangeUsernameDialog();
                    },
                  ),

                  // Adresse e-mail associée
                  _buildSettingTile(
                    icon: Icons.alternate_email,
                    title:
                        AppLocalizations.of(context)?.associatedEmail ??
                        "Adresse e-mail",
                    subtitle:
                        _userEmail != null && _userEmail!.isNotEmpty
                            ? '$_userEmail (${_emailVerified ? (AppLocalizations.of(context)?.emailVerified ?? "Vérifiée") : (AppLocalizations.of(context)?.emailNotVerified ?? "Non vérifiée")})'
                            : (AppLocalizations.of(
                                  context,
                                )?.noAssociatedEmail ??
                                "Aucune adresse associée"),
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      _showEmailBindingDialog();
                    },
                  ),

                  // Mot de passe
                  _buildSettingTile(
                    icon: Icons.lock_outline,
                    title:
                        AppLocalizations.of(context)?.changePassword ??
                        "Mot de passe",
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      _showChangePasswordDialog();
                    },
                  ),

                  _buildSettingTile(
                    icon: Icons.notifications,
                    title:
                        l10n?.manageNotifications ?? 'Gérer les notifications',
                    isDarkMode: isDarkMode,
                    trailing: Icon(
                      Icons.chevron_right,
                      color:
                          isDarkMode
                              ? Colors.grey.shade400
                              : Colors.grey.shade700,
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _showNotificationSettingsDialog();
                    },
                  ),
                  _buildSettingTile(
                    icon: Icons.palette,
                    title:
                        l10n?.customizationThemeCards ??
                        'Personnalisation des thèmes et cartes',
                    subtitle:
                        l10n?.relookAppHere ?? 'Relookez votre application ici',
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      _showPersonalizationDialog();
                    },
                  ),
                  _buildSettingTile(
                    icon: Icons.school_outlined,
                    title:
                        l10n?.onboardingTutorialMenu ??
                        'Tutoriel d\'intégration',
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      _launchOnboardingTutorial();
                    },
                  ),
                  _buildSettingTile(
                    icon: Icons.smart_toy,
                    title: l10n?.customizationAI ?? 'Personnalisation de l\'IA',
                    isDarkMode: isDarkMode,
                    trailing: Text(
                      _iaPreference == 'ressenti'
                          ? (l10n?.feelingFilter ?? 'Ressenti')
                          : (l10n?.dayQualityFilter ?? 'Qualité de journée'),
                      style: TextStyle(
                        color:
                            isDarkMode
                                ? Colors.grey.shade400
                                : Colors.grey.shade700,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _showIAPersonalizationDialog();
                    },
                  ),

                  _buildSettingTile(
                    icon: Icons.star_rate_rounded,
                    title: l10n?.rateAppSettingsTitle ?? 'Noter Daytalia',
                    subtitle:
                        l10n?.rateAppSettingsSubtitle ??
                        'Soutenez-nous sur Google Play',
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      RateAppService.rateFromSettings();
                    },
                  ),
                  _buildSettingTile(
                    icon: Icons.share_rounded,
                    title: l10n?.shareAppSettingsTitle ?? 'Partager Daytalia',
                    subtitle:
                        l10n?.shareAppSettingsSubtitle ??
                        'Invitez vos proches à découvrir l\'application',
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      if (mounted) ShareAppService.showShareAppSheet(pageContext);
                    },
                  ),
                  _buildSettingTile(
                    icon: Icons.feedback_outlined,
                    title:
                        l10n?.feedbackSettingsTitle ??
                        'Envoyer un retour / Support',
                    subtitle:
                        l10n?.feedbackSettingsSubtitle ??
                        'Signaler un bug ou proposer une idée',
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      if (mounted) FeedbackService.showFeedbackSheet(pageContext);
                    },
                  ),
                  _buildSettingTile(
                    icon: Icons.block_outlined,
                    title: 'Utilisateurs bloqués',
                    subtitle: 'Consulter et débloquer des comptes',
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      if (mounted) _showBlockedUsersDialog();
                    },
                  ),
                  _buildSettingTile(
                    icon: Icons.privacy_tip,
                    title:
                        l10n?.privacyPolicy ?? 'Vie Privée & Confidentialité',
                    subtitle:
                        l10n?.privacyCenterSubtitle ??
                        'Vos souvenirs vous appartiennent',
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      if (mounted) LegalService.showPrivacyCenter(pageContext);
                    },
                  ),
                  _buildSettingTile(
                    icon: Icons.help,
                    title:
                        l10n?.termsOfService ??
                        "Conditions d'utilisation (EULA) & Aide",
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      if (mounted) LegalService.openTerms(pageContext);
                    },
                  ),
                  _buildSettingTile(
                    icon: Icons.info,
                    title: l10n?.about ?? 'À Propos',
                    isDarkMode: isDarkMode,
                    onTap: () {
                      Navigator.pop(context);
                      _showAboutDialog(isDarkMode);
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.exit_to_app,
                      color: Colors.orange,
                    ),
                    title: Text(
                      AppLocalizations.of(context)?.logout ?? 'Déconnexion',
                      style: const TextStyle(color: Colors.orange),
                    ),
                    onTap: _logout,
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.delete_forever,
                      color: Colors.red,
                    ),
                    title: Text(
                      l10n?.deleteAccount ?? 'Supprimer mon compte',
                      style: const TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _deleteAccount();
                    },
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _VipSubscriptionDialog extends StatefulWidget {
  final bool isVip;
  final Future<void> Function([Package? package, String preferredPlan])
  onBuySubscription;
  final Future<void> Function() onRestorePurchases;
  final Future<void> Function() onManageSubscription;

  const _VipSubscriptionDialog({
    required this.isVip,
    required this.onBuySubscription,
    required this.onRestorePurchases,
    required this.onManageSubscription,
  });

  @override
  State<_VipSubscriptionDialog> createState() => _VipSubscriptionDialogState();
}

class _VipSubscriptionDialogState extends State<_VipSubscriptionDialog> {
  bool _isLoading = true;
  Offerings? _offerings;
  Package? _monthlyPackage;
  Package? _annualPackage;
  String _selectedPlan = 'annual'; // Annuel sélectionné par défaut

  @override
  void initState() {
    super.initState();
    _fetchOfferings();
  }

  Future<void> _fetchOfferings() async {
    try {
      final offerings = await Purchases.getOfferings();
      if (!mounted) return;

      Package? monthly;
      Package? annual;

      if (offerings.current != null) {
        monthly = offerings.current!.monthly;
        annual = offerings.current!.annual;

        for (final pkg in offerings.current!.availablePackages) {
          final id = pkg.identifier.toLowerCase();
          final prodId = pkg.storeProduct.identifier.toLowerCase();
          final type = pkg.packageType;

          if (monthly == null &&
              (type == PackageType.monthly ||
                  id.contains('month') ||
                  prodId.contains('mensuel'))) {
            monthly = pkg;
          }

          if (annual == null &&
              (type == PackageType.annual ||
                  id.contains('ann') ||
                  id.contains('year') ||
                  prodId.contains('annuel'))) {
            annual = pkg;
          }
        }
      }

      setState(() {
        _offerings = offerings;
        _monthlyPackage = monthly;
        _annualPackage = annual;
        if (annual != null) {
          _selectedPlan = 'annual';
        } else if (monthly != null) {
          _selectedPlan = 'monthly';
        }
        _isLoading = false;
      });
    } catch (e) {
      debugPrint("Erreur lors de la récupération des offres RevenueCat: $e");
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildAdvantage(IconData icon, String text, bool isDarkMode) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.amber.shade700, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: isDarkMode ? Colors.white70 : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanOption({
    required String planKey,
    required String title,
    required String priceText,
    required String subtitle,
    required bool isDarkMode,
    String? badgeText,
  }) {
    final isSelected = _selectedPlan == planKey;
    final primaryColor = Colors.amber.shade700;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPlan = planKey;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color:
              isSelected
                  ? (isDarkMode
                      ? Colors.amber.shade900.withOpacity(0.25)
                      : Colors.amber.shade50)
                  : (isDarkMode
                      ? const Color(0xFF2C2C2C)
                      : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                isSelected
                    ? primaryColor
                    : (isDarkMode
                        ? Colors.grey.shade800
                        : Colors.grey.shade300),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              isSelected ? Icons.check_circle_rounded : Icons.radio_button_off,
              color:
                  isSelected
                      ? primaryColor
                      : (isDarkMode
                          ? Colors.grey.shade500
                          : Colors.grey.shade400),
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isDarkMode ? Colors.white : Colors.black87,
                        ),
                      ),
                      if (badgeText != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade700,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badgeText,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color:
                          isDarkMode
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              priceText,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color:
                    isSelected
                        ? primaryColor
                        : (isDarkMode ? Colors.white : Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final dialogBg = isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;

    final l10n = AppLocalizations.of(context);
    final monthSuffix = l10n?.perMonthSuffix ?? '/ mois';
    final yearSuffix = l10n?.perYearSuffix ?? '/ an';

    // Prix dynamiques provenant du Play Store via RevenueCat, ou prix de repli mis à jour
    final String monthlyPriceStr =
        _monthlyPackage?.storeProduct.priceString != null
            ? '${_monthlyPackage!.storeProduct.priceString} $monthSuffix'
            : '4,99 € $monthSuffix';

    final String annualPriceStr =
        _annualPackage?.storeProduct.priceString != null
            ? '${_annualPackage!.storeProduct.priceString} $yearSuffix'
            : '47,99 € $yearSuffix';

    return AlertDialog(
      backgroundColor: dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.amber.shade100,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.star_rounded,
              color: Colors.amber.shade800,
              size: 26,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.isVip
                  ? "Daytalia VIP"
                  : (AppLocalizations.of(context)?.upgradeToVip ??
                      "Passer à Daytalia VIP"),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDarkMode ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (widget.isVip) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green.shade400),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified, color: Colors.green, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n?.vipSubscriptionActiveTitle ??
                                  "Abonnement VIP actif ✨",
                              style: const TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n?.vipSubscriptionActiveDesc ??
                                  "Vous profitez de l'ensemble des avantages Daytalia VIP.",
                              style: TextStyle(
                                fontSize: 12,
                                color:
                                    isDarkMode
                                        ? Colors.grey.shade300
                                        : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ] else ...[
                Row(
                  children: [
                    Text(
                      l10n?.chooseYourPlan ?? "Choisissez votre formule :",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color:
                            isDarkMode ? Colors.grey.shade300 : Colors.black87,
                      ),
                    ),
                    if (_isLoading) ...[
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),

                // OPTION ANNUELLE (-20%)
                _buildPlanOption(
                  planKey: 'annual',
                  title:
                      AppLocalizations.of(context)?.annualSubscription ??
                      "Abonnement Annuel",
                  priceText: annualPriceStr,
                  subtitle:
                      AppLocalizations.of(
                        context,
                      )?.annualBillingCancelAnytime ??
                      "Facturation annuelle, résiliable à tout moment",
                  isDarkMode: isDarkMode,
                  badgeText: "-20%",
                ),

                // OPTION MENSUELLE
                _buildPlanOption(
                  planKey: 'monthly',
                  title:
                      AppLocalizations.of(context)?.monthlySubscription ??
                      "Abonnement Mensuel",
                  priceText: monthlyPriceStr,
                  subtitle:
                      AppLocalizations.of(context)?.noCommitmentCancelAnytime ??
                      "Sans engagement, résiliable à tout moment",
                  isDarkMode: isDarkMode,
                ),

                const SizedBox(height: 8),
              ],

              Text(
                AppLocalizations.of(context)?.vipBenefitsIncluded ??
                    "Avantages inclus :",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: isDarkMode ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              _buildAdvantage(
                Icons.auto_stories,
                AppLocalizations.of(context)?.vipBenefitBestAi ??
                    "Accès au meilleur modèle IA pour votre autobiographie.",
                isDarkMode,
              ),
              _buildAdvantage(
                Icons.auto_awesome,
                AppLocalizations.of(context)?.vipBenefitUnlimitedQol ??
                    "Analyse IA illimitée de votre niveau de vie.",
                isDarkMode,
              ),
              _buildAdvantage(
                Icons.history_edu,
                AppLocalizations.of(context)?.vipBenefitInstantAutobio ??
                    "Génération d'autobiographie sans délai d'attente.",
                isDarkMode,
              ),
              _buildAdvantage(
                Icons.psychology,
                AppLocalizations.of(context)?.vipBenefitCustomAdvice ??
                    "Conseils personnalisés de l'IA sur chaque journée.",
                isDarkMode,
              ),
              _buildAdvantage(
                Icons.mic,
                AppLocalizations.of(context)?.vipBenefitVoiceStructuring ??
                    "Dictée vocale intelligente avec structuration IA.",
                isDarkMode,
              ),
              _buildAdvantage(
                Icons.autorenew,
                AppLocalizations.of(context)?.vipBenefitAutoSouvenir ??
                    "Sauvegarde automatique de vos journées en souvenirs.",
                isDarkMode,
              ),
              _buildAdvantage(
                Icons.memory,
                AppLocalizations.of(
                      context,
                    )?.vipBenefitUnlimitedSouvenirAnalysis ??
                    "Extraction et analyse illimitée de vos souvenirs.",
                isDarkMode,
              ),
              _buildAdvantage(
                Icons.compare_arrows,
                AppLocalizations.of(context)?.vipBenefitSimilarDays ??
                    "Recherche de journées similaires.",
                isDarkMode,
              ),
              _buildAdvantage(
                Icons.palette,
                AppLocalizations.of(context)?.vipBenefitExclusiveThemes ??
                    "Thèmes, couleurs, cartes et émojis exclusifs.",
                isDarkMode,
              ),

              const SizedBox(height: 12),
              const Divider(),
              Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.restore, size: 16),
                  label: Text(
                    AppLocalizations.of(context)?.restorePurchases ??
                        "Restaurer les achats",
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onRestorePurchases();
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () => LegalService.openTerms(context),
                    child: Text(
                      l10n?.termsCguEulaLabel ?? "Conditions (CGU/EULA)",
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  const Text(
                    " • ",
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  GestureDetector(
                    onTap: () => LegalService.openPrivacy(context),
                    child: Text(
                      AppLocalizations.of(context)?.privacyLabel ??
                          "Confidentialité",
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                AppLocalizations.of(context)?.subscriptionAutoRenewNote ??
                    "Abonnement renouvelé automatiquement sauf résiliation au moins 24 h avant la fin de la période en cours via les paramètres de votre compte App Store / Google Play.",
                style: TextStyle(
                  fontSize: 10,
                  color:
                      isDarkMode ? Colors.grey.shade500 : Colors.grey.shade600,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          child: Text(AppLocalizations.of(context)?.closeBtn ?? 'Fermer'),
          onPressed: () => Navigator.of(context).pop(),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.amber.shade700,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child:
              widget.isVip
                  ? Text(
                    AppLocalizations.of(context)?.manageSubscription ??
                        'Gérer mon abonnement',
                  )
                  : Text(
                    _selectedPlan == 'annual'
                        ? (l10n?.continueWithPrice(annualPriceStr) ??
                            'Continuer ($annualPriceStr)')
                        : (l10n?.continueWithPrice(monthlyPriceStr) ??
                            'Continuer ($monthlyPriceStr)'),
                  ),
          onPressed:
              (!widget.isVip && _isLoading)
                  ? null
                  : () {
                    Navigator.of(context).pop();
                    if (widget.isVip) {
                      widget.onManageSubscription();
                    } else {
                      final packageToBuy =
                          _selectedPlan == 'annual'
                              ? (_annualPackage ?? _offerings?.current?.annual)
                              : (_monthlyPackage ??
                                  _offerings?.current?.monthly);
                      widget.onBuySubscription(packageToBuy, _selectedPlan);
                    }
                  },
        ),
      ],
    );
  }
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return this;
    return "${this[0].toUpperCase()}${substring(1).toLowerCase()}";
  }
}

Future<void> showGlobalVipSubscriptionDialog(BuildContext context) async {
  bool isVip = false;
  final user = FirebaseAuth.instance.currentUser;
  if (user != null) {
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
      isVip = doc.data()?['isVip'] == true;
    } catch (_) {}
  }

  if (!context.mounted) return;

  await showDialog(
    context: context,
    builder: (dialogCtx) {
      return _VipSubscriptionDialog(
        isVip: isVip,
        onBuySubscription: ([
          Package? packageToBuy,
          String preferredPlan = 'annual',
        ]) async {
          try {
            Package? package = packageToBuy;
            if (package == null) {
              final offerings = await Purchases.getOfferings();
              if (offerings.current != null &&
                  offerings.current!.availablePackages.isNotEmpty) {
                package =
                    preferredPlan == 'monthly'
                        ? (offerings.current!.monthly ??
                            offerings.current!.availablePackages.first)
                        : (offerings.current!.annual ??
                            offerings.current!.availablePackages.first);
              }
            }
            if (package != null) {
              final purchaseResult = await Purchases.purchasePackage(package);
              final customerInfo = purchaseResult.customerInfo;
              final active =
                  customerInfo.entitlements.all["daytalia_vip"]?.isActive ==
                      true ||
                  customerInfo.entitlements.all["vip"]?.isActive == true ||
                  customerInfo.activeSubscriptions.isNotEmpty;
              if (active && user != null) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppLocalizations.of(context)?.welcomeVipMember ??
                            "Félicitations ! Vous êtes maintenant membre VIP ✨",
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              }
            } else if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    "Offre en cours de synchronisation avec le store...",
                  ),
                ),
              );
            }
          } catch (e) {
            if (e is PlatformException &&
                PurchasesErrorHelper.getErrorCode(e) ==
                    PurchasesErrorCode.purchaseCancelledError) {
              return;
            }
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(
                          context,
                        )?.purchaseCancelledOrError(e.toString()) ??
                        "Achat annulé ou erreur : $e",
                  ),
                ),
              );
            }
          }
        },
        onRestorePurchases: () async {
          try {
            final customerInfo = await Purchases.restorePurchases();
            final active =
                customerInfo.entitlements.all["daytalia_vip"]?.isActive ==
                    true ||
                customerInfo.entitlements.all["vip"]?.isActive == true ||
                customerInfo.activeSubscriptions.isNotEmpty;
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    active
                        ? (AppLocalizations.of(
                              context,
                            )?.purchasesRestoredSuccess ??
                            'Achats restaurés avec succès ! ✨')
                        : (AppLocalizations.of(
                              context,
                            )?.noActiveSubscriptionToRestore ??
                            'Aucun abonnement actif trouvé à restaurer.'),
                  ),
                  backgroundColor: active ? Colors.green : null,
                ),
              );
            }
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Erreur lors de la restauration : $e'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        },
        onManageSubscription: () async {
          if (Platform.isIOS) {
            await launchUrl(
              Uri.parse('https://apps.apple.com/account/subscriptions'),
              mode: LaunchMode.externalApplication,
            );
          } else {
            final uri = Uri.parse(
              'https://play.google.com/store/account/subscriptions?package=com.parrel.daytalia',
            );
            if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
              await launchUrl(
                Uri.parse(
                  'https://play.google.com/store/account/subscriptions',
                ),
                mode: LaunchMode.externalApplication,
              );
            }
          }
        },
      );
    },
  );
}
