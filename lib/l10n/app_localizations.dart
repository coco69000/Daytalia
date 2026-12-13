import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bg.dart';
import 'app_localizations_bs.dart';
import 'app_localizations_ca.dart';
import 'app_localizations_cs.dart';
import 'app_localizations_da.dart';
import 'app_localizations_de.dart';
import 'app_localizations_el.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_et.dart';
import 'app_localizations_fi.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hr.dart';
import 'app_localizations_hu.dart';
import 'app_localizations_is.dart';
import 'app_localizations_it.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_lt.dart';
import 'app_localizations_lv.dart';
import 'app_localizations_mk.dart';
import 'app_localizations_nb.dart';
import 'app_localizations_nl.dart';
import 'app_localizations_pl.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ro.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_sk.dart';
import 'app_localizations_sl.dart';
import 'app_localizations_sq.dart';
import 'app_localizations_sr.dart';
import 'app_localizations_sv.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_uk.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('bg'),
    Locale('bs'),
    Locale('ca'),
    Locale('cs'),
    Locale('da'),
    Locale('de'),
    Locale('el'),
    Locale('en'),
    Locale('es'),
    Locale('et'),
    Locale('fi'),
    Locale('fr'),
    Locale('hr'),
    Locale('hu'),
    Locale('is'),
    Locale('it'),
    Locale('ja'),
    Locale('ko'),
    Locale('lt'),
    Locale('lv'),
    Locale('mk'),
    Locale('nb'),
    Locale('nl'),
    Locale('pl'),
    Locale('pt'),
    Locale('ro'),
    Locale('ru'),
    Locale('sk'),
    Locale('sl'),
    Locale('sq'),
    Locale('sr'),
    Locale('sv'),
    Locale('tr'),
    Locale('uk'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In fr, this message translates to:
  /// **'Daytalia'**
  String get appTitle;

  /// No description provided for @myJournees.
  ///
  /// In fr, this message translates to:
  /// **'Mes Journées'**
  String get myJournees;

  /// No description provided for @mySouvenirs.
  ///
  /// In fr, this message translates to:
  /// **'Mes Souvenirs'**
  String get mySouvenirs;

  /// No description provided for @friends.
  ///
  /// In fr, this message translates to:
  /// **'Amis'**
  String get friends;

  /// No description provided for @world.
  ///
  /// In fr, this message translates to:
  /// **'Mondial'**
  String get world;

  /// No description provided for @vipTitle.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement VIP'**
  String get vipTitle;

  /// No description provided for @vipActive.
  ///
  /// In fr, this message translates to:
  /// **'Actif'**
  String get vipActive;

  /// No description provided for @settings.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get settings;

  /// No description provided for @logout.
  ///
  /// In fr, this message translates to:
  /// **'Déconnexion'**
  String get logout;

  /// No description provided for @language.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get language;

  /// No description provided for @manageNotifications.
  ///
  /// In fr, this message translates to:
  /// **'Gérer les notifications'**
  String get manageNotifications;

  /// No description provided for @customizationThemeCards.
  ///
  /// In fr, this message translates to:
  /// **'Personnalisation des thèmes et cartes'**
  String get customizationThemeCards;

  /// No description provided for @customizationAI.
  ///
  /// In fr, this message translates to:
  /// **'Personnalisation de l\'IA'**
  String get customizationAI;

  /// No description provided for @privacyPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Vie Privée & Confidentialité'**
  String get privacyPolicy;

  /// No description provided for @termsOfService.
  ///
  /// In fr, this message translates to:
  /// **'Conditions d\'utilisation (EULA) & Aide'**
  String get termsOfService;

  /// No description provided for @about.
  ///
  /// In fr, this message translates to:
  /// **'À Propos'**
  String get about;

  /// No description provided for @aboutContent.
  ///
  /// In fr, this message translates to:
  /// **'Daytalia : Votre journal de vie personnel, enrichi par l\'IA.'**
  String get aboutContent;

  /// No description provided for @deleteAccount.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte'**
  String get deleteAccount;

  /// No description provided for @deleteAccountConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte ?'**
  String get deleteAccountConfirmTitle;

  /// No description provided for @deleteAccountConfirmContent.
  ///
  /// In fr, this message translates to:
  /// **'Cette action est irréversible. Toutes vos journées, souvenirs, photos et votre autobiographie seront définitivement supprimés.'**
  String get deleteAccountConfirmContent;

  /// No description provided for @deletePermanently.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement'**
  String get deletePermanently;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @close.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get close;

  /// No description provided for @addBio.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une bio'**
  String get addBio;

  /// No description provided for @enterBioHint.
  ///
  /// In fr, this message translates to:
  /// **'Entrez votre bio'**
  String get enterBioHint;

  /// No description provided for @likes.
  ///
  /// In fr, this message translates to:
  /// **'J\'aime'**
  String get likes;

  /// No description provided for @pinnedJournees.
  ///
  /// In fr, this message translates to:
  /// **'Mes journées épinglées'**
  String get pinnedJournees;

  /// No description provided for @pinnedSouvenirs.
  ///
  /// In fr, this message translates to:
  /// **'Mes souvenirs épinglés'**
  String get pinnedSouvenirs;

  /// No description provided for @customization.
  ///
  /// In fr, this message translates to:
  /// **'Personnalisation'**
  String get customization;

  /// No description provided for @appTheme.
  ///
  /// In fr, this message translates to:
  /// **'Thème de l\'application'**
  String get appTheme;

  /// No description provided for @themeLight.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In fr, this message translates to:
  /// **'Système'**
  String get themeSystem;

  /// No description provided for @notifications.
  ///
  /// In fr, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @vipOptionTitle.
  ///
  /// In fr, this message translates to:
  /// **'Option VIP'**
  String get vipOptionTitle;

  /// No description provided for @vipOptionContent.
  ///
  /// In fr, this message translates to:
  /// **'Cette option est réservée aux membres VIP. Appuyez sur \'Devenir VIP\' pour en savoir plus.'**
  String get vipOptionContent;

  /// No description provided for @becomeVip.
  ///
  /// In fr, this message translates to:
  /// **'Devenir VIP'**
  String get becomeVip;

  /// No description provided for @ok.
  ///
  /// In fr, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @navHome.
  ///
  /// In fr, this message translates to:
  /// **'Accueil'**
  String get navHome;

  /// No description provided for @navAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get navAdd;

  /// No description provided for @navMemories.
  ///
  /// In fr, this message translates to:
  /// **'Memories'**
  String get navMemories;

  /// No description provided for @premiumFeature.
  ///
  /// In fr, this message translates to:
  /// **'Fonctionnalité Premium'**
  String get premiumFeature;

  /// No description provided for @later.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get later;

  /// No description provided for @redirectingToSubscription.
  ///
  /// In fr, this message translates to:
  /// **'Redirection vers la page d\'abonnement...'**
  String get redirectingToSubscription;

  /// No description provided for @floatingMode.
  ///
  /// In fr, this message translates to:
  /// **'Mode flottant'**
  String get floatingMode;

  /// No description provided for @calmMode.
  ///
  /// In fr, this message translates to:
  /// **'Mode calme'**
  String get calmMode;

  /// No description provided for @aiAdvice.
  ///
  /// In fr, this message translates to:
  /// **'Conseils IA'**
  String get aiAdvice;

  /// No description provided for @generatingAdvice.
  ///
  /// In fr, this message translates to:
  /// **'Génération de vos conseils...'**
  String get generatingAdvice;

  /// No description provided for @noDetailsProvided.
  ///
  /// In fr, this message translates to:
  /// **'Aucun détail fourni.'**
  String get noDetailsProvided;

  /// No description provided for @seeAiAdvice.
  ///
  /// In fr, this message translates to:
  /// **'Voir les conseils de l\'IA'**
  String get seeAiAdvice;

  /// No description provided for @emptyJourneesMessage.
  ///
  /// In fr, this message translates to:
  /// **'Aucune journée à afficher. \nCréez-en une pour commencer !'**
  String get emptyJourneesMessage;

  /// No description provided for @emptySouvenirsMessage.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'avez aucun souvenir pour le moment.'**
  String get emptySouvenirsMessage;

  /// No description provided for @noJourneesAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Aucune journée disponible pour le moment.'**
  String get noJourneesAvailable;

  /// No description provided for @noDescription.
  ///
  /// In fr, this message translates to:
  /// **'Aucune description'**
  String get noDescription;

  /// No description provided for @noText.
  ///
  /// In fr, this message translates to:
  /// **'Aucun texte'**
  String get noText;

  /// No description provided for @noCommentsYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucun commentaire pour le moment.'**
  String get noCommentsYet;

  /// No description provided for @friendsJourneesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Journées de mes amis'**
  String get friendsJourneesTitle;

  /// No description provided for @worldJourneesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Journées mondiales'**
  String get worldJourneesTitle;

  /// No description provided for @enableSharingToSeeWorld.
  ///
  /// In fr, this message translates to:
  /// **'Activez le partage pour voir les journées du monde entier.'**
  String get enableSharingToSeeWorld;

  /// No description provided for @shareMyJournee.
  ///
  /// In fr, this message translates to:
  /// **'Partager ma journée'**
  String get shareMyJournee;

  /// No description provided for @journeeVisibleGlobal.
  ///
  /// In fr, this message translates to:
  /// **'Votre journée est maintenant visible dans le fil mondial.'**
  String get journeeVisibleGlobal;

  /// No description provided for @journeeNotVisibleGlobal.
  ///
  /// In fr, this message translates to:
  /// **'Votre journée n\'est plus visible dans le fil mondial.'**
  String get journeeNotVisibleGlobal;

  /// No description provided for @postJourneeToSeeContent.
  ///
  /// In fr, this message translates to:
  /// **'Postez votre journée pour voir le contenu complet des autres utilisateurs.'**
  String get postJourneeToSeeContent;

  /// No description provided for @postJourneeFirst.
  ///
  /// In fr, this message translates to:
  /// **'Postez votre journée d\'abord !'**
  String get postJourneeFirst;

  /// No description provided for @confirmJourneeFirst.
  ///
  /// In fr, this message translates to:
  /// **'Confirmez votre journée d\'abord pour activer la recherche de similaires.'**
  String get confirmJourneeFirst;

  /// No description provided for @confirmMyJournee.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer ma journée'**
  String get confirmMyJournee;

  /// No description provided for @souvenirsFilters.
  ///
  /// In fr, this message translates to:
  /// **'Filtres Souvenirs'**
  String get souvenirsFilters;

  /// No description provided for @journeesFilters.
  ///
  /// In fr, this message translates to:
  /// **'Filtres Journées'**
  String get journeesFilters;

  /// No description provided for @mostRecent.
  ///
  /// In fr, this message translates to:
  /// **'Plus récente'**
  String get mostRecent;

  /// No description provided for @leastRecent.
  ///
  /// In fr, this message translates to:
  /// **'Moins récente'**
  String get leastRecent;

  /// No description provided for @filterAll.
  ///
  /// In fr, this message translates to:
  /// **'Toutes'**
  String get filterAll;

  /// No description provided for @withComment.
  ///
  /// In fr, this message translates to:
  /// **'Avec commentaire'**
  String get withComment;

  /// No description provided for @withoutComment.
  ///
  /// In fr, this message translates to:
  /// **'Sans commentaire'**
  String get withoutComment;

  /// No description provided for @edit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get delete;

  /// No description provided for @report.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get report;

  /// No description provided for @reportContent.
  ///
  /// In fr, this message translates to:
  /// **'Signaler ce contenu'**
  String get reportContent;

  /// No description provided for @reportPost.
  ///
  /// In fr, this message translates to:
  /// **'Signaler ce post'**
  String get reportPost;

  /// No description provided for @republishJournee.
  ///
  /// In fr, this message translates to:
  /// **'Republier cette journée'**
  String get republishJournee;

  /// No description provided for @react.
  ///
  /// In fr, this message translates to:
  /// **'Réagir'**
  String get react;

  /// No description provided for @reactions.
  ///
  /// In fr, this message translates to:
  /// **'Réactions'**
  String get reactions;

  /// No description provided for @comment.
  ///
  /// In fr, this message translates to:
  /// **'Commenter'**
  String get comment;

  /// No description provided for @comments.
  ///
  /// In fr, this message translates to:
  /// **'Commentaires'**
  String get comments;

  /// No description provided for @addCommentHint.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un commentaire...'**
  String get addCommentHint;

  /// No description provided for @send.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get send;

  /// No description provided for @sendReport.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le signalement'**
  String get sendReport;

  /// No description provided for @reportReasonPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Précisez la raison de votre signalement pour notre équipe de modération :'**
  String get reportReasonPrompt;

  /// No description provided for @reportReasonHint.
  ///
  /// In fr, this message translates to:
  /// **'Précisez la raison (faux profil, harcèlement...)'**
  String get reportReasonHint;

  /// No description provided for @reportSentSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Signalement transmis à la modération. Merci.'**
  String get reportSentSuccess;

  /// No description provided for @commentReportedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Commentaire signalé à la modération.'**
  String get commentReportedSuccess;

  /// No description provided for @loadingQualityOfLife.
  ///
  /// In fr, this message translates to:
  /// **'Chargement de votre qualité de vie...'**
  String get loadingQualityOfLife;

  /// No description provided for @yourQualityOfLife.
  ///
  /// In fr, this message translates to:
  /// **'Votre Qualité de Vie'**
  String get yourQualityOfLife;

  /// No description provided for @dataReliability.
  ///
  /// In fr, this message translates to:
  /// **'Fiabilité des données : '**
  String get dataReliability;

  /// No description provided for @quality.
  ///
  /// In fr, this message translates to:
  /// **'Qualité'**
  String get quality;

  /// No description provided for @qolVeryLowDesc.
  ///
  /// In fr, this message translates to:
  /// **'Votre qualité de vie est actuellement très basse. Il est important de prendre soin de vous, de vous entourer et de chercher du soutien.'**
  String get qolVeryLowDesc;

  /// No description provided for @qolLowDesc.
  ///
  /// In fr, this message translates to:
  /// **'Votre qualité de vie peut être améliorée. Concentrez-vous sur des activités positives et prenez soin de votre bien-être mental et physique.'**
  String get qolLowDesc;

  /// No description provided for @qolMediumDesc.
  ///
  /// In fr, this message translates to:
  /// **'Votre qualité de vie est moyenne. Il y a des opportunités d\'amélioration dans votre quotidien.'**
  String get qolMediumDesc;

  /// No description provided for @qolGoodDesc.
  ///
  /// In fr, this message translates to:
  /// **'Votre qualité de vie est bonne ! Continuez à maintenir un équilibre positif dans votre vie.'**
  String get qolGoodDesc;

  /// No description provided for @qolExcellentDesc.
  ///
  /// In fr, this message translates to:
  /// **'Votre qualité de vie est excellente ! Continuez à cultiver les habitudes qui vous apportent du bonheur et de la satisfaction.'**
  String get qolExcellentDesc;

  /// No description provided for @searchingSimilarJournees.
  ///
  /// In fr, this message translates to:
  /// **'Recherche de journées similaires...'**
  String get searchingSimilarJournees;

  /// No description provided for @noSimilarJourneesFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucune journée similaire trouvée.'**
  String get noSimilarJourneesFound;

  /// No description provided for @yourSimilarJournees.
  ///
  /// In fr, this message translates to:
  /// **'Vos Journées Similaires'**
  String get yourSimilarJournees;

  /// No description provided for @similarJourneesFound.
  ///
  /// In fr, this message translates to:
  /// **'Journées similaires trouvées :'**
  String get similarJourneesFound;

  /// No description provided for @similarJournees.
  ///
  /// In fr, this message translates to:
  /// **'Journées Similaires'**
  String get similarJournees;

  /// No description provided for @todayJournee.
  ///
  /// In fr, this message translates to:
  /// **'Journée d\'aujourd\'hui'**
  String get todayJournee;

  /// No description provided for @searchSimilarJournees.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher des journées similaires'**
  String get searchSimilarJournees;

  /// No description provided for @associatedSouvenirs.
  ///
  /// In fr, this message translates to:
  /// **'Souvenirs associés :'**
  String get associatedSouvenirs;

  /// No description provided for @journeeDeletedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Journée supprimée avec succès'**
  String get journeeDeletedSuccess;

  /// No description provided for @souvenirDeletedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Souvenir supprimé avec succès'**
  String get souvenirDeletedSuccess;

  /// No description provided for @alreadyModifiedSouvenirToday.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà modifié ce souvenir aujourd\'hui.'**
  String get alreadyModifiedSouvenirToday;

  /// No description provided for @alreadyModifiedJourneeToday.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà modifié cette journée aujourd\'hui.'**
  String get alreadyModifiedJourneeToday;

  /// No description provided for @mustBeLoggedIn.
  ///
  /// In fr, this message translates to:
  /// **'Vous devez être connecté'**
  String get mustBeLoggedIn;

  /// No description provided for @notLoggedIn.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'êtes pas connecté.'**
  String get notLoggedIn;

  /// No description provided for @haventPostedJourneeToday.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'avez pas encore posté de journée aujourd\'hui.'**
  String get haventPostedJourneeToday;

  /// No description provided for @invalidJourneeError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur : Journée non valide'**
  String get invalidJourneeError;

  /// No description provided for @unableToLoadData.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger les données.'**
  String get unableToLoadData;

  /// No description provided for @loadingError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur de chargement.'**
  String get loadingError;

  /// No description provided for @error.
  ///
  /// In fr, this message translates to:
  /// **'Erreur'**
  String get error;

  /// No description provided for @errorPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Erreur : '**
  String get errorPrefix;

  /// No description provided for @deleteError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de la suppression : '**
  String get deleteError;

  /// No description provided for @sendError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de l\'envoi : '**
  String get sendError;

  /// No description provided for @fromUser.
  ///
  /// In fr, this message translates to:
  /// **'De '**
  String get fromUser;

  /// No description provided for @repostedFrom.
  ///
  /// In fr, this message translates to:
  /// **'Republié de '**
  String get repostedFrom;

  /// No description provided for @ratingPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Note: '**
  String get ratingPrefix;

  /// No description provided for @souvenirOfDay.
  ///
  /// In fr, this message translates to:
  /// **'Souvenir de ma journée'**
  String get souvenirOfDay;

  /// No description provided for @vipFeature.
  ///
  /// In fr, this message translates to:
  /// **'Fonctionnalité VIP'**
  String get vipFeature;

  /// No description provided for @onboardingDiscoverTitle.
  ///
  /// In fr, this message translates to:
  /// **'Découvrir Daytalia'**
  String get onboardingDiscoverTitle;

  /// No description provided for @onboardingSkip.
  ///
  /// In fr, this message translates to:
  /// **'Passer'**
  String get onboardingSkip;

  /// No description provided for @onboardingSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Quelques écrans pour comprendre les fonctions principales.'**
  String get onboardingSubtitle;

  /// No description provided for @onboardingStep1Title.
  ///
  /// In fr, this message translates to:
  /// **'Bienvenue dans Daytalia'**
  String get onboardingStep1Title;

  /// No description provided for @onboardingStep1Desc.
  ///
  /// In fr, this message translates to:
  /// **'Votre espace pour écrire vos journées, garder vos souvenirs et suivre votre évolution au fil du temps.'**
  String get onboardingStep1Desc;

  /// No description provided for @onboardingStep2Title.
  ///
  /// In fr, this message translates to:
  /// **'Racontez vos journées'**
  String get onboardingStep2Title;

  /// No description provided for @onboardingStep2Desc.
  ///
  /// In fr, this message translates to:
  /// **'Notez ce que vous vivez dans l’éditeur. Vous pouvez ajouter du texte, des photos, une note et même une version en direct.'**
  String get onboardingStep2Desc;

  /// No description provided for @onboardingStep3Title.
  ///
  /// In fr, this message translates to:
  /// **'Classez vos souvenirs'**
  String get onboardingStep3Title;

  /// No description provided for @onboardingStep3Desc.
  ///
  /// In fr, this message translates to:
  /// **'Transformez vos moments forts en souvenirs, épinglez-les, puis retrouvez-les facilement depuis Memories.'**
  String get onboardingStep3Desc;

  /// No description provided for @onboardingStep4Title.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez votre autobiographie automatiquement'**
  String get onboardingStep4Title;

  /// No description provided for @onboardingStep4Desc.
  ///
  /// In fr, this message translates to:
  /// **'Daytalia peut transformer vos journées, souvenirs et notes en autobiographie automatiquement pour créer un récit plus complet de votre vie.'**
  String get onboardingStep4Desc;

  /// No description provided for @onboardingStep5Title.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez vos amis et partagez'**
  String get onboardingStep5Title;

  /// No description provided for @onboardingStep5Desc.
  ///
  /// In fr, this message translates to:
  /// **'Vous pouvez ajouter des amis, partager vos journées et vos souvenirs, et choisir ce que vous rendez visible selon vos préférences.'**
  String get onboardingStep5Desc;

  /// No description provided for @onboardingStep6Title.
  ///
  /// In fr, this message translates to:
  /// **'Personnalisez l’app'**
  String get onboardingStep6Title;

  /// No description provided for @onboardingStep6Desc.
  ///
  /// In fr, this message translates to:
  /// **'Dans les paramètres, changez le thème, les cartes, l’IA et relancez ce tutoriel quand vous voulez.'**
  String get onboardingStep6Desc;

  /// No description provided for @onboardingConnectPhone.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter avec mon numéro'**
  String get onboardingConnectPhone;

  /// No description provided for @onboardingRecoverPhone.
  ///
  /// In fr, this message translates to:
  /// **'Récupérer mon compte avec un numéro'**
  String get onboardingRecoverPhone;

  /// No description provided for @onboardingBtnBack.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get onboardingBtnBack;

  /// No description provided for @onboardingBtnStart.
  ///
  /// In fr, this message translates to:
  /// **'Commencer'**
  String get onboardingBtnStart;

  /// No description provided for @onboardingBtnNext.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get onboardingBtnNext;

  /// No description provided for @onboardingHintStep1.
  ///
  /// In fr, this message translates to:
  /// **'Vous pouvez revenir ici plus tard depuis les paramètres si vous voulez revoir les écrans.'**
  String get onboardingHintStep1;

  /// No description provided for @onboardingHintStep2.
  ///
  /// In fr, this message translates to:
  /// **'Essayez de démarrer par une journée simple : une phrase suffit pour commencer.'**
  String get onboardingHintStep2;

  /// No description provided for @onboardingHintStep3.
  ///
  /// In fr, this message translates to:
  /// **'Les souvenirs servent à conserver les moments importants et à les retrouver facilement.'**
  String get onboardingHintStep3;

  /// No description provided for @onboardingHintStep4.
  ///
  /// In fr, this message translates to:
  /// **'L’option autobiographie automatique s’appuie sur ce que vous écrivez pour construire un récit plus long et plus cohérent.'**
  String get onboardingHintStep4;

  /// No description provided for @onboardingHintStep5.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez des amis pour partager ce que vous voulez montrer, tout en gardant le contrôle sur votre confidentialité.'**
  String get onboardingHintStep5;

  /// No description provided for @onboardingHintStep6.
  ///
  /// In fr, this message translates to:
  /// **'Les paramètres servent aussi à relancer le tutoriel ou à demander un redémarrage après certains changements.'**
  String get onboardingHintStep6;

  /// No description provided for @authChooseBirthdate.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez votre date de naissance'**
  String get authChooseBirthdate;

  /// No description provided for @authInvalidPhoneFormat.
  ///
  /// In fr, this message translates to:
  /// **'Le numéro de téléphone doit être au format international, par exemple +33612345678.'**
  String get authInvalidPhoneFormat;

  /// No description provided for @authErrorPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Erreur :'**
  String get authErrorPrefix;

  /// No description provided for @authOtpInvalidOrExpired.
  ///
  /// In fr, this message translates to:
  /// **'Code OTP invalide ou expiré.'**
  String get authOtpInvalidOrExpired;

  /// No description provided for @authEnterPhonePrompt.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer votre numéro de téléphone.'**
  String get authEnterPhonePrompt;

  /// No description provided for @authEnterOldPhonePrompt.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer votre ancien numéro.'**
  String get authEnterOldPhonePrompt;

  /// No description provided for @authNoAccountFoundOldPhone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun compte trouvé avec cet ancien numéro.'**
  String get authNoAccountFoundOldPhone;

  /// No description provided for @authErrorOccurred.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur est survenue.'**
  String get authErrorOccurred;

  /// No description provided for @authLoginFailedPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Connexion échouée :'**
  String get authLoginFailedPrefix;

  /// No description provided for @authMustAcceptTerms.
  ///
  /// In fr, this message translates to:
  /// **'Vous devez accepter les Conditions d\'utilisation (EULA) et la Politique de confidentialité.'**
  String get authMustAcceptTerms;

  /// No description provided for @authProfileCreationError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de la création du profil.'**
  String get authProfileCreationError;

  /// No description provided for @authCompleteRequiredFields.
  ///
  /// In fr, this message translates to:
  /// **'Complétez tous les champs requis.'**
  String get authCompleteRequiredFields;

  /// No description provided for @authAccountToRecoverNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Compte à récupérer introuvable.'**
  String get authAccountToRecoverNotFound;

  /// No description provided for @authRecoveryRequestSent.
  ///
  /// In fr, this message translates to:
  /// **'Demande envoyée. Votre compte sera débloqué après validation Firebase.'**
  String get authRecoveryRequestSent;

  /// No description provided for @authRecoveryErrorPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de l\'envoi de la demande :'**
  String get authRecoveryErrorPrefix;

  /// No description provided for @authRecoveryEmailSubject.
  ///
  /// In fr, this message translates to:
  /// **'Demande de récupération Daytalia'**
  String get authRecoveryEmailSubject;

  /// No description provided for @authUsernameTaken.
  ///
  /// In fr, this message translates to:
  /// **'Ce pseudo est déjà pris'**
  String get authUsernameTaken;

  /// No description provided for @authEnterPhoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Entrez votre numéro pour continuer'**
  String get authEnterPhoneTitle;

  /// No description provided for @authEnterPhoneSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Recevez un code pour vous connecter ou démarrer la création de votre compte.'**
  String get authEnterPhoneSubtitle;

  /// No description provided for @authPhoneNumberLabel.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de téléphone'**
  String get authPhoneNumberLabel;

  /// No description provided for @authContinueBtn.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get authContinueBtn;

  /// No description provided for @authRecoverAccountBtn.
  ///
  /// In fr, this message translates to:
  /// **'Récupérer mon compte'**
  String get authRecoverAccountBtn;

  /// No description provided for @authTermsNotice.
  ///
  /// In fr, this message translates to:
  /// **'En continuant, vous confirmez avoir plus de 13 ans et accepter nos Conditions d\'utilisation (EULA) et notre Politique de confidentialité.'**
  String get authTermsNotice;

  /// No description provided for @authEnterOldNumberTitle.
  ///
  /// In fr, this message translates to:
  /// **'Entrez le numéro associé à votre compte'**
  String get authEnterOldNumberTitle;

  /// No description provided for @authEnterNewNumberTitle.
  ///
  /// In fr, this message translates to:
  /// **'Entrez votre nouveau numéro'**
  String get authEnterNewNumberTitle;

  /// No description provided for @authOldNumberSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Nous allons identifier le compte associé à ce numéro.'**
  String get authOldNumberSubtitle;

  /// No description provided for @authNewNumberSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Nous allons envoyer un code sur votre nouveau numéro.'**
  String get authNewNumberSubtitle;

  /// No description provided for @authSendCodeBtn.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le code'**
  String get authSendCodeBtn;

  /// No description provided for @authOtpSentTo.
  ///
  /// In fr, this message translates to:
  /// **'Entrez le code envoyé au'**
  String get authOtpSentTo;

  /// No description provided for @authVerificationCodeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Code de vérification'**
  String get authVerificationCodeLabel;

  /// No description provided for @authVerifyBtn.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier'**
  String get authVerifyBtn;

  /// No description provided for @authFinalizeRecoveryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Finalisez la récupération de votre compte'**
  String get authFinalizeRecoveryTitle;

  /// No description provided for @authFinalizeRecoverySubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Le nouveau numéro a été vérifié. Complétez les informations pour envoyer la demande de déblocage.'**
  String get authFinalizeRecoverySubtitle;

  /// No description provided for @authFullNameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nom Prénom'**
  String get authFullNameLabel;

  /// No description provided for @authFullNameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer votre nom et prénom'**
  String get authFullNameRequired;

  /// No description provided for @authBirthDateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Date de naissance'**
  String get authBirthDateLabel;

  /// No description provided for @authBirthDateRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez choisir votre date de naissance'**
  String get authBirthDateRequired;

  /// No description provided for @authUsernameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Pseudo'**
  String get authUsernameLabel;

  /// No description provided for @authUsernameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer un pseudo'**
  String get authUsernameRequired;

  /// No description provided for @authUsernameMinLength.
  ///
  /// In fr, this message translates to:
  /// **'Le pseudo doit faire au moins 3 caractères'**
  String get authUsernameMinLength;

  /// No description provided for @authUsernameInvalidFormat.
  ///
  /// In fr, this message translates to:
  /// **'Format invalide (lettres, chiffres, _ )'**
  String get authUsernameInvalidFormat;

  /// No description provided for @authRecoveryEmailNotice.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande sera envoyée à corentinparrel2@gmail.com et enregistrée dans Firebase en attente de validation.'**
  String get authRecoveryEmailNotice;

  /// No description provided for @authSendRecoveryRequestBtn.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer ma demande'**
  String get authSendRecoveryRequestBtn;

  /// No description provided for @authFinalizeSignupTitle.
  ///
  /// In fr, this message translates to:
  /// **'Finalisez votre inscription'**
  String get authFinalizeSignupTitle;

  /// No description provided for @authFinalizeSignupSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Créez votre profil pour personnaliser votre espace Daytalia.'**
  String get authFinalizeSignupSubtitle;

  /// No description provided for @authFirstNameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Prénom'**
  String get authFirstNameLabel;

  /// No description provided for @authLastNameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get authLastNameLabel;

  /// No description provided for @authRequiredField.
  ///
  /// In fr, this message translates to:
  /// **'Requis'**
  String get authRequiredField;

  /// No description provided for @authCurrentQualityOfLife.
  ///
  /// In fr, this message translates to:
  /// **'Votre qualité de vie actuelle :'**
  String get authCurrentQualityOfLife;

  /// No description provided for @authAcceptPrefix.
  ///
  /// In fr, this message translates to:
  /// **'J\'accepte les '**
  String get authAcceptPrefix;

  /// No description provided for @authTermsEula.
  ///
  /// In fr, this message translates to:
  /// **'Conditions d\'utilisation (EULA)'**
  String get authTermsEula;

  /// No description provided for @authAndThe.
  ///
  /// In fr, this message translates to:
  /// **' et la '**
  String get authAndThe;

  /// No description provided for @authPrivacyPolicyLink.
  ///
  /// In fr, this message translates to:
  /// **'Politique de confidentialité'**
  String get authPrivacyPolicyLink;

  /// No description provided for @authFinishSignupBtn.
  ///
  /// In fr, this message translates to:
  /// **'Terminer l\'inscription'**
  String get authFinishSignupBtn;

  /// No description provided for @postColorDialogTitle.
  ///
  /// In fr, this message translates to:
  /// **'Couleur de cette publication'**
  String get postColorDialogTitle;

  /// No description provided for @postColorFollowGlobal.
  ///
  /// In fr, this message translates to:
  /// **'Suivre le paramètre global'**
  String get postColorFollowGlobal;

  /// No description provided for @moreEmojisDialogTitle.
  ///
  /// In fr, this message translates to:
  /// **'Plus d\'emojis'**
  String get moreEmojisDialogTitle;

  /// No description provided for @closeBtn.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get closeBtn;

  /// No description provided for @addPhotosOption.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter des photos'**
  String get addPhotosOption;

  /// No description provided for @photosSelectError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur sélection photos :'**
  String get photosSelectError;

  /// No description provided for @addVideoOption.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une vidéo (max 40 Mo, 60s max)'**
  String get addVideoOption;

  /// No description provided for @videoTooLargeError.
  ///
  /// In fr, this message translates to:
  /// **'La vidéo est trop volumineuse (max 40 Mo).'**
  String get videoTooLargeError;

  /// No description provided for @videoTooLongError.
  ///
  /// In fr, this message translates to:
  /// **'La vidéo dépasse la durée maximale autorisée de 60 secondes'**
  String get videoTooLongError;

  /// No description provided for @videoSelectError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur sélection vidéo :'**
  String get videoSelectError;

  /// No description provided for @micPermissionDenied.
  ///
  /// In fr, this message translates to:
  /// **'Permission microphone refusée'**
  String get micPermissionDenied;

  /// No description provided for @voiceSpeechError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur vocale :'**
  String get voiceSpeechError;

  /// No description provided for @speechNotAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Reconnaissance vocale indisponible'**
  String get speechNotAvailable;

  /// No description provided for @textEnhancedByAI.
  ///
  /// In fr, this message translates to:
  /// **'Texte amélioré par l\'IA ✨'**
  String get textEnhancedByAI;

  /// No description provided for @textEnhanceError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de l\'amélioration IA :'**
  String get textEnhanceError;

  /// No description provided for @writeMin10WordsToAnalyze.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez écrire au moins 10 mots pour analyser la journée.'**
  String get writeMin10WordsToAnalyze;

  /// No description provided for @analysisOrSaveError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de l\'analyse ou l\'enregistrement :'**
  String get analysisOrSaveError;

  /// No description provided for @writeSomethingPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez écrire quelque chose, ajouter une image, une vidéo, un emoji ou une note manuelle.'**
  String get writeSomethingPrompt;

  /// No description provided for @daySavedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Journée enregistrée !'**
  String get daySavedSuccess;

  /// No description provided for @saveError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de l\'enregistrement :'**
  String get saveError;

  /// No description provided for @finishBtn.
  ///
  /// In fr, this message translates to:
  /// **'Terminer'**
  String get finishBtn;

  /// No description provided for @tooltipVoiceDictation.
  ///
  /// In fr, this message translates to:
  /// **'Dictée vocale'**
  String get tooltipVoiceDictation;

  /// No description provided for @tooltipAddPhotosVideos.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter photos / vidéos'**
  String get tooltipAddPhotosVideos;

  /// No description provided for @tooltipHideText.
  ///
  /// In fr, this message translates to:
  /// **'Masquer du texte'**
  String get tooltipHideText;

  /// No description provided for @tooltipPostColor.
  ///
  /// In fr, this message translates to:
  /// **'Couleur de la publication'**
  String get tooltipPostColor;

  /// No description provided for @manualNoteLabel.
  ///
  /// In fr, this message translates to:
  /// **'Note manuelle :'**
  String get manualNoteLabel;

  /// No description provided for @cancelBtn.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancelBtn;

  /// No description provided for @manualNoteButton.
  ///
  /// In fr, this message translates to:
  /// **'Note Manuelle'**
  String get manualNoteButton;

  /// No description provided for @postAsSouvenir.
  ///
  /// In fr, this message translates to:
  /// **'Poster en tant que souvenir'**
  String get postAsSouvenir;

  /// No description provided for @min10WordsOrMediaToActivate.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez au moins 10 mots ou ajoutez un média pour activer.'**
  String get min10WordsOrMediaToActivate;

  /// No description provided for @vipOnlyOption.
  ///
  /// In fr, this message translates to:
  /// **'Option réservée aux membres VIP.'**
  String get vipOnlyOption;

  /// No description provided for @saveWithoutAINote.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer sans note IA'**
  String get saveWithoutAINote;

  /// No description provided for @min10WordsRequired.
  ///
  /// In fr, this message translates to:
  /// **'Min. 10 mots requis'**
  String get min10WordsRequired;

  /// No description provided for @analyzeAndRateWithAI.
  ///
  /// In fr, this message translates to:
  /// **'Analyser et noter avec IA'**
  String get analyzeAndRateWithAI;

  /// No description provided for @writeAtLeast10WordsToSave.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez au moins 10 mots pour enregistrer'**
  String get writeAtLeast10WordsToSave;

  /// No description provided for @saveBtn.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get saveBtn;

  /// No description provided for @hideThisTextTo.
  ///
  /// In fr, this message translates to:
  /// **'Cacher ce texte à :'**
  String get hideThisTextTo;

  /// No description provided for @noFriendsFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucun ami trouvé.'**
  String get noFriendsFound;

  /// No description provided for @deleteMasking.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer le masquage'**
  String get deleteMasking;

  /// No description provided for @confirmBtn.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get confirmBtn;

  /// No description provided for @selectAtLeastOneFriend.
  ///
  /// In fr, this message translates to:
  /// **'Sélectionnez au moins un ami'**
  String get selectAtLeastOneFriend;

  /// No description provided for @selectTextToHidePrompt.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez sélectionner du texte à masquer dans l\'éditeur'**
  String get selectTextToHidePrompt;

  /// No description provided for @selectionIsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'La sélection est vide'**
  String get selectionIsEmpty;

  /// No description provided for @editFriends.
  ///
  /// In fr, this message translates to:
  /// **'Modifier les amis'**
  String get editFriends;

  /// No description provided for @selectFriends.
  ///
  /// In fr, this message translates to:
  /// **'Sélectionner les amis'**
  String get selectFriends;

  /// No description provided for @hiddenTextLabel.
  ///
  /// In fr, this message translates to:
  /// **'Texte masqué :'**
  String get hiddenTextLabel;

  /// No description provided for @dailyLimitReachedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Limite quotidienne atteinte'**
  String get dailyLimitReachedTitle;

  /// No description provided for @dailyLimitReachedSouvenirDesc.
  ///
  /// In fr, this message translates to:
  /// **'L\'analyse de ce souvenir pour votre autobiographie ne sera pas prise en compte.'**
  String get dailyLimitReachedSouvenirDesc;

  /// No description provided for @learnMoreBtn.
  ///
  /// In fr, this message translates to:
  /// **'En savoir plus'**
  String get learnMoreBtn;

  /// No description provided for @becomeVipBtn.
  ///
  /// In fr, this message translates to:
  /// **'Devenir VIP'**
  String get becomeVipBtn;

  /// No description provided for @souvenirAnalysisDialogTitle.
  ///
  /// In fr, this message translates to:
  /// **'Analyse des souvenirs'**
  String get souvenirAnalysisDialogTitle;

  /// No description provided for @souvenirAnalysisDialogContent.
  ///
  /// In fr, this message translates to:
  /// **'Chaque jour, votre premier souvenir est analysé par notre IA pour enrichir automatiquement votre autobiographie et affiner votre niveau de vie.\n\nLes membres VIP bénéficient de l\'analyse de TOUS leurs souvenirs, sans limite quotidienne.'**
  String get souvenirAnalysisDialogContent;

  /// No description provided for @understoodBtn.
  ///
  /// In fr, this message translates to:
  /// **'Compris'**
  String get understoodBtn;

  /// No description provided for @imageSelectionError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de la sélection d\'images :'**
  String get imageSelectionError;

  /// No description provided for @youAreNotConnected.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'êtes pas connecté.'**
  String get youAreNotConnected;

  /// No description provided for @interestingElementsExtracted.
  ///
  /// In fr, this message translates to:
  /// **'Éléments intéressants extraits pour aujourd\'hui !'**
  String get interestingElementsExtracted;

  /// No description provided for @dailyLimitExtractionVipPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Limite quotidienne atteinte pour l\'extraction d\'éléments. Devenez VIP pour un accès illimité !'**
  String get dailyLimitExtractionVipPrompt;

  /// No description provided for @souvenirSavedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Souvenir sauvegardé !'**
  String get souvenirSavedSuccess;

  /// No description provided for @whatHappenedLabel.
  ///
  /// In fr, this message translates to:
  /// **'Que s\'est-il passé ?'**
  String get whatHappenedLabel;

  /// No description provided for @describePreciousMomentHint.
  ///
  /// In fr, this message translates to:
  /// **'Décrivez ce moment précieux (tapez @ pour mentionner)...'**
  String get describePreciousMomentHint;

  /// No description provided for @dateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get dateLabel;

  /// No description provided for @qualityLabel.
  ///
  /// In fr, this message translates to:
  /// **'Qualité'**
  String get qualityLabel;

  /// No description provided for @intensityLabel.
  ///
  /// In fr, this message translates to:
  /// **'Intensité'**
  String get intensityLabel;

  /// No description provided for @savingProgress.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarde...'**
  String get savingProgress;

  /// No description provided for @saveSouvenirBtn.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarder le Souvenir'**
  String get saveSouvenirBtn;

  /// No description provided for @qualiteNostalgie.
  ///
  /// In fr, this message translates to:
  /// **'Nostalgie'**
  String get qualiteNostalgie;

  /// No description provided for @qualiteJamaisOublie.
  ///
  /// In fr, this message translates to:
  /// **'Jamais Oublié'**
  String get qualiteJamaisOublie;

  /// No description provided for @qualiteBonheur.
  ///
  /// In fr, this message translates to:
  /// **'Bonheur'**
  String get qualiteBonheur;

  /// No description provided for @souvenirPhotosLabel.
  ///
  /// In fr, this message translates to:
  /// **'Photos du souvenir'**
  String get souvenirPhotosLabel;

  /// No description provided for @noPhotoAdded.
  ///
  /// In fr, this message translates to:
  /// **'Aucune photo ajoutée.'**
  String get noPhotoAdded;

  /// No description provided for @colorStandard.
  ///
  /// In fr, this message translates to:
  /// **'Standard'**
  String get colorStandard;

  /// No description provided for @colorPremium.
  ///
  /// In fr, this message translates to:
  /// **'Premium'**
  String get colorPremium;

  /// No description provided for @vipBadge.
  ///
  /// In fr, this message translates to:
  /// **'(VIP)'**
  String get vipBadge;

  /// No description provided for @publicLabel.
  ///
  /// In fr, this message translates to:
  /// **'Public'**
  String get publicLabel;

  /// No description provided for @privateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Privé'**
  String get privateLabel;

  /// No description provided for @dictationInProgress.
  ///
  /// In fr, this message translates to:
  /// **'Dictée vocale en cours...'**
  String get dictationInProgress;

  /// No description provided for @videoBadge.
  ///
  /// In fr, this message translates to:
  /// **'VIDÉO'**
  String get videoBadge;

  /// No description provided for @dayLiveTitle.
  ///
  /// In fr, this message translates to:
  /// **'Journée en direct'**
  String get dayLiveTitle;

  /// No description provided for @editDayTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la journée'**
  String get editDayTitle;

  /// No description provided for @pleaseWriteSomething.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez écrire quelque chose'**
  String get pleaseWriteSomething;

  /// No description provided for @daySavedSuccessfully.
  ///
  /// In fr, this message translates to:
  /// **'Journée enregistrée avec succès'**
  String get daySavedSuccessfully;

  /// No description provided for @pleaseSelectAtLeastOneFriend.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez sélectionner au moins un ami'**
  String get pleaseSelectAtLeastOneFriend;

  /// No description provided for @timeCapsuleTitle.
  ///
  /// In fr, this message translates to:
  /// **'Capsule Temporelle'**
  String get timeCapsuleTitle;

  /// No description provided for @timeCapsuleSignInPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez vous connecter pour sceller une capsule.'**
  String get timeCapsuleSignInPrompt;

  /// No description provided for @timeCapsuleEmptyMessagePrompt.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez écrire un message pour votre futur vous.'**
  String get timeCapsuleEmptyMessagePrompt;

  /// No description provided for @timeCapsuleSealedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Capsule scellée avec succès !'**
  String get timeCapsuleSealedSuccess;

  /// No description provided for @timeCapsuleSealError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors du scellement :'**
  String get timeCapsuleSealError;

  /// No description provided for @timeCapsuleCardDescription.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez un message ou un souvenir pour votre futur vous. Il restera secret et scellé jusqu\'à la date choisie.'**
  String get timeCapsuleCardDescription;

  /// No description provided for @timeCapsuleMessageLabel.
  ///
  /// In fr, this message translates to:
  /// **'Votre message au futur'**
  String get timeCapsuleMessageLabel;

  /// No description provided for @timeCapsuleHint.
  ///
  /// In fr, this message translates to:
  /// **'Que veux-tu dire à ton futur toi ? Tes espoirs, tes doutes, tes joies...'**
  String get timeCapsuleHint;

  /// No description provided for @timeCapsuleOpeningDate.
  ///
  /// In fr, this message translates to:
  /// **'Date d\'ouverture'**
  String get timeCapsuleOpeningDate;

  /// No description provided for @timeCapsuleSealBtn.
  ///
  /// In fr, this message translates to:
  /// **'Sceller la Capsule'**
  String get timeCapsuleSealBtn;

  /// No description provided for @friendsManagementTitle.
  ///
  /// In fr, this message translates to:
  /// **'Gestion des amis'**
  String get friendsManagementTitle;

  /// No description provided for @tabSearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get tabSearch;

  /// No description provided for @tabRequests.
  ///
  /// In fr, this message translates to:
  /// **'Demandes'**
  String get tabRequests;

  /// No description provided for @tabFriends.
  ///
  /// In fr, this message translates to:
  /// **'Amis'**
  String get tabFriends;

  /// No description provided for @searchByUsernameHint.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher par pseudo'**
  String get searchByUsernameHint;

  /// No description provided for @foundInContactsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Retrouvés dans vos contacts'**
  String get foundInContactsTitle;

  /// No description provided for @peopleYouMayKnowTitle.
  ///
  /// In fr, this message translates to:
  /// **'Personnes que vous pourriez connaître'**
  String get peopleYouMayKnowTitle;

  /// No description provided for @inviteFriendsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Inviter des amis'**
  String get inviteFriendsTitle;

  /// No description provided for @noSuggestionsPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Aucune suggestion pour le moment. Essayez de rechercher un ami !'**
  String get noSuggestionsPrompt;

  /// No description provided for @contactsPermissionPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Autorisez l\'accès à vos contacts pour trouver vos amis plus facilement.'**
  String get contactsPermissionPrompt;

  /// No description provided for @openSettingsBtn.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir les paramètres'**
  String get openSettingsBtn;

  /// No description provided for @isOnDaytaliaLabel.
  ///
  /// In fr, this message translates to:
  /// **'est sur Daytalia'**
  String get isOnDaytaliaLabel;

  /// No description provided for @unnamedContactLabel.
  ///
  /// In fr, this message translates to:
  /// **'Contact sans nom'**
  String get unnamedContactLabel;

  /// No description provided for @unknownNumberLabel.
  ///
  /// In fr, this message translates to:
  /// **'Numéro inconnu'**
  String get unknownNumberLabel;

  /// No description provided for @inviteBtn.
  ///
  /// In fr, this message translates to:
  /// **'Inviter'**
  String get inviteBtn;

  /// No description provided for @addFriendBtn.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get addFriendBtn;

  /// No description provided for @noFriendRequestsLabel.
  ///
  /// In fr, this message translates to:
  /// **'Aucune demande d\'ami'**
  String get noFriendRequestsLabel;

  /// No description provided for @noFriendsYetLabel.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'avez pas encore d\'amis'**
  String get noFriendsYetLabel;

  /// No description provided for @deleteFriendDialogTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer un ami'**
  String get deleteFriendDialogTitle;

  /// No description provided for @deleteFriendConfirmMessage.
  ///
  /// In fr, this message translates to:
  /// **'Êtes-vous sûr de vouloir supprimer cet ami ?'**
  String get deleteFriendConfirmMessage;

  /// No description provided for @deleteFriendTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer cet ami'**
  String get deleteFriendTooltip;

  /// No description provided for @friendRequestAlreadySent.
  ///
  /// In fr, this message translates to:
  /// **'Demande d\'ami déjà envoyée'**
  String get friendRequestAlreadySent;

  /// No description provided for @userAlreadySentRequest.
  ///
  /// In fr, this message translates to:
  /// **'Cet utilisateur vous a déjà envoyé une demande.'**
  String get userAlreadySentRequest;

  /// No description provided for @alreadyFriendsMessage.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes déjà amis'**
  String get alreadyFriendsMessage;

  /// No description provided for @friendRequestSentMessage.
  ///
  /// In fr, this message translates to:
  /// **'Demande d\'ami envoyée'**
  String get friendRequestSentMessage;

  /// No description provided for @friendRequestSendError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de l\'envoi de la demande :'**
  String get friendRequestSendError;

  /// No description provided for @friendAddedMessage.
  ///
  /// In fr, this message translates to:
  /// **'Ami ajouté'**
  String get friendAddedMessage;

  /// No description provided for @requestDeclinedMessage.
  ///
  /// In fr, this message translates to:
  /// **'Demande refusée'**
  String get requestDeclinedMessage;

  /// No description provided for @friendRemovedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Ami supprimé de vos amis.'**
  String get friendRemovedSuccess;

  /// No description provided for @friendDeleteError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur lors de la suppression :'**
  String get friendDeleteError;

  /// No description provided for @cannotOpenSmsApp.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d\'ouvrir l\'application SMS.'**
  String get cannotOpenSmsApp;

  /// No description provided for @inviteErrorOccurred.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur est survenue lors de l\'invitation.'**
  String get inviteErrorOccurred;

  /// No description provided for @dailyLikeLimitReached.
  ///
  /// In fr, this message translates to:
  /// **'Limite quotidienne de 5 likes atteinte.'**
  String get dailyLikeLimitReached;

  /// No description provided for @likesBlockedSpam.
  ///
  /// In fr, this message translates to:
  /// **'Likes bloqués en raison du spam.'**
  String get likesBlockedSpam;

  /// No description provided for @spamWarningMessage.
  ///
  /// In fr, this message translates to:
  /// **'Avertissement de spam. Veuillez cliquer sur le cœur.'**
  String get spamWarningMessage;

  /// No description provided for @peopleWhoLikedProfile.
  ///
  /// In fr, this message translates to:
  /// **'Personnes qui ont aimé ce profil'**
  String get peopleWhoLikedProfile;

  /// No description provided for @noOneLikedYet.
  ///
  /// In fr, this message translates to:
  /// **'Personne n\'a encore aimé ce profil.'**
  String get noOneLikedYet;

  /// No description provided for @qualityOfLifeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Niveau de Vie'**
  String get qualityOfLifeLabel;

  /// No description provided for @loyaltyModeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Mode Fidélité'**
  String get loyaltyModeLabel;

  /// No description provided for @autobiographyIsPrivate.
  ///
  /// In fr, this message translates to:
  /// **'L\'autobiographie de cet utilisateur est privée.'**
  String get autobiographyIsPrivate;

  /// No description provided for @hideAutobiographyBtn.
  ///
  /// In fr, this message translates to:
  /// **'Masquer l\'Autobiographie'**
  String get hideAutobiographyBtn;

  /// No description provided for @viewAutobiographyBtn.
  ///
  /// In fr, this message translates to:
  /// **'Voir l\'Autobiographie'**
  String get viewAutobiographyBtn;

  /// No description provided for @autobiographyNoChapters.
  ///
  /// In fr, this message translates to:
  /// **'Cette autobiographie n\'a pas encore de chapitres.'**
  String get autobiographyNoChapters;

  /// No description provided for @chapterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Chapitre'**
  String get chapterTitle;

  /// No description provided for @todayJourneeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Journée d\'aujourd\'hui'**
  String get todayJourneeTitle;

  /// No description provided for @noJourneePublishedToday.
  ///
  /// In fr, this message translates to:
  /// **'Aucune journée publiée aujourd\'hui.'**
  String get noJourneePublishedToday;

  /// No description provided for @reportUserMenu.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get reportUserMenu;

  /// No description provided for @removeFriendMenu.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer l\'ami'**
  String get removeFriendMenu;

  /// No description provided for @blockUserMenu.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer'**
  String get blockUserMenu;

  /// No description provided for @reportUserDialogTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler l\'utilisateur'**
  String get reportUserDialogTitle;

  /// No description provided for @reportedToModeration.
  ///
  /// In fr, this message translates to:
  /// **'Profil signalé à la modération.'**
  String get reportedToModeration;

  /// No description provided for @blockUserDialogTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer cet utilisateur ?'**
  String get blockUserDialogTitle;

  /// No description provided for @blockUserDialogContent.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne verrez plus les publications de cet utilisateur, et il ne pourra plus interagir avec votre profil.'**
  String get blockUserDialogContent;

  /// No description provided for @userBlockedMessage.
  ///
  /// In fr, this message translates to:
  /// **'Cet utilisateur a été bloqué.'**
  String get userBlockedMessage;

  /// No description provided for @removeFriendDialogTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer cet ami ?'**
  String get removeFriendDialogTitle;

  /// No description provided for @removeFriendDialogContent.
  ///
  /// In fr, this message translates to:
  /// **'Cet utilisateur ne fera plus partie de votre liste d\'amis.'**
  String get removeFriendDialogContent;

  /// No description provided for @friendRemovedMessage.
  ///
  /// In fr, this message translates to:
  /// **'Ami retiré de vos amis.'**
  String get friendRemovedMessage;

  /// No description provided for @selectItemToPin.
  ///
  /// In fr, this message translates to:
  /// **'Sélectionnez un élément à épingler'**
  String get selectItemToPin;

  /// No description provided for @nothingToPinForDate.
  ///
  /// In fr, this message translates to:
  /// **'Il n\'y a rien à épingler pour cette date.'**
  String get nothingToPinForDate;

  /// No description provided for @analyzeMonthWithIa.
  ///
  /// In fr, this message translates to:
  /// **'Analyse IA du mois'**
  String get analyzeMonthWithIa;

  /// No description provided for @aiAnalysisInProgress.
  ///
  /// In fr, this message translates to:
  /// **'Analyse IA en cours...'**
  String get aiAnalysisInProgress;

  /// No description provided for @noDataToAnalyzeMonth.
  ///
  /// In fr, this message translates to:
  /// **'Aucune donnée à analyser pour ce mois.'**
  String get noDataToAnalyzeMonth;

  /// No description provided for @memoriesForDate.
  ///
  /// In fr, this message translates to:
  /// **'Souvenirs du'**
  String get memoriesForDate;

  /// No description provided for @noMemoriesForDate.
  ///
  /// In fr, this message translates to:
  /// **'Aucun souvenir pour cette date'**
  String get noMemoriesForDate;

  /// No description provided for @similarJourneesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Journées similaires'**
  String get similarJourneesTitle;

  /// No description provided for @searchSimilarJourneesBtn.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher des journées similaires'**
  String get searchSimilarJourneesBtn;

  /// No description provided for @updateSimilarJourneesBtn.
  ///
  /// In fr, this message translates to:
  /// **'Mettre à jour'**
  String get updateSimilarJourneesBtn;

  /// No description provided for @alreadyModifiedTodayMessage.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà modifié cet élément aujourd\'hui.'**
  String get alreadyModifiedTodayMessage;

  /// No description provided for @memoryDeletedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Mémoire supprimée avec succès'**
  String get memoryDeletedSuccess;

  /// No description provided for @myAutobiographyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mon Autobiographie'**
  String get myAutobiographyTitle;

  /// No description provided for @exportAutobiographyTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Exporter (PDF / Word)'**
  String get exportAutobiographyTooltip;

  /// No description provided for @viewChaptersTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Voir les chapitres'**
  String get viewChaptersTooltip;

  /// No description provided for @viewThemesTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Voir les thèmes'**
  String get viewThemesTooltip;

  /// No description provided for @visibilityLabel.
  ///
  /// In fr, this message translates to:
  /// **'Visibilité :'**
  String get visibilityLabel;

  /// No description provided for @themeTreeEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun thème biographique'**
  String get themeTreeEmptyTitle;

  /// No description provided for @themeTreeEmptySubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Écris des journées pour que l\'IA crée automatiquement ton arborescence.'**
  String get themeTreeEmptySubtitle;

  /// No description provided for @editManuallyTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Éditer manuellement'**
  String get editManuallyTooltip;

  /// No description provided for @saveChapterTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarder'**
  String get saveChapterTooltip;

  /// No description provided for @readFullScreenTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Lire en plein écran'**
  String get readFullScreenTooltip;

  /// No description provided for @readingModeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mode Lecture'**
  String get readingModeTitle;

  /// No description provided for @exportAutobiographyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Exporter mon autobiographie'**
  String get exportAutobiographyTitle;

  /// No description provided for @exportPdfOption.
  ///
  /// In fr, this message translates to:
  /// **'Format PDF (Imprimable / Livre)'**
  String get exportPdfOption;

  /// No description provided for @exportDocxOption.
  ///
  /// In fr, this message translates to:
  /// **'Format Microsoft Word (.docx)'**
  String get exportDocxOption;

  /// No description provided for @noChaptersToExport.
  ///
  /// In fr, this message translates to:
  /// **'Aucun chapitre rédigé à exporter.'**
  String get noChaptersToExport;

  /// No description provided for @allThemesRadio.
  ///
  /// In fr, this message translates to:
  /// **'Tous les thèmes'**
  String get allThemesRadio;

  /// No description provided for @allThemesSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Utilise l\'ensemble des récits'**
  String get allThemesSubtitle;

  /// No description provided for @specificThemesRadio.
  ///
  /// In fr, this message translates to:
  /// **'Thèmes spécifiques'**
  String get specificThemesRadio;

  /// No description provided for @specificThemesSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Cochez les thèmes à inclure'**
  String get specificThemesSubtitle;

  /// No description provided for @customInstructionRadio.
  ///
  /// In fr, this message translates to:
  /// **'Instruction libre / personnalisée'**
  String get customInstructionRadio;

  /// No description provided for @customInstructionSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Sélection intelligente par IA'**
  String get customInstructionSubtitle;

  /// No description provided for @customInstructionHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex: Insiste sur mes années d\'études...'**
  String get customInstructionHint;

  /// No description provided for @rewriteSelectionBtn.
  ///
  /// In fr, this message translates to:
  /// **'Réécrire sélection'**
  String get rewriteSelectionBtn;

  /// No description provided for @completeChapterBtn.
  ///
  /// In fr, this message translates to:
  /// **'Compléter'**
  String get completeChapterBtn;

  /// No description provided for @generateChapterBtn.
  ///
  /// In fr, this message translates to:
  /// **'Générer'**
  String get generateChapterBtn;

  /// No description provided for @regenerateChapterBtn.
  ///
  /// In fr, this message translates to:
  /// **'Régénérer'**
  String get regenerateChapterBtn;

  /// No description provided for @chapterGeneratedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Chapitre rédigé avec succès !'**
  String get chapterGeneratedSuccess;

  /// No description provided for @insertImageAtCursor.
  ///
  /// In fr, this message translates to:
  /// **'Insérer une image au curseur'**
  String get insertImageAtCursor;

  /// No description provided for @noPhotosFoundInPosts.
  ///
  /// In fr, this message translates to:
  /// **'Aucune photo trouvée dans vos publications.'**
  String get noPhotosFoundInPosts;

  /// No description provided for @noResultsFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucun résultat'**
  String get noResultsFound;

  /// No description provided for @modifyBtn.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get modifyBtn;

  /// No description provided for @deleteBtn.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get deleteBtn;

  /// No description provided for @publicPost.
  ///
  /// In fr, this message translates to:
  /// **'Public'**
  String get publicPost;

  /// No description provided for @privatePost.
  ///
  /// In fr, this message translates to:
  /// **'Privé'**
  String get privatePost;

  /// No description provided for @myCountry.
  ///
  /// In fr, this message translates to:
  /// **'Mon pays'**
  String get myCountry;

  /// No description provided for @allCountries.
  ///
  /// In fr, this message translates to:
  /// **'Tous les pays'**
  String get allCountries;

  /// No description provided for @disableFilter.
  ///
  /// In fr, this message translates to:
  /// **'Désactiver le filtre'**
  String get disableFilter;

  /// No description provided for @recommendationsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Recommandations'**
  String get recommendationsTitle;

  /// No description provided for @loyaltyOn.
  ///
  /// In fr, this message translates to:
  /// **'Fidélité Activée'**
  String get loyaltyOn;

  /// No description provided for @loyaltyOff.
  ///
  /// In fr, this message translates to:
  /// **'Fidélité Désactivée'**
  String get loyaltyOff;

  /// No description provided for @aiOn.
  ///
  /// In fr, this message translates to:
  /// **'IA Activée'**
  String get aiOn;

  /// No description provided for @aiOff.
  ///
  /// In fr, this message translates to:
  /// **'IA Désactivée'**
  String get aiOff;

  /// No description provided for @availableInDays.
  ///
  /// In fr, this message translates to:
  /// **'Disponible dans quelques jours'**
  String get availableInDays;

  /// No description provided for @updateAnalysis.
  ///
  /// In fr, this message translates to:
  /// **'Mettre à jour l\'analyse'**
  String get updateAnalysis;

  /// No description provided for @allElementsAnalyzed.
  ///
  /// In fr, this message translates to:
  /// **'Tous les éléments de ce mois ont déjà été analysés.'**
  String get allElementsAnalyzed;

  /// No description provided for @timeOrder.
  ///
  /// In fr, this message translates to:
  /// **'Ordre temporel'**
  String get timeOrder;

  /// No description provided for @typeAndEmotion.
  ///
  /// In fr, this message translates to:
  /// **'Type & Émotion'**
  String get typeAndEmotion;

  /// No description provided for @statusAndRating.
  ///
  /// In fr, this message translates to:
  /// **'Statut & Note'**
  String get statusAndRating;

  /// No description provided for @allFilter.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get allFilter;

  /// No description provided for @ratingAbove80.
  ///
  /// In fr, this message translates to:
  /// **'Note ≥ 80%'**
  String get ratingAbove80;

  /// No description provided for @rating50to80.
  ///
  /// In fr, this message translates to:
  /// **'Note 50-79%'**
  String get rating50to80;

  /// No description provided for @withEmoji.
  ///
  /// In fr, this message translates to:
  /// **'Avec émoji'**
  String get withEmoji;

  /// No description provided for @anonymousUser.
  ///
  /// In fr, this message translates to:
  /// **'Anonyme'**
  String get anonymousUser;

  /// No description provided for @meUser.
  ///
  /// In fr, this message translates to:
  /// **'Moi'**
  String get meUser;

  /// No description provided for @onboardingTutorialMenu.
  ///
  /// In fr, this message translates to:
  /// **'Tutoriel de bienvenue'**
  String get onboardingTutorialMenu;

  /// No description provided for @feelingFilter.
  ///
  /// In fr, this message translates to:
  /// **'Ressenti'**
  String get feelingFilter;

  /// No description provided for @dayQualityFilter.
  ///
  /// In fr, this message translates to:
  /// **'Qualité de la journée'**
  String get dayQualityFilter;

  /// No description provided for @relookAppHere.
  ///
  /// In fr, this message translates to:
  /// **'Relookez votre application ici'**
  String get relookAppHere;

  /// No description provided for @notifFriendsPosts.
  ///
  /// In fr, this message translates to:
  /// **'Publications des amis'**
  String get notifFriendsPosts;

  /// No description provided for @notifFriendRequests.
  ///
  /// In fr, this message translates to:
  /// **'Demandes d\'amis'**
  String get notifFriendRequests;

  /// No description provided for @notifCommentsOnPosts.
  ///
  /// In fr, this message translates to:
  /// **'Commentaires sur mes posts'**
  String get notifCommentsOnPosts;

  /// No description provided for @notifMentionsTags.
  ///
  /// In fr, this message translates to:
  /// **'Mentions et identifications'**
  String get notifMentionsTags;

  /// No description provided for @notifDailyReminders.
  ///
  /// In fr, this message translates to:
  /// **'Rappels quotidiens'**
  String get notifDailyReminders;

  /// No description provided for @publicProfileBackground.
  ///
  /// In fr, this message translates to:
  /// **'Fond du profil public'**
  String get publicProfileBackground;

  /// No description provided for @enableBlurOnCards.
  ///
  /// In fr, this message translates to:
  /// **'Activer le flou sur les cartes'**
  String get enableBlurOnCards;

  /// No description provided for @cardDesign.
  ///
  /// In fr, this message translates to:
  /// **'Design des cartes'**
  String get cardDesign;

  /// No description provided for @cardColorLabel.
  ///
  /// In fr, this message translates to:
  /// **'Couleur des cartes'**
  String get cardColorLabel;

  /// No description provided for @forceGlobalColors.
  ///
  /// In fr, this message translates to:
  /// **'Forcer les couleurs globales'**
  String get forceGlobalColors;

  /// No description provided for @animationSpeed.
  ///
  /// In fr, this message translates to:
  /// **'Vitesse des animations'**
  String get animationSpeed;

  /// No description provided for @cardSize.
  ///
  /// In fr, this message translates to:
  /// **'Taille des cartes'**
  String get cardSize;

  /// No description provided for @blueDefault.
  ///
  /// In fr, this message translates to:
  /// **'Bleu (défaut)'**
  String get blueDefault;

  /// No description provided for @upgradeToVip.
  ///
  /// In fr, this message translates to:
  /// **'Passer à Daytalia VIP'**
  String get upgradeToVip;

  /// No description provided for @vipBenefitsIncluded.
  ///
  /// In fr, this message translates to:
  /// **'Tous les avantages inclus'**
  String get vipBenefitsIncluded;

  /// No description provided for @photoUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Photo mise à jour'**
  String get photoUpdated;

  /// No description provided for @bioUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Biographie mise à jour'**
  String get bioUpdated;

  /// No description provided for @pinnedItemsUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Éléments épinglés mis à jour'**
  String get pinnedItemsUpdated;

  /// No description provided for @newDay.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau jour'**
  String get newDay;

  /// No description provided for @editDay.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la journée'**
  String get editDay;

  /// No description provided for @repostDay.
  ///
  /// In fr, this message translates to:
  /// **'Republier la journée'**
  String get repostDay;

  /// No description provided for @manageMasking.
  ///
  /// In fr, this message translates to:
  /// **'Gérer les masquages'**
  String get manageMasking;

  /// No description provided for @writeDayHerePlaceholder.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez votre journée ici...'**
  String get writeDayHerePlaceholder;

  /// No description provided for @writeToConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Tapez pour confirmer'**
  String get writeToConfirm;

  /// No description provided for @minWordsRequired.
  ///
  /// In fr, this message translates to:
  /// **'Mots minimum requis'**
  String get minWordsRequired;

  /// No description provided for @chapterAiDialogTitle.
  ///
  /// In fr, this message translates to:
  /// **'Génération de chapitre par IA'**
  String get chapterAiDialogTitle;

  /// No description provided for @cooldownInProgress.
  ///
  /// In fr, this message translates to:
  /// **'Période d\'attente en cours'**
  String get cooldownInProgress;

  /// No description provided for @cooldownExplanation.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez patienter avant une nouvelle génération.'**
  String get cooldownExplanation;

  /// No description provided for @diffDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Supprimé'**
  String get diffDeleted;

  /// No description provided for @diffAdded.
  ///
  /// In fr, this message translates to:
  /// **'Ajouté'**
  String get diffAdded;

  /// No description provided for @diffAccept.
  ///
  /// In fr, this message translates to:
  /// **'Accepter'**
  String get diffAccept;

  /// No description provided for @diffReject.
  ///
  /// In fr, this message translates to:
  /// **'Rejeter'**
  String get diffReject;

  /// No description provided for @diffAcceptedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Modifications appliquées avec succès !'**
  String get diffAcceptedSuccess;

  /// No description provided for @pinnedDaysTitle.
  ///
  /// In fr, this message translates to:
  /// **'Journées épinglées'**
  String get pinnedDaysTitle;

  /// No description provided for @pinnedMemoriesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Souvenirs épinglés'**
  String get pinnedMemoriesTitle;

  /// No description provided for @friendsStat.
  ///
  /// In fr, this message translates to:
  /// **'Amis'**
  String get friendsStat;

  /// No description provided for @mutualFriendsStat.
  ///
  /// In fr, this message translates to:
  /// **'Amis communs'**
  String get mutualFriendsStat;

  /// No description provided for @whatDoYouWantToAdd.
  ///
  /// In fr, this message translates to:
  /// **'Que souhaitez-vous ajouter ?'**
  String get whatDoYouWantToAdd;

  /// No description provided for @tellMyDay.
  ///
  /// In fr, this message translates to:
  /// **'Raconter ma journée'**
  String get tellMyDay;

  /// No description provided for @tellAMemory.
  ///
  /// In fr, this message translates to:
  /// **'Raconter un souvenir'**
  String get tellAMemory;

  /// No description provided for @liveDay.
  ///
  /// In fr, this message translates to:
  /// **'Journée en direct'**
  String get liveDay;

  /// No description provided for @timeCapsuleAddOption.
  ///
  /// In fr, this message translates to:
  /// **'Capsule temporelle'**
  String get timeCapsuleAddOption;

  /// No description provided for @accountPendingValidation.
  ///
  /// In fr, this message translates to:
  /// **'Compte en attente de validation'**
  String get accountPendingValidation;

  /// No description provided for @checkValidation.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier la validation'**
  String get checkValidation;

  /// No description provided for @changePassword.
  ///
  /// In fr, this message translates to:
  /// **'Changer de mot de passe'**
  String get changePassword;

  /// No description provided for @newPassword.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau mot de passe'**
  String get newPassword;

  /// No description provided for @changeUsername.
  ///
  /// In fr, this message translates to:
  /// **'Changer de nom d\'utilisateur (1 fois par mois)'**
  String get changeUsername;

  /// No description provided for @newUsername.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau pseudo'**
  String get newUsername;

  /// No description provided for @associatedEmail.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail associée'**
  String get associatedEmail;

  /// No description provided for @emailVerified.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiée'**
  String get emailVerified;

  /// No description provided for @emailNotVerified.
  ///
  /// In fr, this message translates to:
  /// **'Non vérifiée'**
  String get emailNotVerified;

  /// No description provided for @sendCode.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le code'**
  String get sendCode;

  /// No description provided for @loginWithEmail.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter par e-mail'**
  String get loginWithEmail;

  /// No description provided for @loginWithPhone.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter avec un numéro'**
  String get loginWithPhone;

  /// No description provided for @enterVerificationCode.
  ///
  /// In fr, this message translates to:
  /// **'Entrez le code de vérification'**
  String get enterVerificationCode;

  /// No description provided for @rateAppTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous aimez Daytalia ?'**
  String get rateAppTitle;

  /// No description provided for @rateAppMessage.
  ///
  /// In fr, this message translates to:
  /// **'Votre avis compte énormément ! Notez l\'application sur Google Play pour nous soutenir.'**
  String get rateAppMessage;

  /// No description provided for @rateAppLater.
  ///
  /// In fr, this message translates to:
  /// **'Noter plus tard'**
  String get rateAppLater;

  /// No description provided for @rateAppNever.
  ///
  /// In fr, this message translates to:
  /// **'Ne plus voir'**
  String get rateAppNever;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mise à jour disponible'**
  String get updateAvailableTitle;

  /// No description provided for @updateAvailableMessage.
  ///
  /// In fr, this message translates to:
  /// **'Une nouvelle version ({version}) de Daytalia est disponible avec des nouveautés et corrections !'**
  String updateAvailableMessage(String version);

  /// No description provided for @laterBtn.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get laterBtn;

  /// No description provided for @updateBtn.
  ///
  /// In fr, this message translates to:
  /// **'Mettre à jour'**
  String get updateBtn;

  /// No description provided for @maintenanceDefaultMessage.
  ///
  /// In fr, this message translates to:
  /// **'Daytalia est actuellement en maintenance pour améliorer votre expérience. Merci de patienter.'**
  String get maintenanceDefaultMessage;

  /// No description provided for @forceUpdateDefaultMessage.
  ///
  /// In fr, this message translates to:
  /// **'Une nouvelle version de Daytalia est disponible ! Vous devez mettre à jour l\'application pour continuer.'**
  String get forceUpdateDefaultMessage;

  /// No description provided for @latestVersionLabel.
  ///
  /// In fr, this message translates to:
  /// **'Dernière version'**
  String get latestVersionLabel;

  /// No description provided for @maintenanceInProgressTitle.
  ///
  /// In fr, this message translates to:
  /// **'Maintenance en cours'**
  String get maintenanceInProgressTitle;

  /// No description provided for @updateRequiredTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mise à jour requise'**
  String get updateRequiredTitle;

  /// No description provided for @minVersionRequired.
  ///
  /// In fr, this message translates to:
  /// **'Version minimale requise : {version}'**
  String minVersionRequired(String version);

  /// No description provided for @updateNowBtn.
  ///
  /// In fr, this message translates to:
  /// **'Mettre à jour maintenant'**
  String get updateNowBtn;

  /// No description provided for @startupErrorTitle.
  ///
  /// In fr, this message translates to:
  /// **'Daytalia n’a pas pu démarrer'**
  String get startupErrorTitle;

  /// No description provided for @startupErrorMessage.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur est survenue pendant l’initialisation. Vérifiez la configuration et les permissions du projet.'**
  String get startupErrorMessage;

  /// No description provided for @profileLoadError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger votre profil. Vérifiez votre connexion.'**
  String get profileLoadError;

  /// No description provided for @timeCapsuleSealedUntil.
  ///
  /// In fr, this message translates to:
  /// **'Capsule scellée jusqu\'au {date} !'**
  String timeCapsuleSealedUntil(String date);

  /// No description provided for @timeCapsuleMessageFromPast.
  ///
  /// In fr, this message translates to:
  /// **'Message du passé'**
  String get timeCapsuleMessageFromPast;

  /// No description provided for @timeCapsuleWrittenAndUnlock.
  ///
  /// In fr, this message translates to:
  /// **'Écrit le {createdDate} • Prévue pour le {unlockDate}'**
  String timeCapsuleWrittenAndUnlock(String createdDate, String unlockDate);

  /// No description provided for @timeCapsuleDeleteTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la capsule ?'**
  String get timeCapsuleDeleteTitle;

  /// No description provided for @timeCapsuleDeleteConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Cette action est irréversible.'**
  String get timeCapsuleDeleteConfirm;

  /// No description provided for @timeCapsuleEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune capsule temporelle'**
  String get timeCapsuleEmptyTitle;

  /// No description provided for @timeCapsuleEmptyDesc.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez un message secret pour votre futur vous. Il restera verrouillé jusqu\'à la date que vous aurez choisie !'**
  String get timeCapsuleEmptyDesc;

  /// No description provided for @timeCapsuleSealFirstBtn.
  ///
  /// In fr, this message translates to:
  /// **'Sceller ma première capsule'**
  String get timeCapsuleSealFirstBtn;

  /// No description provided for @timeCapsuleOpened.
  ///
  /// In fr, this message translates to:
  /// **'Capsule ouverte'**
  String get timeCapsuleOpened;

  /// No description provided for @timeCapsuleReadyToOpen.
  ///
  /// In fr, this message translates to:
  /// **'Prête à être ouverte !'**
  String get timeCapsuleReadyToOpen;

  /// No description provided for @timeCapsuleOpensInDays.
  ///
  /// In fr, this message translates to:
  /// **'S\'ouvre dans {days} jour(s)'**
  String timeCapsuleOpensInDays(String days);

  /// No description provided for @timeCapsuleOpeningDateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Date d\'ouverture : {date}'**
  String timeCapsuleOpeningDateLabel(String date);

  /// No description provided for @timeCapsuleRereadBtn.
  ///
  /// In fr, this message translates to:
  /// **'Relire'**
  String get timeCapsuleRereadBtn;

  /// No description provided for @timeCapsuleOpenBtn.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir'**
  String get timeCapsuleOpenBtn;

  /// No description provided for @souvenirLabel.
  ///
  /// In fr, this message translates to:
  /// **'Souvenir'**
  String get souvenirLabel;

  /// No description provided for @qolStatusExcellent.
  ///
  /// In fr, this message translates to:
  /// **'Excellente'**
  String get qolStatusExcellent;

  /// No description provided for @qolStatusGood.
  ///
  /// In fr, this message translates to:
  /// **'Bonne'**
  String get qolStatusGood;

  /// No description provided for @qolStatusNormal.
  ///
  /// In fr, this message translates to:
  /// **'Normale'**
  String get qolStatusNormal;

  /// No description provided for @qolStatusDifficult.
  ///
  /// In fr, this message translates to:
  /// **'Difficile'**
  String get qolStatusDifficult;

  /// No description provided for @qolStatusVeryDifficult.
  ///
  /// In fr, this message translates to:
  /// **'Très difficile'**
  String get qolStatusVeryDifficult;

  /// No description provided for @enter6DigitEmailCode.
  ///
  /// In fr, this message translates to:
  /// **'Entrez le code à 6 chiffres reçu par mail.'**
  String get enter6DigitEmailCode;

  /// No description provided for @pleaseEnterEmailCode.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer le code reçu par e-mail.'**
  String get pleaseEnterEmailCode;

  /// No description provided for @phoneUpdatedWelcome.
  ///
  /// In fr, this message translates to:
  /// **'Numéro mis à jour avec succès ! Bienvenue.'**
  String get phoneUpdatedWelcome;

  /// No description provided for @accountSecurityTitle.
  ///
  /// In fr, this message translates to:
  /// **'Sécurité du compte'**
  String get accountSecurityTitle;

  /// No description provided for @writeToSupportBtn.
  ///
  /// In fr, this message translates to:
  /// **'Écrire au support'**
  String get writeToSupportBtn;

  /// No description provided for @enterEmailForLoginCode.
  ///
  /// In fr, this message translates to:
  /// **'Entrez l\'adresse e-mail associée à votre compte pour recevoir un code de connexion.'**
  String get enterEmailForLoginCode;

  /// No description provided for @emailAddressLabel.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail'**
  String get emailAddressLabel;

  /// No description provided for @codeReceivedByEmailTitle.
  ///
  /// In fr, this message translates to:
  /// **'Code reçu par e-mail'**
  String get codeReceivedByEmailTitle;

  /// No description provided for @enter6DigitCodeSentTo.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez saisir le code à 6 chiffres envoyé à {email}'**
  String enter6DigitCodeSentTo(String email);

  /// No description provided for @identityVerificationTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vérification d\'identité'**
  String get identityVerificationTitle;

  /// No description provided for @confirmSignupInfoToTransfer.
  ///
  /// In fr, this message translates to:
  /// **'Pour transférer votre compte vers votre nouveau numéro ({phone}), confirmez vos informations d\'inscription.'**
  String confirmSignupInfoToTransfer(String phone);

  /// No description provided for @fullNameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nom et Prénom'**
  String get fullNameLabel;

  /// No description provided for @pleaseEnterFullName.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer votre nom et prénom'**
  String get pleaseEnterFullName;

  /// No description provided for @usernamePseudoLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nom d\'utilisateur (Pseudo)'**
  String get usernamePseudoLabel;

  /// No description provided for @pleaseEnterUsername.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer votre pseudo'**
  String get pleaseEnterUsername;

  /// No description provided for @birthDateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Date de naissance'**
  String get birthDateLabel;

  /// No description provided for @pleaseChooseBirthDate.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez choisir votre date de naissance'**
  String get pleaseChooseBirthDate;

  /// No description provided for @codeSentToEmail.
  ///
  /// In fr, this message translates to:
  /// **'Code envoyé à {email}'**
  String codeSentToEmail(String email);

  /// No description provided for @sixDigitCodeHint.
  ///
  /// In fr, this message translates to:
  /// **'Code à 6 chiffres'**
  String get sixDigitCodeHint;

  /// No description provided for @sixDigitCodeRequired.
  ///
  /// In fr, this message translates to:
  /// **'Code à 6 chiffres requis'**
  String get sixDigitCodeRequired;

  /// No description provided for @deviceFingerprintCheckInProgress.
  ///
  /// In fr, this message translates to:
  /// **'Vérification de sécurité par empreinte d\'appareil en cours.'**
  String get deviceFingerprintCheckInProgress;

  /// No description provided for @validatePhoneChangeBtn.
  ///
  /// In fr, this message translates to:
  /// **'Valider le changement de numéro'**
  String get validatePhoneChangeBtn;

  /// No description provided for @unlimitedAnalysis.
  ///
  /// In fr, this message translates to:
  /// **'Analyse illimitée'**
  String get unlimitedAnalysis;

  /// No description provided for @republishedFrom.
  ///
  /// In fr, this message translates to:
  /// **'Republié de {name}'**
  String republishedFrom(String name);

  /// No description provided for @elementsExtraction.
  ///
  /// In fr, this message translates to:
  /// **'Extraction d\'éléments'**
  String get elementsExtraction;

  /// No description provided for @republishSouvenirTitle.
  ///
  /// In fr, this message translates to:
  /// **'Republier un Souvenir'**
  String get republishSouvenirTitle;

  /// No description provided for @writeSouvenirTitle.
  ///
  /// In fr, this message translates to:
  /// **'Écrire un Souvenir'**
  String get writeSouvenirTitle;

  /// No description provided for @editSouvenirTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le Souvenir'**
  String get editSouvenirTitle;

  /// No description provided for @pleaseDescribeSouvenir.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez décrire votre souvenir.'**
  String get pleaseDescribeSouvenir;

  /// No description provided for @noPhotosAdded.
  ///
  /// In fr, this message translates to:
  /// **'Aucune photo ajoutée.'**
  String get noPhotosAdded;

  /// No description provided for @journeeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Journée'**
  String get journeeLabel;

  /// No description provided for @emotionRelaxed.
  ///
  /// In fr, this message translates to:
  /// **'Détendu'**
  String get emotionRelaxed;

  /// No description provided for @emotionTired.
  ///
  /// In fr, this message translates to:
  /// **'Fatigué'**
  String get emotionTired;

  /// No description provided for @emotionAngry.
  ///
  /// In fr, this message translates to:
  /// **'Fâché'**
  String get emotionAngry;

  /// No description provided for @emotionHappy.
  ///
  /// In fr, this message translates to:
  /// **'Content'**
  String get emotionHappy;

  /// No description provided for @emotionJoyful.
  ///
  /// In fr, this message translates to:
  /// **'Heureux'**
  String get emotionJoyful;

  /// No description provided for @emotionNeutral.
  ///
  /// In fr, this message translates to:
  /// **'Neutre'**
  String get emotionNeutral;

  /// No description provided for @emotionCool.
  ///
  /// In fr, this message translates to:
  /// **'Cool'**
  String get emotionCool;

  /// No description provided for @emotionSad.
  ///
  /// In fr, this message translates to:
  /// **'Triste'**
  String get emotionSad;

  /// No description provided for @emotionSurprised.
  ///
  /// In fr, this message translates to:
  /// **'Surpris'**
  String get emotionSurprised;

  /// No description provided for @emotionWow.
  ///
  /// In fr, this message translates to:
  /// **'Wow'**
  String get emotionWow;

  /// No description provided for @emotionFestive.
  ///
  /// In fr, this message translates to:
  /// **'Festif'**
  String get emotionFestive;

  /// No description provided for @emotionMeh.
  ///
  /// In fr, this message translates to:
  /// **'Mou'**
  String get emotionMeh;

  /// No description provided for @unlimitedAutobiography.
  ///
  /// In fr, this message translates to:
  /// **'Autobiographie illimitée'**
  String get unlimitedAutobiography;

  /// No description provided for @fromMyPostsOption.
  ///
  /// In fr, this message translates to:
  /// **'Depuis mes publications (souvenirs/journées)'**
  String get fromMyPostsOption;

  /// No description provided for @subthemesCount.
  ///
  /// In fr, this message translates to:
  /// **'{count} sous-thème(s)'**
  String subthemesCount(String count);

  /// No description provided for @chapterSavedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Chapitre {num} sauvegardé !'**
  String chapterSavedSuccess(String num);

  /// No description provided for @generatingInProgress.
  ///
  /// In fr, this message translates to:
  /// **'Génération en cours…'**
  String get generatingInProgress;

  /// No description provided for @completingInProgress.
  ///
  /// In fr, this message translates to:
  /// **'Complétion en cours…'**
  String get completingInProgress;

  /// No description provided for @rewritingInProgress.
  ///
  /// In fr, this message translates to:
  /// **'Réécriture en cours…'**
  String get rewritingInProgress;

  /// No description provided for @chapterNotGeneratedYet.
  ///
  /// In fr, this message translates to:
  /// **'Ce chapitre n\'a pas encore été généré.'**
  String get chapterNotGeneratedYet;

  /// No description provided for @selectionPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Sélection : \"{text}\"'**
  String selectionPrefix(String text);

  /// No description provided for @manageAiBtn.
  ///
  /// In fr, this message translates to:
  /// **'Gérer / IA'**
  String get manageAiBtn;

  /// No description provided for @editYourChapterHint.
  ///
  /// In fr, this message translates to:
  /// **'Éditez votre chapitre…'**
  String get editYourChapterHint;

  /// No description provided for @customInstructionOptional.
  ///
  /// In fr, this message translates to:
  /// **'Instruction personnalisée (optionnel)'**
  String get customInstructionOptional;

  /// No description provided for @addContentBeforeGenerating.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez d\'abord des journées ou souvenirs (ou une consigne) avant de générer ce chapitre.'**
  String get addContentBeforeGenerating;

  /// No description provided for @aiEmptyResponse.
  ///
  /// In fr, this message translates to:
  /// **'La réponse générée par l\'IA est vide.'**
  String get aiEmptyResponse;

  /// No description provided for @vipFeatureRequiredDesc.
  ///
  /// In fr, this message translates to:
  /// **'La fonctionnalité \'{feature}\' est réservée aux membres VIP. Passez à la version premium pour en profiter !'**
  String vipFeatureRequiredDesc(String feature);

  /// No description provided for @myJourneesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes Journées'**
  String get myJourneesTitle;

  /// No description provided for @postTodayToAppearGlobal.
  ///
  /// In fr, this message translates to:
  /// **'Postez votre journée d\'aujourd\'hui pour qu\'elle apparaisse dans le fil mondial.'**
  String get postTodayToAppearGlobal;

  /// No description provided for @confirmDayForSimilar.
  ///
  /// In fr, this message translates to:
  /// **'Confirmez votre journée d\'abord pour activer la recherche de similaires.'**
  String get confirmDayForSimilar;

  /// No description provided for @userNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateur non trouvé.'**
  String get userNotFound;

  /// No description provided for @userProfileNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Profil utilisateur non trouvé.'**
  String get userProfileNotFound;

  /// No description provided for @unableToGenerateFullAnalysis.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de générer une analyse complète.'**
  String get unableToGenerateFullAnalysis;

  /// No description provided for @aiConnectionError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur de connexion à l\'IA : {error}'**
  String aiConnectionError(String error);

  /// No description provided for @tapOutsideOrCancel.
  ///
  /// In fr, this message translates to:
  /// **'Touchez l\'extérieur ou cliquez sur Annuler pour quitter.'**
  String get tapOutsideOrCancel;

  /// No description provided for @failurePrefix.
  ///
  /// In fr, this message translates to:
  /// **'Échec : {error}'**
  String failurePrefix(String error);

  /// No description provided for @journeeNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Journée introuvable (peut-être supprimée).'**
  String get journeeNotFound;

  /// No description provided for @souvenirNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Souvenir introuvable (peut-être supprimé).'**
  String get souvenirNotFound;

  /// No description provided for @viewDetail.
  ///
  /// In fr, this message translates to:
  /// **'Voir le détail'**
  String get viewDetail;

  /// No description provided for @replacePin.
  ///
  /// In fr, this message translates to:
  /// **'Remplacer l\'épingle'**
  String get replacePin;

  /// No description provided for @unpin.
  ///
  /// In fr, this message translates to:
  /// **'Désépingler'**
  String get unpin;

  /// No description provided for @shapeSquare.
  ///
  /// In fr, this message translates to:
  /// **'Carré'**
  String get shapeSquare;

  /// No description provided for @shapeStar.
  ///
  /// In fr, this message translates to:
  /// **'Étoile'**
  String get shapeStar;

  /// No description provided for @customizePin.
  ///
  /// In fr, this message translates to:
  /// **'Personnaliser l\'épingle'**
  String get customizePin;

  /// No description provided for @purchasesRestoredSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Achats restaurés avec succès ! ✨'**
  String get purchasesRestoredSuccess;

  /// No description provided for @noActiveSubscriptionToRestore.
  ///
  /// In fr, this message translates to:
  /// **'Aucun abonnement actif trouvé à restaurer.'**
  String get noActiveSubscriptionToRestore;

  /// No description provided for @welcomeVipMember.
  ///
  /// In fr, this message translates to:
  /// **'Félicitations ! Vous êtes maintenant membre VIP ✨'**
  String get welcomeVipMember;

  /// No description provided for @purchaseCancelledOrError.
  ///
  /// In fr, this message translates to:
  /// **'Achat annulé ou erreur : {error}'**
  String purchaseCancelledOrError(String error);

  /// No description provided for @aiBasedOnFeeling.
  ///
  /// In fr, this message translates to:
  /// **'IA basée sur mon ressenti'**
  String get aiBasedOnFeeling;

  /// No description provided for @aiBasedOnDayQuality.
  ///
  /// In fr, this message translates to:
  /// **'IA basée sur ma qualité de journée'**
  String get aiBasedOnDayQuality;

  /// No description provided for @aiPreferenceUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Préférence IA mise à jour !'**
  String get aiPreferenceUpdated;

  /// No description provided for @animBouncyDefault.
  ///
  /// In fr, this message translates to:
  /// **'Rebondissant (Défaut)'**
  String get animBouncyDefault;

  /// No description provided for @shapeSquareDefault.
  ///
  /// In fr, this message translates to:
  /// **'Carré (Défaut)'**
  String get shapeSquareDefault;

  /// No description provided for @shapeStarVip.
  ///
  /// In fr, this message translates to:
  /// **'Étoile (VIP)'**
  String get shapeStarVip;

  /// No description provided for @sizeNormalDefault.
  ///
  /// In fr, this message translates to:
  /// **'Normale (Défaut)'**
  String get sizeNormalDefault;

  /// No description provided for @sizeVerySmallVip.
  ///
  /// In fr, this message translates to:
  /// **'Très Petit (VIP)'**
  String get sizeVerySmallVip;

  /// No description provided for @sizeNormalShortDefault.
  ///
  /// In fr, this message translates to:
  /// **'Normal (Défaut)'**
  String get sizeNormalShortDefault;

  /// No description provided for @journeesLabel.
  ///
  /// In fr, this message translates to:
  /// **'Journées'**
  String get journeesLabel;

  /// No description provided for @forJournees.
  ///
  /// In fr, this message translates to:
  /// **'Pour les Journées'**
  String get forJournees;

  /// No description provided for @ignoreLocalJourneeColors.
  ///
  /// In fr, this message translates to:
  /// **'Ignore les couleurs locales définies dans les journées'**
  String get ignoreLocalJourneeColors;

  /// No description provided for @ignoreLocalSouvenirColors.
  ///
  /// In fr, this message translates to:
  /// **'Ignore les couleurs locales définies dans les souvenirs'**
  String get ignoreLocalSouvenirColors;

  /// No description provided for @notifFriendsAccepted.
  ///
  /// In fr, this message translates to:
  /// **'Amis qui m\'ont accepté'**
  String get notifFriendsAccepted;

  /// No description provided for @notifReactionsOnPosts.
  ///
  /// In fr, this message translates to:
  /// **'Réactions sur mes posts'**
  String get notifReactionsOnPosts;

  /// No description provided for @notifMemoriesThisDay.
  ///
  /// In fr, this message translates to:
  /// **'Memories (Ce jour-là)'**
  String get notifMemoriesThisDay;

  /// No description provided for @prefsAndThemeApplied.
  ///
  /// In fr, this message translates to:
  /// **'Préférences et thème appliqués instantanément !'**
  String get prefsAndThemeApplied;

  /// No description provided for @saveFailedPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Échec de l\'enregistrement : {error}'**
  String saveFailedPrefix(String error);

  /// No description provided for @logoutFailedPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Échec de la déconnexion : {error}'**
  String logoutFailedPrefix(String error);

  /// No description provided for @reauthBeforeDeleteAccount.
  ///
  /// In fr, this message translates to:
  /// **'Pour des raisons de sécurité, veuillez vous reconnecter avant de supprimer votre compte.'**
  String get reauthBeforeDeleteAccount;

  /// No description provided for @usernameMinLength.
  ///
  /// In fr, this message translates to:
  /// **'Le pseudo doit contenir au moins 3 caractères.'**
  String get usernameMinLength;

  /// No description provided for @usernameUpdatedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Nom d\'utilisateur mis à jour !'**
  String get usernameUpdatedSuccess;

  /// No description provided for @passwordMinLength.
  ///
  /// In fr, this message translates to:
  /// **'Au moins 6 caractères requis.'**
  String get passwordMinLength;

  /// No description provided for @passwordUpdatedSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe mis à jour !'**
  String get passwordUpdatedSuccess;

  /// No description provided for @verificationCodeWillBeSent.
  ///
  /// In fr, this message translates to:
  /// **'Un code de vérification vous sera envoyé par mail pour valider cette adresse.'**
  String get verificationCodeWillBeSent;

  /// No description provided for @enter6DigitCodeSentToEmail.
  ///
  /// In fr, this message translates to:
  /// **'Entrez le code à 6 chiffres envoyé à {email}'**
  String enter6DigitCodeSentToEmail(String email);

  /// No description provided for @verificationCodeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Code de vérification'**
  String get verificationCodeLabel;

  /// No description provided for @emailVerifiedAndLinked.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail vérifiée et associée !'**
  String get emailVerifiedAndLinked;

  /// No description provided for @settingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get settingsTitle;

  /// No description provided for @dataLoadingError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur de chargement des données : {error}'**
  String dataLoadingError(String error);

  /// No description provided for @noAssociatedEmail.
  ///
  /// In fr, this message translates to:
  /// **'Aucune adresse associée'**
  String get noAssociatedEmail;

  /// No description provided for @annualBillingCancelAnytime.
  ///
  /// In fr, this message translates to:
  /// **'Facturation annuelle, résiliable à tout moment'**
  String get annualBillingCancelAnytime;

  /// No description provided for @noCommitmentCancelAnytime.
  ///
  /// In fr, this message translates to:
  /// **'Sans engagement, résiliable à tout moment'**
  String get noCommitmentCancelAnytime;

  /// No description provided for @vipBenefitBestAi.
  ///
  /// In fr, this message translates to:
  /// **'Accès au meilleur modèle IA pour votre autobiographie.'**
  String get vipBenefitBestAi;

  /// No description provided for @vipBenefitUnlimitedQol.
  ///
  /// In fr, this message translates to:
  /// **'Analyse IA illimitée de votre niveau de vie.'**
  String get vipBenefitUnlimitedQol;

  /// No description provided for @vipBenefitInstantAutobio.
  ///
  /// In fr, this message translates to:
  /// **'Génération d\'autobiographie sans délai d\'attente.'**
  String get vipBenefitInstantAutobio;

  /// No description provided for @vipBenefitCustomAdvice.
  ///
  /// In fr, this message translates to:
  /// **'Conseils personnalisés de l\'IA sur chaque journée.'**
  String get vipBenefitCustomAdvice;

  /// No description provided for @vipBenefitVoiceStructuring.
  ///
  /// In fr, this message translates to:
  /// **'Dictée vocale intelligente avec structuration IA.'**
  String get vipBenefitVoiceStructuring;

  /// No description provided for @vipBenefitAutoSouvenir.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarde automatique de vos journées en souvenirs.'**
  String get vipBenefitAutoSouvenir;

  /// No description provided for @vipBenefitUnlimitedSouvenirAnalysis.
  ///
  /// In fr, this message translates to:
  /// **'Extraction et analyse illimitée de vos souvenirs.'**
  String get vipBenefitUnlimitedSouvenirAnalysis;

  /// No description provided for @vipBenefitSimilarDays.
  ///
  /// In fr, this message translates to:
  /// **'Recherche de journées similaires.'**
  String get vipBenefitSimilarDays;

  /// No description provided for @vipBenefitExclusiveThemes.
  ///
  /// In fr, this message translates to:
  /// **'Thèmes, couleurs, cartes et émojis exclusifs.'**
  String get vipBenefitExclusiveThemes;

  /// No description provided for @privacyLabel.
  ///
  /// In fr, this message translates to:
  /// **'Confidentialité'**
  String get privacyLabel;

  /// No description provided for @subscriptionAutoRenewNote.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement renouvelé automatiquement selon les conditions du store. Résiliable à tout moment.'**
  String get subscriptionAutoRenewNote;

  /// No description provided for @manageSubscription.
  ///
  /// In fr, this message translates to:
  /// **'Gérer mon abonnement'**
  String get manageSubscription;

  /// No description provided for @shapeRound.
  ///
  /// In fr, this message translates to:
  /// **'Rond'**
  String get shapeRound;

  /// No description provided for @shapeRectangle.
  ///
  /// In fr, this message translates to:
  /// **'Rectangle'**
  String get shapeRectangle;

  /// No description provided for @shapeHeart.
  ///
  /// In fr, this message translates to:
  /// **'Coeur'**
  String get shapeHeart;

  /// No description provided for @animRotation.
  ///
  /// In fr, this message translates to:
  /// **'Rotation'**
  String get animRotation;

  /// No description provided for @animFade.
  ///
  /// In fr, this message translates to:
  /// **'Fondu'**
  String get animFade;

  /// No description provided for @animFloatingVip.
  ///
  /// In fr, this message translates to:
  /// **'Flottant (VIP)'**
  String get animFloatingVip;

  /// No description provided for @animPulseVip.
  ///
  /// In fr, this message translates to:
  /// **'Pulsation (VIP)'**
  String get animPulseVip;

  /// No description provided for @speedSlow.
  ///
  /// In fr, this message translates to:
  /// **'Lente'**
  String get speedSlow;

  /// No description provided for @speedFast.
  ///
  /// In fr, this message translates to:
  /// **'Rapide'**
  String get speedFast;

  /// No description provided for @sizeSmallVip.
  ///
  /// In fr, this message translates to:
  /// **'Petit (VIP)'**
  String get sizeSmallVip;

  /// No description provided for @sizeLargeVip.
  ///
  /// In fr, this message translates to:
  /// **'Gros (VIP)'**
  String get sizeLargeVip;

  /// No description provided for @forSouvenirs.
  ///
  /// In fr, this message translates to:
  /// **'Pour les Souvenirs'**
  String get forSouvenirs;

  /// No description provided for @notifPopularPosts.
  ///
  /// In fr, this message translates to:
  /// **'Posts populaires de mes amis'**
  String get notifPopularPosts;

  /// No description provided for @notifFriendRecommendations.
  ///
  /// In fr, this message translates to:
  /// **'Recommandations d\'amis'**
  String get notifFriendRecommendations;

  /// No description provided for @customizeAppearance.
  ///
  /// In fr, this message translates to:
  /// **'Personnaliser l\'apparence'**
  String get customizeAppearance;

  /// No description provided for @annualSubscription.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement Annuel'**
  String get annualSubscription;

  /// No description provided for @monthlySubscription.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement Mensuel'**
  String get monthlySubscription;

  /// No description provided for @restorePurchases.
  ///
  /// In fr, this message translates to:
  /// **'Restaurer les achats'**
  String get restorePurchases;

  /// No description provided for @contactsDisclosureTitle.
  ///
  /// In fr, this message translates to:
  /// **'Accès aux contacts'**
  String get contactsDisclosureTitle;

  /// No description provided for @contactsDisclosureMessage.
  ///
  /// In fr, this message translates to:
  /// **'Daytalia souhaite accéder à vos contacts pour retrouver vos amis déjà inscrits sur l\'application et vous permettre d\'inviter vos proches par SMS.\n\nLes numéros de téléphone de votre carnet d\'adresses sont envoyés de manière sécurisée à nos serveurs uniquement pour cette recherche et ne sont ni conservés ni partagés avec des tiers.'**
  String get contactsDisclosureMessage;

  /// No description provided for @contactsDisclosureAccept.
  ///
  /// In fr, this message translates to:
  /// **'Accepter et continuer'**
  String get contactsDisclosureAccept;

  /// No description provided for @contactsDisclosureDecline.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get contactsDisclosureDecline;

  /// No description provided for @findFriendsViaContactsBtn.
  ///
  /// In fr, this message translates to:
  /// **'Trouver mes amis via mes contacts'**
  String get findFriendsViaContactsBtn;

  /// No description provided for @vipSubscriptionActiveTitle.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement VIP actif ✨'**
  String get vipSubscriptionActiveTitle;

  /// No description provided for @vipSubscriptionActiveDesc.
  ///
  /// In fr, this message translates to:
  /// **'Vous profitez de l\'ensemble des avantages Daytalia VIP.'**
  String get vipSubscriptionActiveDesc;

  /// No description provided for @chooseYourPlan.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez votre formule :'**
  String get chooseYourPlan;

  /// No description provided for @continueWithPrice.
  ///
  /// In fr, this message translates to:
  /// **'Continuer ({price})'**
  String continueWithPrice(String price);

  /// No description provided for @termsCguEulaLabel.
  ///
  /// In fr, this message translates to:
  /// **'Conditions (CGU/EULA)'**
  String get termsCguEulaLabel;

  /// No description provided for @perMonthSuffix.
  ///
  /// In fr, this message translates to:
  /// **'/ mois'**
  String get perMonthSuffix;

  /// No description provided for @perYearSuffix.
  ///
  /// In fr, this message translates to:
  /// **'/ an'**
  String get perYearSuffix;

  /// No description provided for @authOver13Prefix.
  ///
  /// In fr, this message translates to:
  /// **'En continuant, vous confirmez avoir plus de 13 ans et accepter nos '**
  String get authOver13Prefix;

  /// No description provided for @ratingNotGreat.
  ///
  /// In fr, this message translates to:
  /// **'Pas super'**
  String get ratingNotGreat;

  /// No description provided for @ratingGood.
  ///
  /// In fr, this message translates to:
  /// **'Bien'**
  String get ratingGood;

  /// No description provided for @ratingVeryGood.
  ///
  /// In fr, this message translates to:
  /// **'Très bien'**
  String get ratingVeryGood;

  /// No description provided for @monthlyAverageMsg.
  ///
  /// In fr, this message translates to:
  /// **'Moyenne pour {month} : {average}/100 - {qualification}'**
  String monthlyAverageMsg(String month, String average, String qualification);

  /// No description provided for @noRatingForMonth.
  ///
  /// In fr, this message translates to:
  /// **'Aucune note pour {month}.'**
  String noRatingForMonth(String month);

  /// No description provided for @inviteSmsMessage.
  ///
  /// In fr, this message translates to:
  /// **'Salut ! Rejoins-moi sur Daytalia : https://play.google.com/store/apps/details?id=com.parrel.daytalia'**
  String get inviteSmsMessage;

  /// No description provided for @appColorTitle.
  ///
  /// In fr, this message translates to:
  /// **'Couleur de l\'application'**
  String get appColorTitle;

  /// No description provided for @appColorSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Bleu et Violet sont gratuits. Les autres couleurs sont réservées aux membres Premium.'**
  String get appColorSubtitle;

  /// No description provided for @appColorBlue.
  ///
  /// In fr, this message translates to:
  /// **'Bleu'**
  String get appColorBlue;

  /// No description provided for @appColorViolet.
  ///
  /// In fr, this message translates to:
  /// **'Violet'**
  String get appColorViolet;

  /// No description provided for @appColorEmerald.
  ///
  /// In fr, this message translates to:
  /// **'Émeraude'**
  String get appColorEmerald;

  /// No description provided for @appColorRose.
  ///
  /// In fr, this message translates to:
  /// **'Rose'**
  String get appColorRose;

  /// No description provided for @appColorTurquoise.
  ///
  /// In fr, this message translates to:
  /// **'Turquoise'**
  String get appColorTurquoise;

  /// No description provided for @appColorIndigo.
  ///
  /// In fr, this message translates to:
  /// **'Indigo'**
  String get appColorIndigo;

  /// No description provided for @appColorAmber.
  ///
  /// In fr, this message translates to:
  /// **'Ambre'**
  String get appColorAmber;

  /// No description provided for @appColorCoral.
  ///
  /// In fr, this message translates to:
  /// **'Corail'**
  String get appColorCoral;

  /// No description provided for @appColorBurgundy.
  ///
  /// In fr, this message translates to:
  /// **'Bordeaux'**
  String get appColorBurgundy;

  /// No description provided for @defaultTag.
  ///
  /// In fr, this message translates to:
  /// **'Défaut'**
  String get defaultTag;

  /// No description provided for @monthlyAiAnalysis.
  ///
  /// In fr, this message translates to:
  /// **'Analyse IA du mois'**
  String get monthlyAiAnalysis;

  /// No description provided for @monthlyAiAnalysisPremium.
  ///
  /// In fr, this message translates to:
  /// **'Analyse IA du mois (Premium)'**
  String get monthlyAiAnalysisPremium;

  /// No description provided for @refreshAiAnalysis.
  ///
  /// In fr, this message translates to:
  /// **'Actualiser l\'analyse IA'**
  String get refreshAiAnalysis;

  /// No description provided for @similarShortBtn.
  ///
  /// In fr, this message translates to:
  /// **'Similaires'**
  String get similarShortBtn;

  /// No description provided for @chaptersCount.
  ///
  /// In fr, this message translates to:
  /// **'{count} chapitre(s)'**
  String chaptersCount(Object count);

  /// No description provided for @continueLiveDay.
  ///
  /// In fr, this message translates to:
  /// **'Continuer (en direct)'**
  String get continueLiveDay;

  /// No description provided for @dayAlreadyPublishedToday.
  ///
  /// In fr, this message translates to:
  /// **'Journée déjà publiée aujourd\'hui (prochaine à 00h)'**
  String get dayAlreadyPublishedToday;

  /// No description provided for @liveDayInProgressHint.
  ///
  /// In fr, this message translates to:
  /// **'Journée en direct en cours (modifiable jusqu\'à 00h)'**
  String get liveDayInProgressHint;

  /// No description provided for @liveDayEndedMidnight.
  ///
  /// In fr, this message translates to:
  /// **'Minuit est passé, cette journée en direct est terminée.'**
  String get liveDayEndedMidnight;

  /// No description provided for @dayAlreadyPublishedComeBackMidnight.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà publié votre journée aujourd\'hui. Revenez à 00h !'**
  String get dayAlreadyPublishedComeBackMidnight;

  /// No description provided for @aiEnhancementInProgress.
  ///
  /// In fr, this message translates to:
  /// **'Amélioration IA en cours...'**
  String get aiEnhancementInProgress;

  /// No description provided for @premiumColorsFeature.
  ///
  /// In fr, this message translates to:
  /// **'Couleurs Premium'**
  String get premiumColorsFeature;

  /// No description provided for @premiumEmojisFeature.
  ///
  /// In fr, this message translates to:
  /// **'Emojis Premium'**
  String get premiumEmojisFeature;

  /// No description provided for @onlyUnusedStories.
  ///
  /// In fr, this message translates to:
  /// **'Uniquement les récits non encore utilisés'**
  String get onlyUnusedStories;

  /// No description provided for @onlyUnusedStoriesHint.
  ///
  /// In fr, this message translates to:
  /// **'Décochez pour vous inspirer aussi d\'anciens récits (sans les répéter)'**
  String get onlyUnusedStoriesHint;

  /// No description provided for @invalidEmailError.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez entrer une adresse e-mail valide.'**
  String get invalidEmailError;

  /// No description provided for @rateAppSettingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Noter Daytalia'**
  String get rateAppSettingsTitle;

  /// No description provided for @rateAppSettingsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Soutenez-nous sur Google Play'**
  String get rateAppSettingsSubtitle;

  /// No description provided for @shareAppSettingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Partager Daytalia'**
  String get shareAppSettingsTitle;

  /// No description provided for @shareAppSettingsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Invitez vos proches à découvrir l\'application'**
  String get shareAppSettingsSubtitle;

  /// No description provided for @shareAppTitle.
  ///
  /// In fr, this message translates to:
  /// **'Partager Daytalia'**
  String get shareAppTitle;

  /// No description provided for @shareAppSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Personnalisez votre message avant de l\'envoyer'**
  String get shareAppSubtitle;

  /// No description provided for @shareAppSubject.
  ///
  /// In fr, this message translates to:
  /// **'Découvre Daytalia'**
  String get shareAppSubject;

  /// No description provided for @shareAppDefaultMessage.
  ///
  /// In fr, this message translates to:
  /// **'Découvre Daytalia, mon journal de vie personnel avec souvenirs, capsules temporelles et autobiographie IA !'**
  String get shareAppDefaultMessage;

  /// No description provided for @shareAppAiMessage.
  ///
  /// In fr, this message translates to:
  /// **'J\'utilise Daytalia pour garder mes souvenirs et transformer mes journées en autobiographie grâce à l\'IA. Essaie-la !'**
  String get shareAppAiMessage;

  /// No description provided for @shareAppFriendsMessage.
  ///
  /// In fr, this message translates to:
  /// **'Rejoins-moi sur Daytalia pour partager nos meilleurs moments et créer des capsules temporelles ensemble !'**
  String get shareAppFriendsMessage;

  /// No description provided for @sharePresetGeneral.
  ///
  /// In fr, this message translates to:
  /// **'Général'**
  String get sharePresetGeneral;

  /// No description provided for @sharePresetAi.
  ///
  /// In fr, this message translates to:
  /// **'IA & Souvenirs'**
  String get sharePresetAi;

  /// No description provided for @sharePresetFriends.
  ///
  /// In fr, this message translates to:
  /// **'Entre amis'**
  String get sharePresetFriends;

  /// No description provided for @shareAppHint.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez votre message d\'invitation...'**
  String get shareAppHint;

  /// No description provided for @shareLinkCopied.
  ///
  /// In fr, this message translates to:
  /// **'Lien copié dans le presse-papiers !'**
  String get shareLinkCopied;

  /// No description provided for @copyLink.
  ///
  /// In fr, this message translates to:
  /// **'Copier'**
  String get copyLink;

  /// No description provided for @shareAppButton.
  ///
  /// In fr, this message translates to:
  /// **'Partager maintenant'**
  String get shareAppButton;

  /// No description provided for @feedbackSettingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer un retour / Support'**
  String get feedbackSettingsTitle;

  /// No description provided for @feedbackSettingsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler un bug ou proposer une idée'**
  String get feedbackSettingsSubtitle;

  /// No description provided for @feedbackTitle.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer un retour'**
  String get feedbackTitle;

  /// No description provided for @feedbackSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Aidez-nous à améliorer Daytalia'**
  String get feedbackSubtitle;

  /// No description provided for @feedbackCategorySuggestion.
  ///
  /// In fr, this message translates to:
  /// **'Suggestion'**
  String get feedbackCategorySuggestion;

  /// No description provided for @feedbackCategoryBug.
  ///
  /// In fr, this message translates to:
  /// **'Bug / Problème'**
  String get feedbackCategoryBug;

  /// No description provided for @feedbackCategoryQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Question'**
  String get feedbackCategoryQuestion;

  /// No description provided for @feedbackHint.
  ///
  /// In fr, this message translates to:
  /// **'Décrivez votre idée, remarque ou problème...'**
  String get feedbackHint;

  /// No description provided for @feedbackEmptyError.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez saisir votre message avant d\'envoyer.'**
  String get feedbackEmptyError;

  /// No description provided for @feedbackSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Merci pour votre retour !'**
  String get feedbackSuccess;

  /// No description provided for @feedbackEmailOpened.
  ///
  /// In fr, this message translates to:
  /// **'Ouverture de votre application e-mail...'**
  String get feedbackEmailOpened;

  /// No description provided for @feedbackSendButton.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le retour'**
  String get feedbackSendButton;

  /// No description provided for @feedbackContactEmail.
  ///
  /// In fr, this message translates to:
  /// **'Ou nous écrire à contact@daytalia.com'**
  String get feedbackContactEmail;

  /// No description provided for @privacyCenterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Centre de confidentialité'**
  String get privacyCenterTitle;

  /// No description provided for @privacyCenterSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Vos souvenirs vous appartiennent'**
  String get privacyCenterSubtitle;

  /// No description provided for @privacyPillar1Title.
  ///
  /// In fr, this message translates to:
  /// **'Privé par défaut & sécurisé'**
  String get privacyPillar1Title;

  /// No description provided for @privacyPillar1Desc.
  ///
  /// In fr, this message translates to:
  /// **'Vos journées, capsules temporelles et notes privées sont protégées par chiffrement HTTPS/TLS et règles d\'accès strictes.'**
  String get privacyPillar1Desc;

  /// No description provided for @privacyPillar2Title.
  ///
  /// In fr, this message translates to:
  /// **'Contrôle total du partage'**
  String get privacyPillar2Title;

  /// No description provided for @privacyPillar2Desc.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez à tout moment ce qui reste strictement privé et ce que vous partagez avec vos amis.'**
  String get privacyPillar2Desc;

  /// No description provided for @privacyPillar3Title.
  ///
  /// In fr, this message translates to:
  /// **'IA respectueuse de vos données'**
  String get privacyPillar3Title;

  /// No description provided for @privacyPillar3Desc.
  ///
  /// In fr, this message translates to:
  /// **'Vos récits ne sont jamais revendus ni utilisés à des fins publicitaires.'**
  String get privacyPillar3Desc;

  /// No description provided for @privacyPillar4Title.
  ///
  /// In fr, this message translates to:
  /// **'Conformité RGPD & droit à l\'oubli'**
  String get privacyPillar4Title;

  /// No description provided for @privacyPillar4Desc.
  ///
  /// In fr, this message translates to:
  /// **'Exportez votre autobiographie en PDF/Word ou supprimez définitivement votre compte en un clic depuis les paramètres.'**
  String get privacyPillar4Desc;

  /// No description provided for @readFullPrivacyPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Lire la politique de confidentialité complète'**
  String get readFullPrivacyPolicy;

  /// No description provided for @openOnlinePrivacyPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Consulter sur le site officiel'**
  String get openOnlinePrivacyPolicy;

  /// No description provided for @whatsNewTitle.
  ///
  /// In fr, this message translates to:
  /// **'Nouveautés'**
  String get whatsNewTitle;

  /// No description provided for @whatsNewContent.
  ///
  /// In fr, this message translates to:
  /// **'• Notation intégrée Google Play et partage simplifié\n• Centre de confidentialité clair et accessible\n• Envoi de retours et suggestions directement dans l\'app\n• Améliorations de performance et de stabilité'**
  String get whatsNewContent;

  /// No description provided for @onboardingStepPrivacyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Capsules temporelles & Vie privée'**
  String get onboardingStepPrivacyTitle;

  /// No description provided for @onboardingStepPrivacyDesc.
  ///
  /// In fr, this message translates to:
  /// **'Envoyez des messages à votre futur moi grâce aux capsules temporelles. Vos journées restent privées par défaut et protégées conformément au RGPD.'**
  String get onboardingStepPrivacyDesc;

  /// No description provided for @onboardingHintStepPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Vous gardez un contrôle total sur vos données, leur visibilité, leur export PDF/Word et la suppression de votre compte.'**
  String get onboardingHintStepPrivacy;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'bg',
    'bs',
    'ca',
    'cs',
    'da',
    'de',
    'el',
    'en',
    'es',
    'et',
    'fi',
    'fr',
    'hr',
    'hu',
    'is',
    'it',
    'ja',
    'ko',
    'lt',
    'lv',
    'mk',
    'nb',
    'nl',
    'pl',
    'pt',
    'ro',
    'ru',
    'sk',
    'sl',
    'sq',
    'sr',
    'sv',
    'tr',
    'uk',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bg':
      return AppLocalizationsBg();
    case 'bs':
      return AppLocalizationsBs();
    case 'ca':
      return AppLocalizationsCa();
    case 'cs':
      return AppLocalizationsCs();
    case 'da':
      return AppLocalizationsDa();
    case 'de':
      return AppLocalizationsDe();
    case 'el':
      return AppLocalizationsEl();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'et':
      return AppLocalizationsEt();
    case 'fi':
      return AppLocalizationsFi();
    case 'fr':
      return AppLocalizationsFr();
    case 'hr':
      return AppLocalizationsHr();
    case 'hu':
      return AppLocalizationsHu();
    case 'is':
      return AppLocalizationsIs();
    case 'it':
      return AppLocalizationsIt();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'lt':
      return AppLocalizationsLt();
    case 'lv':
      return AppLocalizationsLv();
    case 'mk':
      return AppLocalizationsMk();
    case 'nb':
      return AppLocalizationsNb();
    case 'nl':
      return AppLocalizationsNl();
    case 'pl':
      return AppLocalizationsPl();
    case 'pt':
      return AppLocalizationsPt();
    case 'ro':
      return AppLocalizationsRo();
    case 'ru':
      return AppLocalizationsRu();
    case 'sk':
      return AppLocalizationsSk();
    case 'sl':
      return AppLocalizationsSl();
    case 'sq':
      return AppLocalizationsSq();
    case 'sr':
      return AppLocalizationsSr();
    case 'sv':
      return AppLocalizationsSv();
    case 'tr':
      return AppLocalizationsTr();
    case 'uk':
      return AppLocalizationsUk();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
