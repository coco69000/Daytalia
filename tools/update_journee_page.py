# -*- coding: utf-8 -*-
with open("lib/journee_page.dart", "r", encoding="utf-8") as f:
    content = f.read()

# 1. Add import
old_import = "import 'package:flutter/material.dart';"
new_import = "import 'package:flutter/material.dart';\nimport 'l10n/app_localizations.dart';"
assert old_import in content, "old_import not found"
content = content.replace(old_import, new_import, 1)

# 2. Color dialog
old_d1 = "title: const Text('Couleur de cette publication'),"
new_d1 = "title: Text(AppLocalizations.of(context)?.postColorDialogTitle ?? 'Couleur de cette publication'),"
content = content.replace(old_d1, new_d1)

old_d2 = 'child: const Text("Suivre le paramètre global"),'
new_d2 = 'child: Text(AppLocalizations.of(context)?.postColorFollowGlobal ?? "Suivre le paramètre global"),'
content = content.replace(old_d2, new_d2)

# 3. More emojis dialog
old_ed = "title: const Text('Plus d\\'emojis'),"
new_ed = "title: Text(AppLocalizations.of(context)?.moreEmojisDialogTitle ?? \"Plus d'emojis\"),"
content = content.replace(old_ed, new_ed)

old_cl = "child: const Text('Fermer'),"
new_cl = "child: Text(AppLocalizations.of(context)?.closeBtn ?? 'Fermer'),"
content = content.replace(old_cl, new_cl)

# 4. Media bottom sheet
old_m1 = "title: const Text('Ajouter des photos'),"
new_m1 = "title: Text(AppLocalizations.of(context)?.addPhotosOption ?? 'Ajouter des photos'),"
content = content.replace(old_m1, new_m1)

old_m2 = 'SnackBar(content: Text("Erreur sélection photos: $e")),'
new_m2 = 'SnackBar(content: Text("${AppLocalizations.of(context)?.photosSelectError ?? "Erreur sélection photos :"} $e")),'
content = content.replace(old_m2, new_m2)

old_m3 = "title: const Text('Ajouter une vidéo (max 40 Mo, 60s max)'),"
new_m3 = "title: Text(AppLocalizations.of(context)?.addVideoOption ?? 'Ajouter une vidéo (max 40 Mo, 60s max)'),"
content = content.replace(old_m3, new_m3)

old_m4 = """        const SnackBar(
          content: Text("La vidéo est trop volumineuse (max 40 Mo)."),
        ),"""
new_m4 = """        SnackBar(
          content: Text(AppLocalizations.of(context)?.videoTooLargeError ?? "La vidéo est trop volumineuse (max 40 Mo)."),
        ),"""
content = content.replace(old_m4, new_m4)

old_m5 = """        SnackBar(
          content: Text("La vidéo dépasse la durée maximale autorisée de 60 secondes (${duration.inSeconds}s)."),
        ),"""
new_m5 = """        SnackBar(
          content: Text("${AppLocalizations.of(context)?.videoTooLongError ?? "La vidéo dépasse la durée maximale autorisée de 60 secondes"} (${duration.inSeconds}s)."),
        ),"""
content = content.replace(old_m5, new_m5)

old_m6 = 'SnackBar(content: Text("Erreur sélection vidéo: $e")),'
new_m6 = 'SnackBar(content: Text("${AppLocalizations.of(context)?.videoSelectError ?? "Erreur sélection vidéo :"} $e")),'
content = content.replace(old_m6, new_m6)

# 5. Microphone and speech
old_s1 = 'const SnackBar(content: Text("Permission microphone refusée")),'
new_s1 = 'SnackBar(content: Text(AppLocalizations.of(context)?.micPermissionDenied ?? "Permission microphone refusée")),'
content = content.replace(old_s1, new_s1)

old_s2 = "SnackBar(content: Text('Erreur vocale: ${errorNotification.errorMsg}')),"
new_s2 = "SnackBar(content: Text('${AppLocalizations.of(context)?.voiceSpeechError ?? \"Erreur vocale :\"} ${errorNotification.errorMsg}')),"
content = content.replace(old_s2, new_s2)

old_s3 = "const SnackBar(content: Text('Reconnaissance vocale indisponible')),"
new_s3 = "SnackBar(content: Text(AppLocalizations.of(context)?.speechNotAvailable ?? 'Reconnaissance vocale indisponible')),"
content = content.replace(old_s3, new_s3)

