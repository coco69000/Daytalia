# -*- coding: utf-8 -*-
with open("lib/souvenir_page.dart", "r", encoding="utf-8") as f:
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

# 3. Limit reached card
old_l1 = 'Text(\n                  "Limite quotidienne atteinte",'
new_l1 = 'Text(\n                  AppLocalizations.of(context)?.dailyLimitReachedTitle ?? "Limite quotidienne atteinte",'
content = content.replace(old_l1, new_l1)

old_l2 = 'Text(\n              "L\'analyse de ce souvenir pour votre autobiographie ne sera pas prise en compte.",'
new_l2 = 'Text(\n              AppLocalizations.of(context)?.dailyLimitReachedSouvenirDesc ?? "L\'analyse de ce souvenir pour votre autobiographie ne sera pas prise en compte.",'
content = content.replace(old_l2, new_l2)

old_l3 = 'child: Text("En savoir plus", style: TextStyle(color: Colors.amber.shade900)),'
new_l3 = 'child: Text(AppLocalizations.of(context)?.learnMoreBtn ?? "En savoir plus", style: TextStyle(color: Colors.amber.shade900)),'
content = content.replace(old_l3, new_l3)

old_l4 = 'child: const Text("Devenir VIP"),'
new_l4 = 'child: Text(AppLocalizations.of(context)?.becomeVipBtn ?? "Devenir VIP"),'
content = content.replace(old_l4, new_l4)

# 4. Analysis dialog
old_ad1 = 'title: const Text("Analyse des souvenirs"),'
new_ad1 = 'title: Text(AppLocalizations.of(context)?.souvenirAnalysisDialogTitle ?? "Analyse des souvenirs"),'
content = content.replace(old_ad1, new_ad1)

old_ad2 = """        content: const Text(
            "Chaque jour, votre premier souvenir est analysé par notre IA pour enrichir automatiquement votre autobiographie et affiner votre niveau de vie.\\n\\n"
                "Les membres VIP bénéficient de l'analyse de TOUS leurs souvenirs, sans limite quotidienne."
        ),"""
new_ad2 = """        content: Text(
            AppLocalizations.of(context)?.souvenirAnalysisDialogContent ??
            "Chaque jour, votre premier souvenir est analysé par notre IA pour enrichir automatiquement votre autobiographie et affiner votre niveau de vie.\\n\\n"
                "Les membres VIP bénéficient de l'analyse de TOUS leurs souvenirs, sans limite quotidienne."
        ),"""
content = content.replace(old_ad2, new_ad2)

old_ad3 = 'child: const Text("Compris"),'
new_ad3 = 'child: Text(AppLocalizations.of(context)?.understoodBtn ?? "Compris"),'
content = content.replace(old_ad3, new_ad3)

# 5. SnackBars
old_sb1 = 'ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Erreur lors de la sélection d\'images: $e")));'
new_sb1 = 'final errPrefix = AppLocalizations.of(context)?.imageSelectionError ?? "Erreur lors de la sélection d\'images :"; ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("$errPrefix $e")));'
content = content.replace(old_sb1, new_sb1)

old_sb2 = 'const SnackBar(content: Text("Vous n\'êtes pas connecté.")),'
new_sb2 = 'SnackBar(content: Text(AppLocalizations.of(context)?.youAreNotConnected ?? "Vous n\'êtes pas connecté.")),'
content = content.replace(old_sb2, new_sb2)

old_sb3 = "const SnackBar(content: Text('Éléments intéressants extraits pour aujourd\\'hui !')),"
new_sb3 = "SnackBar(content: Text(AppLocalizations.of(context)?.interestingElementsExtracted ?? 'Éléments intéressants extraits pour aujourd\\'hui !')),"
content = content.replace(old_sb3, new_sb3)

old_sb4 = """        content: const Text('Limite quotidienne atteinte pour l\\'extraction d\\'éléments. Devenez VIP pour un accès illimité !'),"""
new_sb4 = """        content: Text(AppLocalizations.of(context)?.dailyLimitExtractionVipPrompt ?? 'Limite quotidienne atteinte pour l\\'extraction d\\'éléments. Devenez VIP pour un accès illimité !'),"""
content = content.replace(old_sb4, new_sb4)

old_sb5 = "const SnackBar(content: Text('Souvenir sauvegardé !'), backgroundColor: Colors.green)"
new_sb5 = "SnackBar(content: Text(AppLocalizations.of(context)?.souvenirSavedSuccess ?? 'Souvenir sauvegardé !'), backgroundColor: Colors.green)"
content = content.replace(old_sb5, new_sb5)

old_sb6 = """    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la sauvegarde : $e'),
        ),
      );"""
