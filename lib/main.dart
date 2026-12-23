// lib/main.dart

import 'dart:async';
import 'dart:io';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';
import 'home_page.dart';
import 'memories_page.dart';
import 'journee_page.dart';
import 'souvenir_page.dart';
import 'JourneeEnDirectPage_page.dart';
import 'journee_model.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'inscription_page.dart';
import 'onboarding_tutorial_page.dart';
import 'theme_manager.dart';
import 'time_capsule_page.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';
import 'services/rate_app_service.dart';

class RestartWidget extends StatefulWidget {
  final Widget child;

  const RestartWidget({super.key, required this.child});

  static Future<void> restartApp(BuildContext context) async {
    final state = context.findAncestorStateOfType<_RestartWidgetState>();
    await state?._restartApp();
  }

  @override
  State<RestartWidget> createState() => _RestartWidgetState();
}

class _RestartWidgetState extends State<RestartWidget> {
  Key _childKey = UniqueKey();
  static const MethodChannel _restartChannel = MethodChannel(
    'daytalia/app_restart',
  );

  Future<void> _restartApp() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _restartChannel.invokeMethod<void>('restartApp');
        return;
      } catch (e) {
        debugPrint('Impossible de relancer l’application via Android: $e');
      }
    }

    setState(() {
      _childKey = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(key: _childKey, child: widget.child);
  }
}

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

Future<void> initializeRevenueCat() async {
  if (kIsWeb) return;
  String apiKey;
  if (Platform.isIOS) {
    // TODO: Fournir la clé publique Apple RevenueCat (appl_...) via --dart-define=REVENUECAT_APPLE_API_KEY=appl_... en production
    apiKey = const String.fromEnvironment(
      'REVENUECAT_APPLE_API_KEY',
      defaultValue: 'test_WEeylCgExhgCmPGXCJGVgTMkFko',
    );
    if (kReleaseMode && apiKey.startsWith('test_')) {
      debugPrint(
        '[RevenueCat] ATTENTION: Clé de test utilisée en release iOS !',
      );
    }
  } else if (Platform.isAndroid) {
    apiKey = 'goog_nvhIxgVLbFDJTOhNYhcogODWmzv';
  } else {
    return;
  }

  await Purchases.configure(PurchasesConfiguration(apiKey));
}

Future<void> main() async {
  // 1. Initialiser le binding avant toute opération asynchrone liée à Flutter
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('[BOOT] WidgetsFlutterBinding initialized');

  // Initialisation de RevenueCat (non-bloquant si erreur réseau/plateforme)
  try {
    await initializeRevenueCat();
  } catch (e) {
    debugPrint('[BOOT] RevenueCat init error (non-fatal): $e');
  }

  // 2. Charger les préférences de thème, couleur et langue IMMÉDIATEMENT
  await _loadInitialAppBrightness();
  await _loadInitialAppColor();
  await _loadInitialAppLocale();
  debugPrint('[BOOT] Initial brightness, color and locale loaded');

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('Flutter error at startup: ${details.exceptionAsString()}');
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Unhandled error at startup: $error');
    debugPrintStack(stackTrace: stack);
    return true;
  };

  try {
    debugPrint('[BOOT] Initializing locale data fr_FR');
    await initializeDateFormatting('fr_FR', null);

    debugPrint('[BOOT] Initializing Firebase app');
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Initialisation du service OneSignal et demande de permission
    debugPrint('[BOOT] Initializing OneSignal Push Services');
    await initializePushServices();

    // --- ACTIVATION FIREBASE APP CHECK ---
    await FirebaseAppCheck.instance.activate(
      androidProvider:
          kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug,
      appleProvider:
          kReleaseMode ? AppleProvider.deviceCheck : AppleProvider.debug,
    );
    debugPrint('[BOOT] Firebase App Check activé');

    // Lier automatiquement tout utilisateur Firebase (connexion/déconnexion) à RevenueCat
    FirebaseAuth.instance.authStateChanges().listen((User? user) async {
      try {
        if (user != null) {
          await Purchases.logIn(user.uid);
          await Purchases.getCustomerInfo();
        } else {
          if (!await Purchases.isAnonymous) {
            await Purchases.logOut();
          }
        }
      } catch (e) {
        debugPrint('RevenueCat user sync error: $e');
      }
    });

    // Activation du cache hors-ligne natif avec taille illimitée
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );

    if (kDebugMode) {
      // Optionnel : ne pas forcer en release pour permettre la vérification SMS réelle
    }

    debugPrint('[BOOT] Registering Firebase Messaging background handler');
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    debugPrint('[BOOT] Running app');
    runApp(const RestartWidget(child: MyApp()));
  } catch (e, stack) {
    debugPrint('Fatal startup error: $e');
    debugPrintStack(stackTrace: stack);
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: _StartupErrorPage(error: e.toString()),
      ),
    );
  }
}