# 6. AI enhancement
old_ai1 = 'const SnackBar(content: Text("Texte amélioré par l\'IA ✨"), backgroundColor: Colors.green),'
new_ai1 = 'SnackBar(content: Text(AppLocalizations.of(context)?.textEnhancedByAI ?? "Texte amélioré par l\'IA ✨"), backgroundColor: Colors.green),'
content = content.replace(old_ai1, new_ai1)

old_ai2 = 'SnackBar(content: Text("Erreur lors de l\'amélioration IA : $e"), backgroundColor: Colors.red),'
new_ai2 = 'SnackBar(content: Text("${AppLocalizations.of(context)?.textEnhanceError ?? \"Erreur lors de l\'amélioration IA :\"} $e"), backgroundColor: Colors.red),'
content = content.replace(old_ai2, new_ai2)

# 7. Analysis & saving snackbars
old_w10 = """        const SnackBar(
          content: Text('Veuillez écrire au moins 10 mots pour analyser la journée.'),
        ),"""
new_w10 = """        SnackBar(
          content: Text(AppLocalizations.of(context)?.writeMin10WordsToAnalyze ?? 'Veuillez écrire au moins 10 mots pour analyser la journée.'),
        ),"""
content = content.replace(old_w10, new_w10)

old_es = """        SnackBar(
          content: Text('Erreur lors de l\\'analyse ou l\\'enregistrement : $e'),
        ),"""
new_es = """        SnackBar(
          content: Text('${AppLocalizations.of(context)?.analysisOrSaveError ?? \"Erreur lors de l\'analyse ou l\'enregistrement :\"} $e'),
        ),"""
content = content.replace(old_es, new_es)

old_au = ').showSnackBar(const SnackBar(content: Text(\'Vous devez être connecté\')));'
new_au = ').showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)?.mustBeLoggedIn ?? \'Vous devez être connecté\')));'
content = content.replace(old_au, new_au)

old_ws = """        const SnackBar(
          content: Text(
            'Veuillez écrire quelque chose, ajouter une image, une vidéo, un emoji ou une note manuelle.',
          ),
        ),"""
new_ws = """        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.writeSomethingPrompt ??
            'Veuillez écrire quelque chose, ajouter une image, une vidéo, un emoji ou une note manuelle.',
          ),
        ),"""
content = content.replace(old_ws, new_ws)

old_sv1 = """        const SnackBar(
          content: Text('Journée enregistrée !'),
        ),"""
new_sv1 = """        SnackBar(
          content: Text(AppLocalizations.of(context)?.daySavedSuccess ?? 'Journée enregistrée !'),
        ),"""
content = content.replace(old_sv1, new_sv1)

old_sv2 = """        SnackBar(
          content: Text('Erreur lors de l\\'enregistrement : $e'),
        ),"""
new_sv2 = """        SnackBar(
          content: Text('${AppLocalizations.of(context)?.saveError ?? \"Erreur lors de l\'enregistrement :\"} $e'),
        ),"""
content = content.replace(old_sv2, new_sv2)

# 8. Finish button in listening banner
old_fn = 'child: const Text("Terminer", style: TextStyle(fontSize: 12)),'
new_fn = 'child: Text(AppLocalizations.of(context)?.finishBtn ?? "Terminer", style: const TextStyle(fontSize: 12)),'
content = content.replace(old_fn, new_fn)

# 9. Tooltips
content = content.replace("tooltip: 'Dictée vocale',", "tooltip: AppLocalizations.of(context)?.tooltipVoiceDictation ?? 'Dictée vocale',")
content = content.replace("tooltip: 'Ajouter photos / vidéos',", "tooltip: AppLocalizations.of(context)?.tooltipAddPhotosVideos ?? 'Ajouter photos / vidéos',")
content = content.replace("tooltip: 'Masquer du texte',", "tooltip: AppLocalizations.of(context)?.tooltipHideText ?? 'Masquer du texte',")
content = content.replace("tooltip: 'Couleur de la publication',", "tooltip: AppLocalizations.of(context)?.tooltipPostColor ?? 'Couleur de la publication',")

# 10. Manual note
old_mn1 = """              Text(
                'Note manuelle : ${_manualProgress.round()}/100',"""
new_mn1 = """              Text(
                '${AppLocalizations.of(context)?.manualNoteLabel ?? "Note manuelle :"} ${_manualProgress.round()}/100',"""
