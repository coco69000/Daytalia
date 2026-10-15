# -*- coding: utf-8 -*-
with open("lib/JourneeEnDirectPage_page.dart", "r", encoding="utf-8") as f:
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

old_d2 = "const Text('Standard', style: TextStyle(fontWeight: FontWeight.bold)),"
new_d2 = "Text(AppLocalizations.of(context)?.colorStandard ?? 'Standard', style: const TextStyle(fontWeight: FontWeight.bold)),"
content = content.replace(old_d2, new_d2)

old_d3 = "const Text('Premium', style: TextStyle(fontWeight: FontWeight.bold)),"
new_d3 = "Text(AppLocalizations.of(context)?.colorPremium ?? 'Premium', style: const TextStyle(fontWeight: FontWeight.bold)),"
content = content.replace(old_d3, new_d3)

old_d4 = "const Text(' (VIP)', style: TextStyle(fontSize: 12, color: Colors.grey)),"
new_d4 = "Text(AppLocalizations.of(context)?.vipBadge ?? ' (VIP)', style: const TextStyle(fontSize: 12, color: Colors.grey)),"
content = content.replace(old_d4, new_d4)

old_d5 = 'child: const Text("Suivre le paramètre global"),'
new_d5 = 'child: Text(AppLocalizations.of(context)?.postColorFollowGlobal ?? "Suivre le paramètre global"),'
content = content.replace(old_d5, new_d5)

# 3. Media bottom sheet
old_m1 = "title: const Text('Ajouter des photos'),"
new_m1 = "title: Text(AppLocalizations.of(context)?.addPhotosOption ?? 'Ajouter des photos'),"
content = content.replace(old_m1, new_m1)

old_m2 = 'SnackBar(content: Text("Erreur sélection photos: $e")),'
new_m2 = 'SnackBar(content: Text("${AppLocalizations.of(context)?.photosSelectError ?? "Erreur sélection photos :"} $e")),'
content = content.replace(old_m2, new_m2)

old_m3 = "title: const Text('Ajouter une vidéo (max 40 Mo, 60s max)'),"
new_m3 = "title: Text(AppLocalizations.of(context)?.addVideoOption ?? 'Ajouter une vidéo (max 40 Mo, 60s max)'),"
content = content.replace(old_m3, new_m3)

old_m4 = """          const SnackBar(
            content: Text("La vidéo est trop volumineuse (max 40 Mo)."),
          ),"""
new_m4 = """          SnackBar(
            content: Text(AppLocalizations.of(context)?.videoTooLargeError ?? "La vidéo est trop volumineuse (max 40 Mo)."),
          ),"""
content = content.replace(old_m4, new_m4)

old_m5 = """          SnackBar(
            content: Text("La vidéo dépasse la durée maximale autorisée de 60 secondes (${duration.inSeconds}s)."),
          ),"""
new_m5 = """          SnackBar(
            content: Text("${AppLocalizations.of(context)?.videoTooLongError ?? "La vidéo dépasse la durée maximale autorisée de 60 secondes"} (${duration.inSeconds}s)."),
          ),"""
content = content.replace(old_m5, new_m5)

old_m6 = 'SnackBar(content: Text("Erreur sélection vidéo: $e")),'
new_m6 = 'SnackBar(content: Text("${AppLocalizations.of(context)?.videoSelectError ?? "Erreur sélection vidéo :"} $e")),'
content = content.replace(old_m6, new_m6)

# 4. Speech recognition snackbars
old_s1 = 'const SnackBar(content: Text("Permission microphone refusée")),'
new_s1 = 'SnackBar(content: Text(AppLocalizations.of(context)?.micPermissionDenied ?? "Permission microphone refusée")),'
content = content.replace(old_s1, new_s1)

old_s2 = "SnackBar(content: Text('Erreur vocale: ${errorNotification.errorMsg}')),"
new_s2 = "SnackBar(content: Text('${AppLocalizations.of(context)?.voiceSpeechError ?? \\'Erreur vocale :\\'} ${errorNotification.errorMsg}')),"
content = content.replace(old_s2, new_s2)

old_s3 = "const SnackBar(content: Text('Reconnaissance vocale indisponible')),"
new_s3 = "SnackBar(content: Text(AppLocalizations.of(context)?.speechNotAvailable ?? 'Reconnaissance vocale indisponible')),"
content = content.replace(old_s3, new_s3)

# 5. AI improve
old_ai1 = """          const SnackBar(
            content: Text("Texte amélioré par l'IA ✨"),
          ),"""
new_ai1 = """          SnackBar(
            content: Text(AppLocalizations.of(context)?.textEnhancedByAI ?? "Texte amélioré par l'IA ✨"),
          ),"""