Future<void> _loadInitialAppBrightness() async {
  try {
    debugPrint('[THEME] Loading theme preference from SharedPreferences');
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? themeMode = prefs.getString('themeMode');

    Brightness resolvedBrightness;
    if (themeMode == 'dark') {
      resolvedBrightness = Brightness.dark;
    } else if (themeMode == 'light') {
      resolvedBrightness = Brightness.light;
    } else {
      // Récupération de la luminosité système actuelle
      resolvedBrightness =
          WidgetsBinding.instance.platformDispatcher.platformBrightness;
    }

    appBrightnessNotifier.value = resolvedBrightness;
    debugPrint('[THEME] Applied brightness: ${resolvedBrightness.name}');
  } catch (e) {
    debugPrint('[THEME] Erreur de chargement du thème initial: $e');
    // Fallback sécurisé
    appBrightnessNotifier.value =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
  }
}

Future<void> _loadInitialAppColor() async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String savedColor = prefs.getString('appColor') ?? 'bleu';
    appColorNotifier.value = savedColor;
    debugPrint('[THEME] Applied app color: $savedColor');
  } catch (e) {
    debugPrint('[THEME] Erreur de chargement de la couleur initiale: $e');
    appColorNotifier.value = 'bleu';
  }
}

String _resolveLanguageCode(String lang) {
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
      return l;
  }
}

Future<void> _loadInitialAppLocale() async {
  try {
    debugPrint('[LOCALE] Loading locale preference from SharedPreferences');
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? savedLang = prefs.getString('selectedLanguage');
    if (savedLang != null && savedLang.isNotEmpty) {
      final code = _resolveLanguageCode(savedLang);
      appLocaleNotifier.value = Locale(code);
    } else {
      final systemLocale =
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      final supportedCodes =
          AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet();
      if (supportedCodes.contains(systemLocale)) {
        appLocaleNotifier.value = Locale(systemLocale);
      } else {
        appLocaleNotifier.value = const Locale('fr');
      }
    }
    debugPrint(
      '[LOCALE] Applied locale: ${appLocaleNotifier.value.languageCode}',
    );
  } catch (e) {
    debugPrint('[LOCALE] Erreur de chargement de la langue initiale: $e');
    appLocaleNotifier.value = const Locale('fr');
  }
}

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint(
    '[FCM][BG] Message recu: id=${message.messageId}, title=${message.notification?.title}',
  );
}

// --- CONFIGURATION DE LA VERSION ACTUELLE (DAYTALIA) ---
const int CURRENT_APP_BUILD_NUMBER = 14;
const String CURRENT_APP_VERSION_NAME = "1.0.1";

// URL du Play Store et de l'App Store par défaut
const String ANDROID_STORE_URL =
    "https://play.google.com/store/apps/details?id=com.parrel.daytalia";