content = content.replace(old_mn1, new_mn1)

old_mn2 = """                child: const Text(
                  'Annuler',
                  style: TextStyle(color: Colors.red),
                ),"""
new_mn2 = """                child: Text(
                  AppLocalizations.of(context)?.cancelBtn ?? 'Annuler',
                  style: const TextStyle(color: Colors.red),
                ),"""
content = content.replace(old_mn2, new_mn2)

old_mn3 = """        label: Text(
          _manualNoteSelected
              ? 'Note Manuelle: ${_manualProgress.round()}/100'
              : "Note Manuelle",
        ),"""
new_mn3 = """        label: Text(
          _manualNoteSelected
              ? '${AppLocalizations.of(context)?.manualNoteLabel ?? "Note Manuelle :"} ${_manualProgress.round()}/100'
              : (AppLocalizations.of(context)?.manualNoteButton ?? "Note Manuelle"),
        ),"""
content = content.replace(old_mn3, new_mn3)

# 11. Post as souvenir
old_ps1 = """            const Flexible(
              child: Text(
                "Poster en tant que souvenir",
                overflow: TextOverflow.ellipsis,
              ),
            ),"""
new_ps1 = """            Flexible(
              child: Text(
                AppLocalizations.of(context)?.postAsSouvenir ?? "Poster en tant que souvenir",
                overflow: TextOverflow.ellipsis,
              ),
            ),"""
content = content.replace(old_ps1, new_ps1)

old_ps2 = """        subtitle: !hasRealContent
            ? const Text(
                "Écrivez au moins 10 mots ou ajoutez un média pour activer.",
                style: TextStyle(color: Colors.redAccent, fontSize: 12),
              )
            : Text(
                "Option réservée aux membres VIP.",
                style: TextStyle(
                  color: isDarkMode ? Colors.amber.shade300 : Colors.amber.shade900,
                  fontSize: 12,
                ),
              ),"""
new_ps2 = """        subtitle: !hasRealContent
            ? Text(
                AppLocalizations.of(context)?.min10WordsOrMediaToActivate ?? "Écrivez au moins 10 mots ou ajoutez un média pour activer.",
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              )
            : Text(
                AppLocalizations.of(context)?.vipOnlyOption ?? "Option réservée aux membres VIP.",
                style: TextStyle(
                  color: isDarkMode ? Colors.amber.shade300 : Colors.amber.shade900,
                  fontSize: 12,
                ),
              ),"""
content = content.replace(old_ps2, new_ps2)

# 12. Save buttons
old_sb1 = "child: Text(hasEnoughWords ? 'Enregistrer sans note IA' : 'Min. 10 mots requis'),"
new_sb1 = "child: Text(hasEnoughWords ? (AppLocalizations.of(context)?.saveWithoutAINote ?? 'Enregistrer sans note IA') : (AppLocalizations.of(context)?.min10WordsRequired ?? 'Min. 10 mots requis')),"
content = content.replace(old_sb1, new_sb1)

old_sb2 = "child: const Text('Analyser et noter avec IA'),"
new_sb2 = "child: Text(AppLocalizations.of(context)?.analyzeAndRateWithAI ?? 'Analyser et noter avec IA'),"
content = content.replace(old_sb2, new_sb2)

old_sb3 = """          child: Text(
            !hasEnoughWords
                ? 'Écrivez au moins 10 mots pour enregistrer'
                : 'Enregistrer',
          ),"""
new_sb3 = """          child: Text(
            !hasEnoughWords
                ? (AppLocalizations.of(context)?.writeAtLeast10WordsToSave ?? 'Écrivez au moins 10 mots pour enregistrer')
                : (AppLocalizations.of(context)?.saveBtn ?? 'Enregistrer'),
          ),"""
content = content.replace(old_sb3, new_sb3)

# 13. Mask text dialog 1
old_mt1 = """                    Text(
                      'Cacher ce texte à :',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (friends.isEmpty)
                      Text(
                        'Aucun ami trouvé.',"""
new_mt1 = """                    Text(
                      AppLocalizations.of(context)?.hideThisTextTo ?? 'Cacher ce texte à :',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (friends.isEmpty)
                      Text(
                        AppLocalizations.of(context)?.noFriendsFound ?? 'Aucun ami trouvé.',"""
content = content.replace(old_mt1, new_mt1)

