# -*- coding: utf-8 -*-
import re

with open('lib/home_page.dart', 'r', encoding='utf-8') as f:
    content = f.read()

replacements = [
    # 1. Confirm journee button
    (
        "wordCount >= 4\n                                         ? 'Confirmer ma journée'\n                                         : 'Écrivez pour confirmer'",
        "wordCount >= 4\n                                         ? (AppLocalizations.of(context)?.confirmMyJournee ?? 'Confirmer ma journée')\n                                         : 'Écrivez pour confirmer'"
    ),
    # 2. Rating note on fixed card bottom
    (
        "'Note: ${journee.note}',",
        "'${AppLocalizations.of(context)?.ratingPrefix ?? \"Note: \"}${journee.note}',"
    ),
    # 3. Tooltips in actions bar
    (
        "tooltip: 'Réagir',",
        "tooltip: AppLocalizations.of(context)?.react ?? 'Réagir',"
    ),
    (
        "tooltip: 'Commenter',",
        "tooltip: AppLocalizations.of(context)?.comment ?? 'Commenter',"
    ),
    (
        'showVipPromotionPopup(\n                                context,\n                                "Conseils de l\'IA",\n                              );',
        'showVipPromotionPopup(\n                                context,\n                                AppLocalizations.of(context)?.aiAdvice ?? "Conseils de l\'IA",\n                              );'
    ),
    (
        "tooltip:\n                              _isVip\n                                  ? 'Voir les conseils de l\\'IA'\n                                  : 'Fonctionnalité VIP',",
        "tooltip:\n                              _isVip\n                                  ? (AppLocalizations.of(context)?.seeAiAdvice ?? 'Voir les conseils de l\\'IA')\n                                  : (AppLocalizations.of(context)?.vipFeature ?? 'Fonctionnalité VIP'),"
    ),
    # 4. Empty message in _buildJourneeList & report
    (
        "return _buildEmptyMessage('Aucune journée disponible pour le moment.');",
        "return _buildEmptyMessage(AppLocalizations.of(context)?.noJourneesAvailable ?? 'Aucune journée disponible pour le moment.');"
    ),
    (
        "const PopupMenuItem(\n                                value: 'signaler',\n                                child: Text('Signaler'),\n                              ),",
        "PopupMenuItem(\n                                value: 'signaler',\n                                child: Text(AppLocalizations.of(context)?.report ?? 'Signaler'),\n                              ),"
    ),
    # 5. Souvenir temp default & valid journee error
    (
        "journee.displayContent.isNotEmpty ? journee.displayContent : 'Souvenir de ma journée',",
        "journee.displayContent.isNotEmpty ? journee.displayContent : (AppLocalizations.of(context)?.souvenirOfDay ?? 'Souvenir de ma journée'),"
    ),
    (
        "const SnackBar(content: Text('Erreur : Journée non valide'))",
        "SnackBar(content: Text(AppLocalizations.of(context)?.invalidJourneeError ?? 'Erreur : Journée non valide'))"
    ),
    (
        "showSnackBar(const SnackBar(content: Text('Vous devez être connecté')));",
        "showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)?.mustBeLoggedIn ?? 'Vous devez être connecté')));"
    ),
    # 6. Souvenir detail dialog
    (
        "tooltip: 'Modifier',\n                                    icon: Icon(\n                                      Icons.edit_outlined,",
        "tooltip: AppLocalizations.of(context)?.edit ?? 'Modifier',\n                                    icon: Icon(\n                                      Icons.edit_outlined,"
    ),
    (
        "tooltip: 'Signaler',\n                                    icon: const Icon(\n                                      Icons.flag_outlined,",
        "tooltip: AppLocalizations.of(context)?.report ?? 'Signaler',\n                                    icon: const Icon(\n                                      Icons.flag_outlined,"
    ),
    (
        "content: Text('Vous avez déjà modifié ce souvenir aujourd\\'hui.'),",
        "content: Text(AppLocalizations.of(context)?.alreadyModifiedSouvenirToday ?? 'Vous avez déjà modifié ce souvenir aujourd\\'hui.'),"
    ),
    # 7. Journee detail dialog
    (
        "tooltip: 'Modifier',\n                                    icon: Icon(\n                                      Icons.edit_outlined,\n                                      color:\n                                          isDark\n                                              ? Colors.blue.shade300\n                                              : Colors.blue,\n                                    ),\n                                    onPressed: () {\n                                      Navigator.of(ctx).pop();\n                                      _modifierJournee(journee);\n                                    },\n                                  )\n                                else\n                                  IconButton(\n                                    tooltip: 'Signaler',",
        "tooltip: AppLocalizations.of(context)?.edit ?? 'Modifier',\n                                    icon: Icon(\n                                      Icons.edit_outlined,\n                                      color:\n                                          isDark\n                                              ? Colors.blue.shade300\n                                              : Colors.blue,\n                                    ),\n                                    onPressed: () {\n                                      Navigator.of(ctx).pop();\n                                      _modifierJournee(journee);\n                                    },\n                                  )\n                                else\n                                  IconButton(\n                                    tooltip: AppLocalizations.of(context)?.report ?? 'Signaler',"
    ),
    (
        "'Note : ${journee.note}',",
        "'${AppLocalizations.of(context)?.ratingPrefix ?? \"Note : \"}${journee.note}',"
    ),
    (
        "content: Text('Vous avez déjà modifié cette journée aujourd\\'hui.'),",
        "content: Text(AppLocalizations.of(context)?.alreadyModifiedJourneeToday ?? 'Vous avez déjà modifié cette journée aujourd\\'hui.'),"
    ),
    # 8. Report dialog
    (
        "title: const Text('Signaler ce contenu'),",
        "title: Text(AppLocalizations.of(context)?.reportContent ?? 'Signaler ce contenu'),"
    ),
    (
        "const Text('Précisez la raison de votre signalement pour notre équipe de modération :'),",
        "Text(AppLocalizations.of(context)?.reportReasonPrompt ?? 'Précisez la raison de votre signalement pour notre équipe de modération :'),"
    ),
    (
        "hintText: 'Contenu inapproprié, spam, harcèlement...',",
        "hintText: AppLocalizations.of(context)?.reportReasonHint ?? 'Contenu inapproprié, spam, harcèlement...',"
    ),
    (
        "TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),",
        "TextButton(onPressed: () => Navigator.pop(ctx), child: Text(AppLocalizations.of(context)?.cancel ?? 'Annuler')),"
    ),
    (
        "child: const Text('Envoyer le signalement'),",
        "child: Text(AppLocalizations.of(context)?.sendReport ?? 'Envoyer le signalement'),"
    ),
    (
        "const SnackBar(\n            content: Text('Signalement transmis à la modération. Merci.'),",
        "SnackBar(\n            content: Text(AppLocalizations.of(context)?.reportSentSuccess ?? 'Signalement transmis à la modération. Merci.'),"
    ),
    (
        "SnackBar(content: Text('Erreur d\\'envoi : $e'), backgroundColor: Colors.red),",
        "SnackBar(content: Text('${AppLocalizations.of(context)?.sendError ?? \"Erreur d\\'envoi : \"}$e'), backgroundColor: Colors.red),"
    ),
    # 9. Delete souvenir
    (
        "const SnackBar(content: Text('Souvenir supprimé avec succès')),",
        "SnackBar(content: Text(AppLocalizations.of(context)?.souvenirDeletedSuccess ?? 'Souvenir supprimé avec succès')),"
    ),
    (
        "SnackBar(content: Text('Erreur lors de la suppression : $e')),",
        "SnackBar(content: Text('${AppLocalizations.of(context)?.deleteError ?? \"Erreur lors de la suppression : \"}$e')),"
    ),
    # 10. Similar journees dialog
    (
        "const SnackBar(content: Text(\"Vous n'êtes pas connecté.\")),",
        "SnackBar(content: Text(AppLocalizations.of(context)?.notLoggedIn ?? \"Vous n'êtes pas connecté.\")),"
    ),
    (
        "const SnackBar(\n          content: Text(\"Vous n'avez pas encore posté de journée aujourd'hui.\"),",
        "SnackBar(\n          content: Text(AppLocalizations.of(context)?.haventPostedJourneeToday ?? \"Vous n'avez pas encore posté de journée aujourd'hui.\"),"
    ),
    (
        "Text(\n                  \"Recherche de journées similaires...\",",
        "Text(\n                  AppLocalizations.of(context)?.searchingSimilarJournees ?? \"Recherche de journées similaires...\",",
    ),
    (
        "child: const Text(\"Annuler\"),",
        "child: Text(AppLocalizations.of(context)?.cancel ?? \"Annuler\"),"
    ),
    (
        "const SnackBar(\n          content: Text(\n            'Aucune journée similaire trouvée (basé sur les mots-clés et l\\'IA).',\n          ),",
        "SnackBar(\n          content: Text(\n            AppLocalizations.of(context)?.noSimilarJourneesFound ?? 'Aucune journée similaire trouvée (basé sur les mots-clés et l\\'IA).',\n          ),"
    ),
    (
        "title: const Text(\n            'Vos Journées Similaires',",
        "title: Text(\n            AppLocalizations.of(context)?.yourSimilarJournees ?? 'Vos Journées Similaires',",
    ),
    (
        "const Text(\n                    \"Journée d'aujourd'hui :\",",
        "Text(\n                    AppLocalizations.of(context)?.todayJournee ?? \"Journée d'aujourd'hui :\",",
    ),
    (
        "const Text(\n                    \"Journées similaires trouvées :\",",
        "Text(\n                    AppLocalizations.of(context)?.similarJourneesFound ?? \"Journées similaires trouvées :\",",
    ),
    (
        "child: const Text(\n                'Fermer',",
        "child: Text(\n                AppLocalizations.of(context)?.close ?? 'Fermer',",
    ),
    # 11. Delete journee
    (
        "const SnackBar(content: Text('Journée supprimée avec succès')),",
        "SnackBar(content: Text(AppLocalizations.of(context)?.journeeDeletedSuccess ?? 'Journée supprimée avec succès')),"
    ),
    # 12. Reposted souvenir & rating
    (
        "'Republié de ${souvenir.repostedFromUserName ?? 'un ami'}'",
        "'${AppLocalizations.of(context)?.repostedFrom ?? \"Republié de \"}${souvenir.repostedFromUserName ?? 'un ami'}'"
    ),
    (
        "'Note: ${souvenir.noteQualite}/100'",
        "'${AppLocalizations.of(context)?.ratingPrefix ?? \"Note: \"}${souvenir.noteQualite}/100'"
    ),
    # 13. Similar card in journey detail
    (
        "journee.texte1 ?? 'Aucun texte',",
        "journee.texte1 ?? (AppLocalizations.of(context)?.noText ?? 'Aucun texte'),"
    ),
    (
        "'Note: ${journee.note ?? 'N/A'}/100',",
        "'${AppLocalizations.of(context)?.ratingPrefix ?? \"Note: \"}${journee.note ?? 'N/A'}/100',"
    ),
    (
        "const Text(\n                                                   'Journées similaires :',",
        "Text(\n                                                   AppLocalizations.of(context)?.similarJourneesFound ?? 'Journées similaires :',"
    ),
    (
        "const Text(\n                                               \"Aucune journée similaire trouvée.\",",
        "Text(\n                                               AppLocalizations.of(context)?.noSimilarJourneesFound ?? \"Aucune journée similaire trouvée.\","
    ),
    (
        "? 'Mettre à jour'\n                                                       : 'Rechercher des journées similaires',",
        "? 'Mettre à jour'\n                                                       : (AppLocalizations.of(context)?.searchSimilarJournees ?? 'Rechercher des journées similaires'),"
    ),
    # 14. Comments Sheet
    (
        "content: Text('Erreur lors de l\\'envoi: $e'),",
        "content: Text('${AppLocalizations.of(context)?.sendError ?? \"Erreur lors de l\\'envoi: \"}$e'),"
    ),
    (
        "content: Text('Erreur lors de la suppression: $e'),",
        "content: Text('${AppLocalizations.of(context)?.deleteError ?? \"Erreur lors de la suppression: \"}$e'),"
    ),
    (
        "const SnackBar(\n        content: Text('Commentaire signalé à la modération.'),",
        "SnackBar(\n        content: Text(AppLocalizations.of(context)?.commentReportedSuccess ?? 'Commentaire signalé à la modération.'),"
    ),
    (
        "Text(\n                  'Commentaires',",
        "Text(\n                  AppLocalizations.of(context)?.comments ?? 'Commentaires',",
    ),
    (
        "Text(\n                      'Erreur de chargement.',",
        "Text(\n                      AppLocalizations.of(context)?.loadingError ?? 'Erreur de chargement.',",
    ),
    (
        "Text(\n                          'Aucun commentaire pour le moment.',",
        "Text(\n                          AppLocalizations.of(context)?.noCommentsYet ?? 'Aucun commentaire pour le moment.',",
    ),
    (
        "const PopupMenuItem(\n                                       value: 'delete',\n                                       child: Text(\n                                         'Supprimer',",
        "PopupMenuItem(\n                                       value: 'delete',\n                                       child: Text(\n                                         AppLocalizations.of(context)?.delete ?? 'Supprimer',",
    ),
    (
        "const PopupMenuItem(\n                                       value: 'report',\n                                       child: Text('Signaler'),\n                                     ),",
        "PopupMenuItem(\n                                       value: 'report',\n                                       child: Text(AppLocalizations.of(context)?.report ?? 'Signaler'),\n                                     ),",
    ),
    (
        "hintText: 'Ajouter un commentaire...',",
        "hintText: AppLocalizations.of(context)?.addCommentHint ?? 'Ajouter un commentaire...',"
    ),
    (
        "tooltip: 'Envoyer',",
        "tooltip: AppLocalizations.of(context)?.send ?? 'Envoyer',"
    ),
    # 15. Associated memories widget
    (
        "child: Text(\n                  'Souvenirs associés :',",
        "child: Text(\n                  AppLocalizations.of(context)?.associatedSouvenirs ?? 'Souvenirs associés :',"
    )
]

applied = 0
for idx, (old, new) in enumerate(replacements, 1):
    # Normalize CRLF vs LF
    norm_old = old.replace('\r\n', '\n')
    norm_content = content.replace('\r\n', '\n')
    if norm_old in norm_content:
        norm_content = norm_content.replace(norm_old, new.replace('\r\n', '\n'), 1)
        content = norm_content
        applied += 1
        print(f"[{idx}/{len(replacements)}] Applied replacement")
    else:
        print(f"[{idx}/{len(replacements)}] NOT FOUND: {repr(old[:50])}")

with open('lib/home_page.dart', 'w', encoding='utf-8') as f:
    f.write(content)

print(f"\nDone! Successfully applied {applied}/{len(replacements)} replacements.")