new_sb6 = """    } catch (e) {
      final errPrefix = AppLocalizations.of(context)?.saveError ?? "Erreur lors de l'enregistrement :";
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$errPrefix $e'),
        ),
      );"""
content = content.replace(old_sb6, new_sb6)

# 6. _getQualiteLabel
old_ql = """  String _getQualiteLabel(SouvenirQualite qualite) {
    switch (qualite) {
      case SouvenirQualite.nostalgie: return "Nostalgie";
      case SouvenirQualite.jamaisOublie: return "Jamais Oublié";
      case SouvenirQualite.bonheur: return "Bonheur";
    }
  }"""
new_ql = """  String _getQualiteLabel(SouvenirQualite qualite) {
    final l10n = AppLocalizations.of(context);
    switch (qualite) {
      case SouvenirQualite.nostalgie: return l10n?.qualiteNostalgie ?? "Nostalgie";
      case SouvenirQualite.jamaisOublie: return l10n?.qualiteJamaisOublie ?? "Jamais Oublié";
      case SouvenirQualite.bonheur: return l10n?.qualiteBonheur ?? "Bonheur";
    }
  }"""
content = content.replace(old_ql, new_ql)

# 7. Form labels
old_f1 = 'labelText: "Que s\'est-il passé ?",\n                          labelStyle: TextStyle(color: theme.colorScheme.primary),'
new_f1 = 'labelText: AppLocalizations.of(context)?.whatHappenedLabel ?? "Que s\'est-il passé ?",\n                          labelStyle: TextStyle(color: theme.colorScheme.primary),'
content = content.replace(old_f1, new_f1)

old_f2 = 'hintText: "Décrivez ce moment précieux (tapez @ pour mentionner)...",'
new_f2 = 'hintText: AppLocalizations.of(context)?.describePreciousMomentHint ?? "Décrivez ce moment précieux (tapez @ pour mentionner)...",'
content = content.replace(old_f2, new_f2)

old_f3 = "const Text('Date', style: TextStyle(fontSize: 13)),"
new_f3 = "Text(AppLocalizations.of(context)?.dateLabel ?? 'Date', style: const TextStyle(fontSize: 13)),"
content = content.replace(old_f3, new_f3)

old_f4 = "const Text('Qualité', style: TextStyle(fontSize: 13)),"
new_f4 = "Text(AppLocalizations.of(context)?.qualityLabel ?? 'Qualité', style: const TextStyle(fontSize: 13)),"
content = content.replace(old_f4, new_f4)

old_f5 = "const Text('Intensité', style: TextStyle(fontSize: 13)),"
new_f5 = "Text(AppLocalizations.of(context)?.intensityLabel ?? 'Intensité', style: const TextStyle(fontSize: 13)),"
content = content.replace(old_f5, new_f5)

old_f6 = "label: Text(_isLoading ? 'Sauvegarde...' : 'Sauvegarder le Souvenir'),"
new_f6 = "label: Text(_isLoading ? (AppLocalizations.of(context)?.savingProgress ?? 'Sauvegarde...') : (AppLocalizations.of(context)?.saveSouvenirBtn ?? 'Sauvegarder le Souvenir')),"
content = content.replace(old_f6, new_f6)

old_f7 = "tooltip: 'Couleur de la publication',"
new_f7 = "tooltip: AppLocalizations.of(context)?.tooltipPostColor ?? 'Couleur de la publication',"
content = content.replace(old_f7, new_f7)

old_f8 = 'const Text(\n                              "Photos du souvenir",\n                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),'
new_f8 = 'Text(\n                              AppLocalizations.of(context)?.souvenirPhotosLabel ?? "Photos du souvenir",\n                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),'
content = content.replace(old_f8, new_f8)

old_f9 = 'child: Text("Aucune photo ajoutée.", style: TextStyle(color: isDarkMode ? Colors.white54 : Colors.grey.shade500, fontStyle: FontStyle.italic)),'
new_f9 = 'child: Text(AppLocalizations.of(context)?.noPhotoAdded ?? "Aucune photo ajoutée.", style: TextStyle(color: isDarkMode ? Colors.white54 : Colors.grey.shade500, fontStyle: FontStyle.italic)),'
content = content.replace(old_f9, new_f9)

old_f10 = 'label: const Text("Ajouter des photos"),'
new_f10 = 'label: Text(AppLocalizations.of(context)?.addPhotosOption ?? "Ajouter des photos"),'
content = content.replace(old_f10, new_f10)

with open("lib/souvenir_page.dart", "w", encoding="utf-8") as f:
    f.write(content)

print("Updated souvenir_page.dart successfully")