old_mt2 = "label: const Text('Supprimer le masquage'),"
new_mt2 = "label: Text(AppLocalizations.of(context)?.deleteMasking ?? 'Supprimer le masquage'),"
content = content.replace(old_mt2, new_mt2)

old_mt3 = """                TextButton(
                  child: Text(
                    'Annuler',
                    style: TextStyle(
                      color: isDarkMode ? Colors.white70 : Colors.grey,
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                  child: const Text(
                    'Confirmer',
                    style: TextStyle(color: Colors.white),
                  ),"""
new_mt3 = """                TextButton(
                  child: Text(
                    AppLocalizations.of(context)?.cancelBtn ?? 'Annuler',
                    style: TextStyle(
                      color: isDarkMode ? Colors.white70 : Colors.grey,
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                  child: Text(
                    AppLocalizations.of(context)?.confirmBtn ?? 'Confirmer',
                    style: const TextStyle(color: Colors.white),
                  ),"""
content = content.replace(old_mt3, new_mt3)

old_mt4 = """                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Sélectionnez au moins un ami'),
                        ),
                      );"""
new_mt4 = """                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(AppLocalizations.of(context)?.selectAtLeastOneFriend ?? 'Sélectionnez au moins un ami'),
                        ),
                      );"""
content = content.replace(old_mt4, new_mt4)

# 14. Mask text dialog 2
old_mt5 = """        const SnackBar(
          content: Text(
            'Veuillez sélectionner du texte à masquer dans l\\'éditeur',
          ),
        ),"""
new_mt5 = """        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.selectTextToHidePrompt ??
            'Veuillez sélectionner du texte à masquer dans l\\'éditeur',
          ),
        ),"""
content = content.replace(old_mt5, new_mt5)

old_mt6 = ').showSnackBar(const SnackBar(content: Text(\'La sélection est vide\')));'
new_mt6 = ').showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)?.selectionIsEmpty ?? \'La sélection est vide\')));'
content = content.replace(old_mt6, new_mt6)

old_mt7 = """              title: Text(
                existingDetail != null
                    ? 'Modifier les amis'
                    : 'Sélectionner les amis',"""
new_mt7 = """              title: Text(
                existingDetail != null
                    ? (AppLocalizations.of(context)?.editFriends ?? 'Modifier les amis')
                    : (AppLocalizations.of(context)?.selectFriends ?? 'Sélectionner les amis'),"""
content = content.replace(old_mt7, new_mt7)

old_mt8 = """                    Text(
                      'Texte masqué : "$selectedText"',"""
new_mt8 = """                    Text(
                      '${AppLocalizations.of(context)?.hiddenTextLabel ?? "Texte masqué :"} \"$selectedText\"',"""
content = content.replace(old_mt8, new_mt8)

old_mt9 = """                    Text(
                      'Cacher ce texte à :',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...friends.isEmpty
                        ? [
                          Text(
                            'Aucun ami trouvé.',"""
new_mt9 = """                    Text(
                      AppLocalizations.of(context)?.hideThisTextTo ?? 'Cacher ce texte à :',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...friends.isEmpty
                        ? [
                          Text(
                            AppLocalizations.of(context)?.noFriendsFound ?? 'Aucun ami trouvé.',"""
content = content.replace(old_mt9, new_mt9)

old_mt10 = """                TextButton(
                  child: const Text(
                    'Annuler',
                    style: TextStyle(color: Colors.red),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                ElevatedButton(
                  child: const Text(
                    'Confirmer',
                    style: TextStyle(color: Colors.white),
                  ),"""
new_mt10 = """                TextButton(
                  child: Text(
                    AppLocalizations.of(context)?.cancelBtn ?? 'Annuler',
                    style: const TextStyle(color: Colors.red),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                ElevatedButton(
                  child: Text(
                    AppLocalizations.of(context)?.confirmBtn ?? 'Confirmer',
                    style: const TextStyle(color: Colors.white),
                  ),"""
content = content.replace(old_mt10, new_mt10)

old_mt11 = """                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Veuillez sélectionner au moins un ami',
                          ),
                        ),
                      );"""
new_mt11 = """                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            AppLocalizations.of(context)?.pleaseSelectAtLeastOneFriend ??
                            'Veuillez sélectionner au moins un ami',
                          ),
                        ),
                      );"""
content = content.replace(old_mt11, new_mt11)

with open("lib/journee_page.dart", "w", encoding="utf-8") as f:
    f.write(content)

print("Updated journee_page.dart successfully")