const String IOS_STORE_URL =
    "https://apps.apple.com/app/idXXXXXXXXX"; // À remplacer par l'ID réel dès attribution

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: appLocaleNotifier,
      builder: (context, currentLocale, _) {
        return ValueListenableBuilder<Brightness>(
          valueListenable: appBrightnessNotifier,
          builder: (context, brightness, child) {
            return ValueListenableBuilder<String>(
              valueListenable: appColorNotifier,
              builder: (context, appColor, _) {
                final isDarkMode = brightness == Brightness.dark;
                return MaterialApp(
                  navigatorKey: rootNavigatorKey,
                  title: 'Daytalia',
                  locale: currentLocale,
                  localizationsDelegates: AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
                  theme: AppTheme.buildLightTheme(appColor),
                  darkTheme: AppTheme.buildDarkTheme(appColor),
                  home: const AuthWrapper(),
                  debugShowCheckedModeBanner: false,
                  builder: (context, appChild) {
                    return ForceUpdateGate(
                      child: appChild ?? const SizedBox.shrink(),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

// --- WIDGET ENVELOPPE DE SÉCURITÉ GLOBALE (FORCE & SOFT UPDATE) ---
class ForceUpdateGate extends StatefulWidget {
  final Widget child;
  const ForceUpdateGate({super.key, required this.child});

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate> {
  bool _hasShownSoftDialog = false;
  late final Stream<DocumentSnapshot> _appVersionStream;

  @override
  void initState() {
    super.initState();
    _appVersionStream = FirebaseFirestore.instance
        .collection('config')
        .doc('app_version')
        .snapshots();
  }

  void _showSoftUpdateDialog(
    BuildContext context,
    String message,
    String storeUrl,
    String newVersion,
  ) {
    if (_hasShownSoftDialog) return;
    _hasShownSoftDialog = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navContext = rootNavigatorKey.currentContext;
      if (navContext == null) {
        _hasShownSoftDialog = false;
        return;
      }
      showDialog(
        context: navContext,
        barrierDismissible: true,
        builder: (ctx) {
          final l10n = AppLocalizations.of(ctx);
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.system_update_rounded,
                  color: Theme.of(navContext).colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(l10n?.updateAvailableTitle ?? "Mise à jour disponible"),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message.isNotEmpty
                      ? message
                      : (l10n?.updateAvailableMessage(newVersion) ??
                          "Une nouvelle version ($newVersion) de Daytalia est disponible avec des nouveautés et corrections !"),
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n?.laterBtn ?? "Plus tard"),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  final uri = Uri.parse(storeUrl);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                    );
                  }
                },
                child: Text(l10n?.updateBtn ?? "Mettre à jour"),
              ),
            ],
          );
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _appVersionStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return widget.child;
        }

        final data = snapshot.data!.data() as Map<String, dynamic>? ?? {};
        final int minRequiredBuildNumber =
            (data['minRequiredBuildNumber'] as num?)?.toInt() ?? 1;
        final int latestBuildNumber =
            (data['latestBuildNumber'] as num?)?.toInt() ??
            minRequiredBuildNumber;
        final bool isMaintenance = data['isMaintenance'] == true;
        final l10n = AppLocalizations.of(context);
        final String updateMessage =
            data['updateMessage'] ??
            (isMaintenance
                ? (l10n?.maintenanceDefaultMessage ??
                    "Daytalia est actuellement en maintenance pour améliorer votre expérience. Merci de patienter.")
                : (l10n?.forceUpdateDefaultMessage ??
                    "Une nouvelle version de Daytalia est disponible ! Vous devez mettre à jour l'application pour continuer."));

        // Détection automatique du bon Store (iOS vs Android)
        final bool isIos = !kIsWeb && Platform.isIOS;
        final String defaultStoreUrl =
            isIos ? IOS_STORE_URL : ANDROID_STORE_URL;
        final String storeUrl =
            (isIos ? data['storeUrlIos'] : data['storeUrlAndroid']) ??
            data['storeUrl'] ??
            defaultStoreUrl;
        final String minVersionName =
            data['minRequiredVersionName'] ??
            (l10n?.latestVersionLabel ?? "Dernière version");
        final String latestVersionName =
            data['latestVersionName'] ?? minVersionName;

        // 1. CAS BLOQUANT : Version obsolète ou maintenance activée (Écran complet infranchissable)
        if (CURRENT_APP_BUILD_NUMBER < minRequiredBuildNumber ||
            isMaintenance) {
          return ForceUpdateScreen(
            message: updateMessage,
            storeUrl: storeUrl,
            isMaintenance: isMaintenance,
            minVersion: minVersionName,
          );
        }

        // 2. CAS RECOMMANDÉ : Mise à jour disponible mais non obligatoire (Popup alert)
        if (CURRENT_APP_BUILD_NUMBER < latestBuildNumber) {
          _showSoftUpdateDialog(
            context,
            updateMessage,
            storeUrl,
            latestVersionName,
          );
        }

        return widget.child;
      },
    );
  }
}

// --- ÉCRAN DE BLOCAGE TOTAL (HARD UPDATE) ---
class ForceUpdateScreen extends StatelessWidget {
  final String message;
  final String storeUrl;
  final bool isMaintenance;
  final String minVersion;

  const ForceUpdateScreen({
    super.key,
    required this.message,
    required this.storeUrl,
    required this.isMaintenance,
    required this.minVersion,
  });

  Future<void> _openStore() async {
    final uri = Uri.parse(storeUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final backgroundColor =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    return PopScope(
      canPop: false, // Empêche le bouton retour physique ou gestuel
      child: Scaffold(
        backgroundColor: backgroundColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: (isMaintenance ? Colors.orange : primaryColor)
                        .withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isMaintenance
                        ? Icons.construction_rounded
                        : Icons.system_update_rounded,
                    size: 72,
                    color: isMaintenance ? Colors.orange : primaryColor,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  isMaintenance
                      ? (AppLocalizations.of(context)?.maintenanceInProgressTitle ?? "Maintenance en cours")
                      : (AppLocalizations.of(context)?.updateRequiredTitle ?? "Mise à jour requise"),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.4,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 10),
                if (!isMaintenance)
                  Chip(
                    label: Text(
                      AppLocalizations.of(context)?.minVersionRequired(minVersion) ??
                          "Version minimale requise : $minVersion",
                    ),
                    backgroundColor: primaryColor.withValues(alpha: 0.1),
                  ),
                const SizedBox(height: 36),
                if (!isMaintenance)
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _openStore,
                      icon: const Icon(
                        Icons.download_rounded,
                        color: Colors.white,
                      ),
                      label: Text(
                        AppLocalizations.of(context)?.updateNowBtn ?? "Mettre à jour maintenant",
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> initializePushServices() async {
  try {
    OneSignal.initialize('83c44506-2022-4432-a8fe-004e4406416e');
    OneSignal.Notifications.requestPermission(true);
  } catch (e, stack) {
    debugPrint('Erreur OneSignal au démarrage: $e');
    debugPrintStack(stackTrace: stack);
  }
}

class _StartupErrorPage extends StatelessWidget {
  final String error;

  const _StartupErrorPage({required this.error});

  @override
  Widget build(BuildContext context) {
    final isDark = MediaQuery.of(context).platformBrightness == Brightness.dark;
    final background =
        isDark ? const Color(0xFF0F1116) : const Color(0xFFF6F9FF);
    final cardBackground = isDark ? const Color(0xFF1A2030) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: cardBackground,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: Colors.red.shade400,
                      size: 52,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppLocalizations.of(context)?.startupErrorTitle ?? 'Daytalia n’a pas pu démarrer',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppLocalizations.of(context)?.startupErrorMessage ??
                          'Une erreur est survenue pendant l’initialisation. Vérifie la configuration Firebase iOS et les permissions du projet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black54,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SelectableText(
                      error,
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white60 : Colors.black45,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    // Utiliser le thème déjà chargé pour l'écran de chargement
    final isDark = appBrightnessNotifier.value == Brightness.dark;
    final bgColor = isDark ? Colors.black : Colors.white;
    final spinnerColor = isDark ? Colors.white : Theme.of(context).colorScheme.primary;

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        // Écran de chargement stylisé (pendant vérification auth)
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            backgroundColor: bgColor,
            body: Center(child: CircularProgressIndicator(color: spinnerColor)),
          );
        }

        if (authSnapshot.hasData) {
          return _AuthenticatedUserGate(
            uid: authSnapshot.data!.uid,
            bgColor: bgColor,
            spinnerColor: spinnerColor,
          );
        }

        return FutureBuilder<SharedPreferences>(
          future: SharedPreferences.getInstance(),
          builder: (context, prefsSnapshot) {
            if (prefsSnapshot.connectionState == ConnectionState.waiting) {
              return Scaffold(
                backgroundColor: bgColor,
                body: Center(
                  child: CircularProgressIndicator(color: spinnerColor),
                ),
              );
            }

            final prefs = prefsSnapshot.data;
            final hasCompletedTutorial =
                prefs?.getBool('introTutorialCompleted') ?? false;

            if (!hasCompletedTutorial) {
              return const OnboardingTutorialPage(showAuthActions: true);
            }

            return const InscriptionPage();
          },
        );
      },
    );
  }
}

class _AuthenticatedUserGate extends StatefulWidget {
  final String uid;
  final Color bgColor;
  final Color spinnerColor;

  const _AuthenticatedUserGate({
    required this.uid,
    required this.bgColor,
    required this.spinnerColor,
  });

  @override
  State<_AuthenticatedUserGate> createState() => _AuthenticatedUserGateState();
}

class _AuthenticatedUserGateState extends State<_AuthenticatedUserGate> {
  late Future<DocumentSnapshot> _userDocFuture;

  @override
  void initState() {
    super.initState();
    _userDocFuture = _loadUserDoc();
  }

  @override
  void didUpdateWidget(covariant _AuthenticatedUserGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _userDocFuture = _loadUserDoc();
    }
  }

  Future<DocumentSnapshot> _loadUserDoc() {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(widget.uid)
        .get();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot>(
      future: _userDocFuture,
      builder: (context, userDocSnapshot) {
        if (userDocSnapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            backgroundColor: widget.bgColor,
            body: Center(
              child: CircularProgressIndicator(color: widget.spinnerColor),
            ),
          );
        }

        if (userDocSnapshot.hasError) {
          return Scaffold(
            backgroundColor: widget.bgColor,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      size: 48,
                      color: Colors.orange,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppLocalizations.of(context)?.profileLoadError ??
                          'Impossible de charger votre profil. Vérifiez votre connexion.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _userDocFuture = _loadUserDoc();
                            });
                          },
                          child: const Text('Réessayer'),
                        ),
                        const SizedBox(width: 12),
                        TextButton(
                          onPressed: () => FirebaseAuth.instance.signOut(),
                          child: Text(
                            AppLocalizations.of(context)?.logout ??
                                'Se déconnecter',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (!userDocSnapshot.hasData || !userDocSnapshot.data!.exists) {
          return const InscriptionPage(initialFlow: AuthFlow.newUserInfo);
        }

        final userData =
            userDocSnapshot.data!.data() as Map<String, dynamic>? ?? {};
        final bool accountBlocked =
            userData['accountBlocked'] == true ||
            userData['recoveryStatus'] == 'pending';

        if (accountBlocked) {
          return AccountBlockedPage(userId: widget.uid);
        }

        return const AppInitializer(child: HomeBarrePage());
      },
    );
  }
}

