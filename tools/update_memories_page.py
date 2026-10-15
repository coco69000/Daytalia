# -*- coding: utf-8 -*-
path = r"lib/memories_page.dart"
with open(path, "r", encoding="utf-8") as f:
    content = f.read()

# Add import
if "app_localizations.dart" not in content:
    content = "import 'l10n/app_localizations.dart';\n" + content

replacements = [
    (
        "title: Text(\n                  'Choisir un(e) ${widget.pinItemType} à épingler',",
        "title: Text(\n                  '${AppLocalizations.of(context)?.selectItemToPin ?? 'Sélectionnez un élément à épingler'} (${widget.pinItemType})',"
    ),
    (
        "content: Text(\"Il n'y a rien à épingler pour cette date.\")",
        "content: Text(AppLocalizations.of(context)?.nothingToPinForDate ?? \"Il n'y a rien à épingler pour cette date.\")"
    ),
    (
        "content: Text(\n          'Analyse IA en cours...',",
        "content: Text(\n          AppLocalizations.of(context)?.aiAnalysisInProgress ?? 'Analyse IA en cours...',"
    ),
    (
        "const SnackBar(\n            content: Text('Aucune donnée à analyser pour ce mois.'),\n          )",
        "SnackBar(\n            content: Text(AppLocalizations.of(context)?.noDataToAnalyzeMonth ?? 'Aucune donnée à analyser pour ce mois.'),\n          )"
    ),
    (
        "widget.isPinningMode\n                ? 'Sélectionnez un élément'\n                : 'Souvenirs du ${DateFormat('dd/MM/yyyy', 'fr').format(widget.selectedDay)}',",
        "widget.isPinningMode\n                ? (AppLocalizations.of(context)?.selectItemToPin ?? 'Sélectionnez un élément')\n                : '${AppLocalizations.of(context)?.memoriesForDate ?? 'Souvenirs du'} ${DateFormat('dd/MM/yyyy').format(widget.selectedDay)}',"
    ),
    (
        "Text(\n            'Aucun souvenir pour cette date',",
        "Text(\n            AppLocalizations.of(context)?.noMemoriesForDate ?? 'Aucun souvenir pour cette date',"
    ),
    (
        "const PopupMenuItem(\n                                    value: 'modifier',\n                                    child: Text('Modifier'),\n                                  ),",
        "PopupMenuItem(\n                                    value: 'modifier',\n                                    child: Text(AppLocalizations.of(context)?.modify ?? 'Modifier'),\n                                  ),"
    ),
    (
        "const PopupMenuItem(\n                                    value: 'supprimer',\n                                    child: Text('Supprimer'),\n                                  ),",
        "PopupMenuItem(\n                                    value: 'supprimer',\n                                    child: Text(AppLocalizations.of(context)?.deleteBtn ?? 'Supprimer'),\n                                  ),"
    ),
    (
        "Text('Journées similaires',",
        "Text(AppLocalizations.of(context)?.similarJourneesTitle ?? 'Journées similaires',"
    ),
    (
        "Text('Aucune journée similaire trouvée.',",
        "Text(AppLocalizations.of(context)?.noSimilarJourneesFound ?? 'Aucune journée similaire trouvée.',"
    ),
    (
        "label: Text(hasResultsInCache ? 'Mettre à jour' : 'Rechercher des journées similaires'),",
        "label: Text(hasResultsInCache ? (AppLocalizations.of(context)?.updateSimilarJourneesBtn ?? 'Mettre à jour') : (AppLocalizations.of(context)?.searchSimilarJourneesBtn ?? 'Rechercher des journées similaires')),"
    ),
    (
        "const SnackBar(\n            content: Text('Vous avez déjà modifié cet élément aujourd\\'hui.'),\n            backgroundColor: Colors.orange,\n          )",
        "SnackBar(\n            content: Text(AppLocalizations.of(context)?.alreadyModifiedTodayMessage ?? 'Vous avez déjà modifié cet élément aujourd\\'hui.'),\n            backgroundColor: Colors.orange,\n          )"
    ),
    (
        "const SnackBar(content: Text('Mémoire supprimée avec succès'))",
        "SnackBar(content: Text(AppLocalizations.of(context)?.memoryDeletedSuccess ?? 'Mémoire supprimée avec succès'))"
    )
]

for old, new in replacements:
    if old in content:
        content = content.replace(old, new)
    else:
        print(f"Warning: pattern not found: {old[:40]}...")

with open(path, "w", encoding="utf-8") as f:
    f.write(content)

print("Updated memories_page.dart successfully")