content = content.replace(old_ai1, new_ai1)

old_ai2 = 'SnackBar(content: Text("Erreur lors de l\'amélioration IA : $e"), backgroundColor: Colors.red),'
new_ai2 = 'SnackBar(content: Text("${AppLocalizations.of(context)?.textEnhanceError ?? \\"Erreur lors de l\'amélioration IA :\\"} $e"), backgroundColor: Colors.red),'
content = content.replace(old_ai2, new_ai2)

# 6. Auth & write prompt
old_au = "const SnackBar(content: Text('Vous devez être connecté')),"
new_au = "SnackBar(content: Text(AppLocalizations.of(context)?.mustBeLoggedIn ?? 'Vous devez être connecté')),"
content = content.replace(old_au, new_au)

old_wr = "const SnackBar(content: Text('Veuillez écrire quelque chose')),"
new_wr = "SnackBar(content: Text(AppLocalizations.of(context)?.pleaseWriteSomething ?? 'Veuillez écrire quelque chose')),"
content = content.replace(old_wr, new_wr)

# 7. Day saved & error
old_ds1 = "const SnackBar(content: Text('Journée enregistrée avec succès'), backgroundColor: Colors.green),"
new_ds1 = "SnackBar(content: Text(AppLocalizations.of(context)?.daySavedSuccessfully ?? 'Journée enregistrée avec succès'), backgroundColor: Colors.green),"
content = content.replace(old_ds1, new_ds1)

old_ds2 = "SnackBar(content: Text('Erreur lors de l\\'enregistrement : $e'), backgroundColor: Colors.red),"
new_ds2 = "SnackBar(content: Text('${AppLocalizations.of(context)?.saveError ?? \\'Erreur lors de l\\\\\\'enregistrement :\\'} $e'), backgroundColor: Colors.red),"
content = content.replace(old_ds2, new_ds2)

# 8. Title in AppBar
old_tt = "title: Text(widget.journeeToEdit == null ? 'Journée en direct' : 'Modifier la journée'),"
new_tt = "title: Text(widget.journeeToEdit == null ? (AppLocalizations.of(context)?.dayLiveTitle ?? 'Journée en direct') : (AppLocalizations.of(context)?.editDayTitle ?? 'Modifier la journée')),"
content = content.replace(old_tt, new_tt)

# 9. Tooltips
content = content.replace("tooltip: 'Ajouter photos / vidéos',", "tooltip: AppLocalizations.of(context)?.tooltipAddPhotosVideos ?? 'Ajouter photos / vidéos',")
content = content.replace("tooltip: 'Dictée vocale',", "tooltip: AppLocalizations.of(context)?.tooltipVoiceDictation ?? 'Dictée vocale',")
content = content.replace("tooltip: 'Couleur de la publication',", "tooltip: AppLocalizations.of(context)?.tooltipPostColor ?? 'Couleur de la publication',")

# 10. Public/Private toggle
old_pp = "Text(_estPublic ? 'Public' : 'Privé'),"
new_pp = "Text(_estPublic ? (AppLocalizations.of(context)?.publicLabel ?? 'Public') : (AppLocalizations.of(context)?.privateLabel ?? 'Privé')),"
content = content.replace(old_pp, new_pp)

# 11. Dictation in progress & finish
old_dp = 'Text(\n                        "Dictée en cours... Vous pouvez relire votre texte ci-dessus.",'
new_dp = 'Text(\n                        AppLocalizations.of(context)?.dictationInProgress ?? "Dictée en cours... Vous pouvez relire votre texte ci-dessus.",'
content = content.replace(old_dp, new_dp)

old_fn = 'child: const Text("Terminer", style: TextStyle(fontWeight: FontWeight.bold)),'
new_fn = 'child: Text(AppLocalizations.of(context)?.finishBtn ?? "Terminer", style: const TextStyle(fontWeight: FontWeight.bold)),'
content = content.replace(old_fn, new_fn)

# 12. Save button
old_sb = ": const Text('Enregistrer'),"
new_sb = ": Text(AppLocalizations.of(context)?.saveBtn ?? 'Enregistrer'),"
content = content.replace(old_sb, new_sb)

# 13. Video badge
old_vb = 'Text(\n                    "VIDÉO",'
new_vb = 'Text(\n                    AppLocalizations.of(context)?.videoBadge ?? "VIDÉO",'
content = content.replace(old_vb, new_vb)

with open("lib/JourneeEnDirectPage_page.dart", "w", encoding="utf-8") as f:
    f.write(content)

print("Updated JourneeEnDirectPage_page.dart successfully")