class AccountBlockedPage extends StatefulWidget {
  final String userId;

  const AccountBlockedPage({super.key, required this.userId});

  @override
  State<AccountBlockedPage> createState() => _AccountBlockedPageState();
}

class _AccountBlockedPageState extends State<AccountBlockedPage> {
  bool _loading = false;

  Future<void> _refreshStatus() async {
    setState(() => _loading = true);
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.userId)
              .get();
      final data = doc.data() ?? {};
      final bool stillBlocked =
          data['accountBlocked'] == true || data['recoveryStatus'] == 'pending';

      if (!mounted) return;
      if (!stillBlocked) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => const AppInitializer(child: HomeBarrePage()),
          ),
          (_) => false,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bg = isDarkMode ? const Color(0xFF0F1116) : const Color(0xFFF6F9FF);
    final cardBg = isDarkMode ? const Color(0xFF1A2030) : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.orange.shade400, Colors.red.shade400],
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Icons.lock_outline,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      AppLocalizations.of(context)?.accountPendingValidation ??
                          'Compte en attente de validation',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppLocalizations.of(context)?.authRecoveryEmailNotice ??
                          'Votre demande de récupération a été enregistrée. Le compte sera débloqué dès que vous validez la demande dans Firebase.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isDarkMode ? Colors.white70 : Colors.black54,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _loading ? null : _refreshStatus,
                        child:
                            _loading
                                ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                                : Text(
                                  AppLocalizations.of(
                                        context,
                                      )?.checkValidation ??
                                      'Vérifier la validation',
                                ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => FirebaseAuth.instance.signOut(),
                      child: Text(
                        AppLocalizations.of(context)?.logout ??
                            'Se déconnecter',
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppInitializer extends StatefulWidget {
  final Widget child;
  const AppInitializer({Key? key, required this.child}) : super(key: key);

  @override
  _AppInitializerState createState() => _AppInitializerState();
}

class _AppInitializerState extends State<AppInitializer> {
  @override
  void initState() {
    super.initState();
    _initOneSignalAndSavePlayerId();
  }

  Future<void> _initOneSignalAndSavePlayerId() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final String? playerId = OneSignal.User.pushSubscription.id;

    if (playerId != null && playerId.isNotEmpty) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'oneSignalPlayerId': playerId,
        }, SetOptions(merge: true));
        debugPrint(
          "--- OneSignal: Player ID $playerId enregistré pour ${user.uid}",
        );
      } catch (e) {
        debugPrint("--- ERREUR OneSignal: $e");
      }
    } else {
      OneSignal.User.pushSubscription.addObserver((state) {
        final activeUser = FirebaseAuth.instance.currentUser;
        final newId = OneSignal.User.pushSubscription.id;
        if (activeUser != null && newId != null && newId.isNotEmpty) {
          FirebaseFirestore.instance
              .collection('users')
              .doc(activeUser.uid)
              .set({'oneSignalPlayerId': newId}, SetOptions(merge: true))
              .catchError((e) {
                debugPrint("--- ERREUR OneSignal observer: $e");
              });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

class HomeBarrePage extends StatefulWidget {
  const HomeBarrePage({super.key});

  @override
  _HomeBarrePageState createState() => _HomeBarrePageState();
}

class _HomeBarrePageState extends State<HomeBarrePage>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  late PageController _pageController;
  Key _homePageKey = UniqueKey();

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      RateAppService.onAppOpened(context, isMounted: () => mounted);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int page) {
    if (page != 1) {
      setState(() {
        _selectedIndex = page;
      });
    }
  }

  void _onItemTapped(int index) {
    if (index == 1) {
      _showAddOptionsDialog();
    } else {
      setState(() {
        _selectedIndex = index;
        _pageController.jumpToPage(index);
      });
    }
  }

  void _refreshHomePage() {
    setState(() {
      _homePageKey = UniqueKey();
    });
  }

  Future<Map<String, dynamic>> _getTodayJourneeStatus() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return {'hasConfirmed': false, 'liveJournee': null};
    }

    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    try {
      final query = await FirebaseFirestore.instance
          .collection('journees')
          .where('userId', isEqualTo: user.uid)
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('date', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
          .get();

      JourneeModel? liveJournee;
      bool hasConfirmed = false;

      for (final doc in query.docs) {
        final data = doc.data();
        if (data['note'] != null) {
          hasConfirmed = true;
        } else {
          liveJournee ??= JourneeModel.fromFirestore(doc);
        }
      }

      return {
        'hasConfirmed': hasConfirmed,
        'liveJournee': liveJournee,
      };
    } catch (e) {
      debugPrint('Erreur vérification journée du jour: $e');
      return {'hasConfirmed': false, 'liveJournee': null};
    }
  }

  void _showAddOptionsDialog() {
    final statusFuture = _getTodayJourneeStatus();
    final isDarkMode = appBrightnessNotifier.value == Brightness.dark;
    final Color dialogBackgroundColor =
        isDarkMode ? const Color(0xFF141416) : Colors.white;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: dialogBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (BuildContext sheetContext) {
        final primaryColor = Theme.of(sheetContext).colorScheme.primary;
        final Color textColor = isDarkMode ? Colors.white : Colors.black;
        final Color buttonBackgroundColor =
            isDarkMode
                ? const Color(0xFF222225)
                : primaryColor.withValues(alpha: 0.1);
        final Color buttonIconColor = primaryColor;
        final Color buttonTextColor = isDarkMode ? Colors.white : primaryColor;

        return SafeArea(
          child: Container(
            constraints: const BoxConstraints(maxHeight: 420),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            decoration: BoxDecoration(
              color: dialogBackgroundColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(25),
              ),
            ),
            child: FutureBuilder<Map<String, dynamic>>(
              future: statusFuture,
              builder: (context, snapshot) {
                final bool isLoadingStatus =
                    snapshot.connectionState == ConnectionState.waiting;
                final bool hasConfirmedToday =
                    snapshot.data?['hasConfirmed'] == true;
                final JourneeModel? liveJournee =
                    snapshot.data?['liveJournee'] as JourneeModel?;

                // 1 journée max par jour :
                // - Si confirmée aujourd'hui -> les 2 boutons sont désactivés jusqu'à 00h
                // - Si une journée en direct est déjà commencée -> "Raconter sa journée" désactivé,
                //   "Journée en direct" reste actif pour la compléter jusqu'à 00h
                final bool canCreateNormalDay =
                    !isLoadingStatus && !hasConfirmedToday && liveJournee == null;
                final bool canUseLiveDay =
                    !isLoadingStatus && !hasConfirmedToday;

                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppLocalizations.of(context)?.whatDoYouWantToAdd ??
                            'Que voulez-vous ajouter ?',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      if (hasConfirmedToday) ...[
                        const SizedBox(height: 6),
                        Text(
                          AppLocalizations.of(context)?.dayAlreadyPublishedToday ??
                              'Journée déjà publiée aujourd\'hui (prochaine à 00h)',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ] else if (liveJournee != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          AppLocalizations.of(context)?.liveDayInProgressHint ??
                              'Journée en direct en cours (modifiable jusqu\'à 00h)',
                          style: TextStyle(
                            fontSize: 12,
                            color: primaryColor,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Expanded(
                            child: _buildOptionButton(
                              icon: Icons.calendar_today,
                              label:
                                  AppLocalizations.of(context)?.tellMyDay ??
                                  'Raconter sa journée',
                              enabled: canCreateNormalDay,
                              onTap: canCreateNormalDay
                                  ? () {
                                      Navigator.pop(sheetContext);
                                      _navigateToRaconterJournee();
                                    }
                                  : null,
                              backgroundColor: buttonBackgroundColor,
                              iconColor: buttonIconColor,
                              textColor: buttonTextColor,
                              isDarkMode: isDarkMode,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildOptionButton(
                              icon: Icons.memory,
                              label:
                                  AppLocalizations.of(context)?.tellAMemory ??
                                  'Raconter un souvenir',
                              onTap: () {
                                Navigator.pop(sheetContext);
                                _navigateToRaconterSouvenir();
                              },
                              backgroundColor: buttonBackgroundColor,
                              iconColor: buttonIconColor,
                              textColor: buttonTextColor,
                              isDarkMode: isDarkMode,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Expanded(
                            child: _buildOptionButton(
                              icon: Icons.live_tv,
                              label: liveJournee != null
                                  ? (AppLocalizations.of(context)?.continueLiveDay ??
                                      'Continuer (en direct)')
                                  : (AppLocalizations.of(context)?.liveDay ??
                                      'Journée en direct'),
                              enabled: canUseLiveDay,
                              onTap: canUseLiveDay
                                  ? () {
                                      Navigator.pop(sheetContext);
                                      _navigateToJourneeEnDirect(
                                        existingDirectJournee: liveJournee,
                                      );
                                    }
                                  : null,
                              backgroundColor: buttonBackgroundColor,
                              iconColor: buttonIconColor,
                              textColor: buttonTextColor,
                              isDarkMode: isDarkMode,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildOptionButton(
                              icon: Icons.hourglass_top_rounded,
                              label:
                                  AppLocalizations.of(
                                        context,
                                      )?.timeCapsuleAddOption ??
                                      'Capsule Temporelle',
                              onTap: () {
                                Navigator.pop(sheetContext);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const TimeCapsulePage(),
                                  ),
                                );
                              },
                              backgroundColor: buttonBackgroundColor,
                              iconColor: buttonIconColor,
                              textColor: buttonTextColor,
                              isDarkMode: isDarkMode,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _navigateToJourneeEnDirect({JourneeModel? existingDirectJournee}) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            JourneeEnDirectPage(journeeToEdit: existingDirectJournee),
      ),
    );
    if (result == true && mounted) {
      _refreshHomePage();
      RateAppService.onPositiveActionCompleted(
        context,
        isMounted: () => mounted,
      );
    }
  }

  Future<void> _navigateToRaconterJournee() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const JourneePage()),
    );
    if (result == true && mounted) {
      RateAppService.onPositiveActionCompleted(
        context,
        isMounted: () => mounted,
      );
    }
  }

  Future<void> _navigateToRaconterSouvenir() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const SouvenirPage()),
    );
    if (result == true && mounted) {
      RateAppService.onPositiveActionCompleted(
        context,
        isMounted: () => mounted,
      );
    }
  }

  Widget _buildOptionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    required Color backgroundColor,
    required Color iconColor,
    required Color textColor,
    bool enabled = true,
    bool isDarkMode = false,
  }) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.4,
        child: Container(
          width: 130,
          height: 130,
          decoration: BoxDecoration(
            color:
                enabled
                    ? backgroundColor
                    : (isDarkMode
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.grey.withValues(alpha: 0.2)),
            borderRadius: BorderRadius.circular(20),
            border:
                isDarkMode
                    ? Border.all(
                      color: Colors.white.withValues(alpha: 0.07),
                      width: 1,
                    )
                    : null,
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color:
                          isDarkMode
                              ? Colors.black.withValues(alpha: 0.35)
                              : Colors.grey.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : [],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 50, color: enabled ? iconColor : Colors.grey),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: enabled ? textColor : Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Brightness>(
      valueListenable: appBrightnessNotifier,
      builder: (context, brightness, child) {
        final isDarkMode = brightness == Brightness.dark;
        final primaryColor = Theme.of(context).colorScheme.primary;
        final Color navbarBackgroundColor =
            isDarkMode ? const Color(0xFF18181B) : Colors.white;
        final Color selectedItemColor = primaryColor;
        final Color unselectedItemColor =
            isDarkMode ? Colors.grey[400]! : Colors.grey;
        final Color borderColor =
            isDarkMode
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.transparent;

        return Scaffold(
          body: Stack(
            children: [
              PageView(
                controller: _pageController,
                onPageChanged: _onPageChanged,
                physics: const NeverScrollableScrollPhysics(),
                children: <Widget>[
                  KeyedSubtree(key: _homePageKey, child: const HomePage()),
                  Container(color: isDarkMode ? Colors.black : Colors.white),
                  const KeyedSubtree(key: ValueKey(2), child: MemoriesPage()),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: navbarBackgroundColor,
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: borderColor,
                              width: isDarkMode ? 1.0 : 0.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    isDarkMode
                                        ? Colors.black54
                                        : Colors.grey.withOpacity(0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(30),
                            child: MediaQuery.removePadding(
                              context: context,
                              removeBottom: true,
                              child: BottomNavigationBar(
                                type: BottomNavigationBarType.fixed,
                                elevation: 0,
                                backgroundColor: navbarBackgroundColor,
                                selectedItemColor: selectedItemColor,
                                unselectedItemColor: unselectedItemColor,
                                showUnselectedLabels: false,
                                items: <BottomNavigationBarItem>[
                                  BottomNavigationBarItem(
                                    icon: const Icon(Icons.home),
                                    label:
                                        AppLocalizations.of(context)?.navHome ??
                                        'Accueil',
                                  ),
                                  BottomNavigationBarItem(
                                    icon: const Icon(Icons.add_circle),
                                    label:
                                        AppLocalizations.of(context)?.navAdd ??
                                        'Ajouter',
                                  ),
                                  BottomNavigationBarItem(
                                    icon: const Icon(Icons.person),
                                    label:
                                        AppLocalizations.of(
                                          context,
                                        )?.navMemories ??
                                        'Memories',
                                  ),
                                ],
                                currentIndex: _selectedIndex,
                                onTap: _onItemTapped,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
