import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';

class LegalService {
  static const String privacyUrl = 'https://parrel.vercel.app/daytalia/privacy';
  static const String termsUrl = 'https://parrel.vercel.app/daytalia/terms';
  static const String contactEmail = 'contact@daytalia.com';

  /// Ouvre l'URL spécifiée dans le navigateur externe, avec repli interne et modal si échec.
  static Future<void> openUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    bool launched = false;

    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      debugPrint('[LEGAL] Erreur launchUrl externe: $e');
      try {
        launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (e2) {
        debugPrint('[LEGAL] Erreur launchUrl platformDefault: $e2');
      }
    }

    if (!launched && context.mounted) {
      if (url.contains('privacy')) {
        showPrivacyDialog(context);
      } else if (url.contains('terms')) {
        showTermsDialog(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossible d\'ouvrir le lien : $url'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  /// Ouvre la Politique de Confidentialité
  static Future<void> openPrivacy(BuildContext context) async {
    await openUrl(context, privacyUrl);
  }

  /// Ouvre les Conditions d'Utilisation (EULA)
  static Future<void> openTerms(BuildContext context) async {
    await openUrl(context, termsUrl);
  }

  /// Affiche un Centre de Confidentialité clair et accessible dans l'application
  /// résumant les engagements de sécurité/RGPD avec accès rapide aux politiques complètes.
  static void showPrivacyCenter(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final bgColor = isDark ? const Color(0xFF18181B) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subTextColor = isDark ? Colors.white70 : Colors.black54;
    final cardColor = isDark ? const Color(0xFF27272A) : Colors.grey.shade100;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          builder: (_, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[700] : Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.verified_user_outlined,
                            color: primaryColor,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n?.privacyCenterTitle ??
                                    'Centre de confidentialité',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              Text(
                                l10n?.privacyCenterSubtitle ??
                                    'Vos souvenirs vous appartiennent',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: subTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close, color: subTextColor),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(20),
                      children: [
                        _buildPrivacyCard(
                          icon: Icons.lock_outline_rounded,
                          color: primaryColor,
                          cardColor: cardColor,
                          textColor: textColor,
                          subTextColor: subTextColor,
                          title:
                              l10n?.privacyPillar1Title ??
                              'Privé par défaut & sécurisé',
                          description:
                              l10n?.privacyPillar1Desc ??
                              'Vos journées, capsules temporelles et notes privées sont protégées par chiffrement HTTPS/TLS et règles d\'accès strictes.',
                        ),
                        const SizedBox(height: 12),
                        _buildPrivacyCard(
                          icon: Icons.visibility_outlined,
                          color: Colors.teal,
                          cardColor: cardColor,
                          textColor: textColor,
                          subTextColor: subTextColor,
                          title:
                              l10n?.privacyPillar2Title ??
                              'Contrôle total du partage',
                          description:
                              l10n?.privacyPillar2Desc ??
                              'Choisissez à tout moment ce qui reste strictement privé et ce que vous partagez avec vos amis.',
                        ),
                        const SizedBox(height: 12),
                        _buildPrivacyCard(
                          icon: Icons.auto_awesome_outlined,
                          color: Colors.deepPurpleAccent,
                          cardColor: cardColor,
                          textColor: textColor,
                          subTextColor: subTextColor,
                          title:
                              l10n?.privacyPillar3Title ??
                              'IA respectueuse de vos données',
                          description:
                              l10n?.privacyPillar3Desc ??
                              'Vos récits ne sont jamais revendus ni utilisés à des fins publicitaires.',
                        ),
                        const SizedBox(height: 12),
                        _buildPrivacyCard(
                          icon: Icons.gpp_good_outlined,
                          color: Colors.green,
                          cardColor: cardColor,
                          textColor: textColor,
                          subTextColor: subTextColor,
                          title:
                              l10n?.privacyPillar4Title ??
                              'Conformité RGPD & droit à l\'oubli',
                          description:
                              l10n?.privacyPillar4Desc ??
                              'Exportez votre autobiographie en PDF/Word ou supprimez définitivement votre compte en un clic depuis les paramètres.',
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            showPrivacyDialog(context);
                          },
                          icon: const Icon(Icons.description_outlined),
                          label: Text(
                            l10n?.readFullPrivacyPolicy ??
                                'Lire la politique de confidentialité complète',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            openPrivacy(context);
                          },
                          icon: const Icon(Icons.open_in_browser),
                          label: Text(
                            l10n?.openOnlinePrivacyPolicy ??
                                'Consulter sur le site officiel',
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  static Widget _buildPrivacyCard({
    required IconData icon,
    required Color color,
    required Color cardColor,
    required Color textColor,
    required Color subTextColor,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: subTextColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Affiche la Politique de Confidentialité complète dans l'application
  static void showPrivacyDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, scrollController) => Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Poignée
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // En-tête
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined, color: primaryColor, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Politique de Confidentialité',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Daytalia • Conformité RGPD',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Corps du texte
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    _buildMetaBadge(isDark, 'Dernière mise à jour : Décembre 2026'),
                    const SizedBox(height: 16),
                    _buildParagraph(
                      'La présente Politique de Confidentialité décrit la manière dont Daytalia ("nous", "notre", "l\'Application") collecte, utilise, stocke et protège vos données personnelles lorsque vous utilisez notre application mobile et nos services, conformément au Règlement Général sur la Protection des Données (RGPD) et aux réglementations internationales relatives à la protection de la vie privée.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('1. Responsable du traitement', primaryColor),
                    _buildParagraph(
                      'Le traitement des données est assuré par l\'équipe de développement de Daytalia.\nContact pour toute question relative à vos données : contact@daytalia.com.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('2. Données personnelles collectées', primaryColor),
                    _buildParagraph(
                      'Nous collectons uniquement les données nécessaires au bon fonctionnement de l\'application :\n\n'
                      '• Données de compte et d\'identification : Numéro de téléphone (utilisé exclusivement pour l\'authentification sécurisée par SMS), nom complet, nom d\'utilisateur (pseudo), date de naissance et photo de profil (optionnelle).\n\n'
                      '• Contenus créés par l\'utilisateur (UGC) : Récits de journées, souvenirs, notes, commentaires, réactions, photographies importées et messages de la Capsule Temporelle.\n\n'
                      '• Données audio et vocales : Les enregistrements lors de la dictée vocale sont transcrits en texte. Aucun enregistrement audio brut n\'est conservé de façon permanente.\n\n'
                      '• Contacts téléphoniques (Optionnel) : Avec consentement explicite, l\'application analyse les numéros de façon hachée et sécurisée pour retrouver vos amis. Vos contacts ne sont ni vendus, ni cédés, ni utilisés à des fins publicitaires.\n\n'
                      '• Données d\'achats et abonnements : Statut de l\'abonnement VIP (géré par RevenueCat, App Store et Google Play). Nous n\'avons jamais accès à vos coordonnées bancaires.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('3. Finalités du traitement des données', primaryColor),
                    _buildParagraph(
                      'Vos données sont collectées pour :\n'
                      '• Vous permettre de créer, éditer et synchroniser votre journal personnel et vos souvenirs.\n'
                      '• Générer automatiquement des synthèses et chapitres biographiques via nos algorithmes d\'IA.\n'
                      '• Vous permettre d\'interagir avec vos amis et gérer votre niveau de confidentialité.\n'
                      '• Envoyer des notifications relatives à l\'activité de votre compte.\n'
                      '• Assurer la modération et la sécurité de la communauté (signalements, blocages).',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('4. Sous-traitants et partenaires tiers', primaryColor),
                    _buildParagraph(
                      '• Google Firebase : Authentification, base de données Firestore et stockage sécurisé.\n'
                      '• RevenueCat : Gestion et validation des abonnements intégrés.\n'
                      '• OneSignal & Firebase Cloud Messaging : Notifications push.\n'
                      '• SiliconFlow (modèles IA : Qwen, DeepSeek, Mistral, GLM) : Traitement textuel via Cloud Functions sécurisées pour l\'assistance à la rédaction de l\'autobiographie et les analyses de souvenirs. Aucune donnée n\'est revendue.\n'
                      '• Brevo (SMTP transactionnel) : Envoi des codes de vérification par e-mail (association d\'e-mail, connexion, changement de numéro).',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('5. Durée de conservation des données', primaryColor),
                    _buildParagraph(
                      'Vos données sont conservées tant que votre compte est actif. Si vous supprimez votre compte, l\'ensemble de vos données (profil, photos, journées, souvenirs, capsules, autobiographie) est immédiatement et définitivement effacé de nos serveurs de production.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('6. Vos droits (Conformité RGPD)', primaryColor),
                    _buildParagraph(
                      '• Droit d\'accès et de rectification : Consultation et modification à tout moment.\n'
                      '• Droit à l\'effacement ("Droit à l\'oubli") : Suppression complète via "Supprimer mon compte".\n'
                      '• Droit à la limitation et d\'opposition : Gestion des partages et notifications.\n'
                      '• Droit à la portabilité : Export des chapitres et données en format PDF/Word.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('7. Sécurité des données', primaryColor),
                    _buildParagraph(
                      'Toutes les communications sont chiffrées selon les protocoles HTTPS / TLS. Les accès à la base de données sont régis par des règles de sécurité Firebase strictes ne permettant qu\'à l\'utilisateur propriétaire d\'accéder à ses données privées.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('8. Contact', primaryColor),
                    _buildParagraph(
                      'Pour exercer vos droits ou pour toute question relative à cette politique :\nEmail : contact@daytalia.com',
                      isDark,
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
              // Bouton en pied de page
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.open_in_browser),
                    label: const Text('Ouvrir sur le site officiel'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      openUrl(context, privacyUrl);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Affiche les Conditions Générales d'Utilisation (EULA) dans l'application
  static void showTermsDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, scrollController) => Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Poignée
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // En-tête
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.gavel_rounded, color: primaryColor, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Conditions d\'Utilisation (EULA)',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Daytalia • Contrat de Licence Utilisateur Final',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Corps du texte
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    _buildMetaBadge(isDark, 'En vigueur au : Décembre 2026'),
                    const SizedBox(height: 16),
                    _buildParagraph(
                      'Bienvenue sur Daytalia. En téléchargeant, installant ou utilisant l\'application mobile Daytalia, vous acceptez sans réserve d\'être lié par les présentes Conditions Générales d\'Utilisation (ci-après le "Contrat"). Si vous n\'acceptez pas ces conditions, vous ne devez pas utiliser l\'application.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('1. Admissibilité et Âge Minimum', primaryColor),
                    _buildParagraph(
                      'L\'accès à l\'application est réservé aux personnes âgées d\'au moins 13 ans (ou l\'âge de consentement numérique en vigueur dans votre pays de résidence). En utilisant Daytalia, vous certifiez respecter cette condition.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('2. Règles de Conduite et Tolérance Zéro (UGC)', primaryColor),
                    _buildParagraph(
                      'Daytalia propose des fonctionnalités communautaires (fil d\'actualité, commentaires, profils publics). Nous appliquons une politique de tolérance zéro envers les comportements nuisibles et les contenus répréhensibles.\n\n'
                      'Il est strictement interdit de publier sur Daytalia :\n'
                      '• Tout contenu diffamatoire, injurieux, haineux, raciste, violent ou menaçant.\n'
                      '• Tout contenu pornographique ou sexuellement explicite.\n'
                      '• Tout acte de harcèlement, d\'intimidation ou d\'atteinte à la vie privée d\'autrui.\n'
                      '• Tout spam, publicité non autorisée ou faux profil.\n\n'
                      'Sanctions : Tout contenu enfreignant ces règles sera supprimé sans préavis. Tout utilisateur enfreignant ces règles s\'expose à la suspension immédiate et définitive de son compte.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('3. Modération, Signalement et Blocage', primaryColor),
                    _buildParagraph(
                      'Conformément aux directives de l\'App Store et du Google Play Store :\n'
                      '• Signalement : Tout utilisateur peut signaler un post, un commentaire ou un utilisateur à tout moment via le bouton "Signaler". Les signalements sont traités par notre équipe sous 24 heures.\n'
                      '• Blocage : Tout utilisateur peut bloquer un autre utilisateur directement depuis son profil. Le blocage a pour effet immédiat de masquer l\'ensemble des publications et profils de la personne bloquée.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('4. Fonctionnalités d\'Intelligence Artificielle', primaryColor),
                    _buildParagraph(
                      'Daytalia intègre des outils d\'assistance IA pour reformuler vos récits, proposer des synthèses et composer des chapitres biographiques. L\'IA fournit des suggestions automatisées. Vous demeurez le seul auteur et responsable légal des contenus finaux enregistrés et partagés sur votre compte.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('5. Abonnements VIP et Achats Intégrés', primaryColor),
                    _buildParagraph(
                      '• Paiement : Le montant de l\'abonnement est débité sur votre compte Apple ID ou Google Play lors de la confirmation d\'achat.\n'
                      '• Renouvellement automatique : L\'abonnement est renouvelé automatiquement à moins d\'être désactivé au moins 24 heures avant la fin de la période en cours.\n'
                      '• Gestion et Résiliation : Gérable à tout moment dans les réglages de votre compte App Store ou Google Play.\n'
                      '• Restauration : Accessible via le bouton "Restaurer les achats" dans le menu VIP de l\'application.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('6. Propriété Intellectuelle et Droits d\'Auteur', primaryColor),
                    _buildParagraph(
                      'Vos contenus : Vous conservez l\'entière propriété intellectuelle des textes, récits et photos que vous publiez sur Daytalia.\n'
                      'Nos contenus : La marque Daytalia, son design, son logo, ses illustrations et son code informatique sont la propriété exclusive de Daytalia.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('7. Résiliation et Suppression de Compte', primaryColor),
                    _buildParagraph(
                      'Vous pouvez initier vous-même la suppression complète et irréversible de votre compte directement dans l\'application via : Profil > Paramètres > Supprimer mon compte.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('8. Limitation de Responsabilité', primaryColor),
                    _buildParagraph(
                      'Daytalia s\'efforce de maintenir un service accessible 24h/24 et 7j/7 mais ne saurait être tenu responsable des pannes de réseau ou de la perte de données imputable à un cas de force majeure. Nous vous encourageons à exporter régulièrement votre autobiographie.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('9. Loi Applicable et Juridiction', primaryColor),
                    _buildParagraph(
                      'Les présentes conditions sont régies par le droit français. En cas de litige, les tribunaux compétents seront ceux du ressort de la cour d\'appel du siège du gestionnaire.',
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildSectionTitle('10. Contact', primaryColor),
                    _buildParagraph(
                      'Pour toute question concernant les présentes conditions :\nEmail : contact@daytalia.com',
                      isDark,
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
              // Bouton en pied de page
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.open_in_browser),
                    label: const Text('Ouvrir sur le site officiel'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      openUrl(context, termsUrl);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _buildMetaBadge(bool isDark, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[800] : Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.grey[300] : Colors.grey[700],
        ),
      ),
    );
  }

  static Widget _buildSectionTitle(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  static Widget _buildParagraph(String text, bool isDark) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        height: 1.5,
        color: isDark ? Colors.grey[300] : Colors.grey[800],
      ),
    );
  }
}
