# -*- coding: utf-8 -*-
path = r"lib/autobiographie_page.dart"
with open(path, "r", encoding="utf-8") as f:
    content = f.read()

# Add import
if "app_localizations.dart" not in content:
    content = "import 'l10n/app_localizations.dart';\n" + content

replacements = [
    (
        "title: const Text('Mon Autobiographie'),",
        "title: Text(AppLocalizations.of(context)?.myAutobiographyTitle ?? 'Mon Autobiographie'),"
    ),
    (
        "tooltip: 'Exporter (PDF / Word)',",
        "tooltip: AppLocalizations.of(context)?.exportAutobiographyTooltip ?? 'Exporter (PDF / Word)',"
    ),
    (
        "tooltip: _showThemesView ? 'Voir les chapitres' : 'Voir les thèmes',",
        "tooltip: _showThemesView ? (AppLocalizations.of(context)?.viewChaptersTooltip ?? 'Voir les chapitres') : (AppLocalizations.of(context)?.viewThemesTooltip ?? 'Voir les thèmes'),"
    ),
    (
        "Text(\n                'Visibilité : ',",
        "Text(\n                AppLocalizations.of(context)?.visibilityLabel ?? 'Visibilité : ',"
    ),
    (
        "Text(\n                _isAutobiographiePublic ? 'Public' : 'Privé',",
        "Text(\n                _isAutobiographiePublic ? (AppLocalizations.of(context)?.publicPost ?? 'Public') : (AppLocalizations.of(context)?.privatePost ?? 'Privé'),"
    ),
    (
        "const Text(\n                'Aucun thème biographique',",
        "Text(\n                AppLocalizations.of(context)?.themeTreeEmptyTitle ?? 'Aucun thème biographique',"
    ),
    (
        "Text(\n                \"Écris des journées pour que l'IA crée automatiquement ton arborescence.\",",
        "Text(\n                AppLocalizations.of(context)?.themeTreeEmptySubtitle ?? \"Écris des journées pour que l'IA crée automatiquement ton arborescence.\","
    ),
    (
        "Text(\n                    'Chapitre $num',",
        "Text(\n                    '${AppLocalizations.of(context)?.chapterTitle ?? 'Chapitre'} $num',"
    ),
    (
        "tooltip: isEditMode ? 'Sauvegarder' : 'Éditer manuellement',",
        "tooltip: isEditMode ? (AppLocalizations.of(context)?.saveChapterTooltip ?? 'Sauvegarder') : (AppLocalizations.of(context)?.editManuallyTooltip ?? 'Éditer manuellement'),"
    ),
    (
        "tooltip: 'Annuler',",
        "tooltip: AppLocalizations.of(context)?.cancelBtn ?? 'Annuler',"
    ),
    (
        "tooltip: 'Lire en plein écran',",
        "tooltip: AppLocalizations.of(context)?.readFullScreenTooltip ?? 'Lire en plein écran',"
    ),
    (
        "const Chip(\n                            label: Text(\n                              'Tous les thèmes',",
        "Chip(\n                            label: Text(\n                              AppLocalizations.of(context)?.allThemesRadio ?? 'Tous les thèmes',"
    ),
    (
        "label: const Text('Insérer une image au curseur'),",
        "label: Text(AppLocalizations.of(context)?.insertImageAtCursor ?? 'Insérer une image au curseur'),"
    ),
    (
        "appBar: AppBar(title: const Text('Mode Lecture')),",
        "appBar: AppBar(title: Text(AppLocalizations.of(context)?.readingModeTitle ?? 'Mode Lecture')),"
    ),
    (
        "Text('Chapitre $num', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),",
        "Text('${AppLocalizations.of(context)?.chapterTitle ?? 'Chapitre'} $num', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),"
    ),
    (
        "const SnackBar(content: Text('Aucun chapitre rédigé à exporter.')),",
        "SnackBar(content: Text(AppLocalizations.of(context)?.noChaptersToExport ?? 'Aucun chapitre rédigé à exporter.')),"
    ),
    (
        "title: const Text('Format PDF (Imprimable / Livre)'),",
        "title: Text(AppLocalizations.of(context)?.exportPdfOption ?? 'Format PDF (Imprimable / Livre)'),"
    ),
    (
        "title: const Text('Format Microsoft Word (.docx)'),",
        "title: Text(AppLocalizations.of(context)?.exportDocxOption ?? 'Format Microsoft Word (.docx)'),"
    ),
    (
        "const SnackBar(\n          content: Text('Aucune photo trouvée dans vos publications.'),\n        ),",
        "SnackBar(\n          content: Text(AppLocalizations.of(context)?.noPhotosFoundInPosts ?? 'Aucune photo trouvée dans vos publications.'),\n        ),"
    ),
    (
        "title: const Text('Tous les thèmes'),\n              subtitle: const Text('Utilise l\\'ensemble des récits'),",
        "title: Text(AppLocalizations.of(context)?.allThemesRadio ?? 'Tous les thèmes'),\n              subtitle: Text(AppLocalizations.of(context)?.allThemesSubtitle ?? 'Utilise l\\'ensemble des récits'),"
    ),
    (
        "title: const Text('Thèmes spécifiques'),\n              subtitle: const Text('Cochez les thèmes à inclure'),",
        "title: Text(AppLocalizations.of(context)?.specificThemesRadio ?? 'Thèmes spécifiques'),\n              subtitle: Text(AppLocalizations.of(context)?.specificThemesSubtitle ?? 'Cochez les thèmes à inclure'),"
    ),
    (
        "title: const Text('Instruction libre / personnalisée'),\n              subtitle: const Text('Sélection intelligente par IA'),",
        "title: Text(AppLocalizations.of(context)?.customInstructionRadio ?? 'Instruction libre / personnalisée'),\n              subtitle: Text(AppLocalizations.of(context)?.customInstructionSubtitle ?? 'Sélection intelligente par IA'),"
    ),
    (
        "hintText: 'Ex: Insiste sur mes années d\\'études...',",
        "hintText: AppLocalizations.of(context)?.customInstructionHint ?? 'Ex: Insiste sur mes années d\\'études...',"
    ),
    (
        "child: const Text('Réécrire sélection'),",
        "child: Text(AppLocalizations.of(context)?.rewriteSelectionBtn ?? 'Réécrire sélection'),"
    ),
    (
        "child: const Text('Compléter'),",
        "child: Text(AppLocalizations.of(context)?.completeChapterBtn ?? 'Compléter'),"
    ),
    (
        "child: Text(widget.chapterExists ? 'Régénérer' : 'Générer'),",
        "child: Text(widget.chapterExists ? (AppLocalizations.of(context)?.regenerateChapterBtn ?? 'Régénérer') : (AppLocalizations.of(context)?.generateChapterBtn ?? 'Générer')),"
    ),
    (
        "content: Text('Chapitre $chapterNumber rédigé avec succès !'),",
        "content: Text('${AppLocalizations.of(context)?.chapterTitle ?? 'Chapitre'} $chapterNumber ${AppLocalizations.of(context)?.chapterGeneratedSuccess ?? 'rédigé avec succès !'}'),"
    )
]

for old, new in replacements:
    if old in content:
        content = content.replace(old, new)
    else:
        print(f"Warning: pattern not found: {old[:40]}...")

with open(path, "w", encoding="utf-8") as f:
    f.write(content)

print("Updated autobiographie_page.dart successfully")
