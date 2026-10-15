# -*- coding: utf-8 -*-

with open('lib/home_page.dart', 'r', encoding='utf-8') as f:
    content = f.read()

# Spot 1: confirm journee button
old_1 = """                                   child: Text(
                                     wordCount >= 4
                                         ? 'Confirmer ma journée'
                                         : 'Écrivez pour confirmer',
                                     style: const TextStyle(
                                       fontWeight: FontWeight.bold,
                                     ),
                                   ),"""

new_1 = """                                   child: Text(
                                     wordCount >= 4
                                         ? (AppLocalizations.of(context)?.confirmMyJournee ?? 'Confirmer ma journée')
                                         : 'Écrivez pour confirmer',
                                     style: const TextStyle(
                                       fontWeight: FontWeight.bold,
                                     ),
                                   ),"""

# Spot 2: similar journees found & none found & search button
old_2 = """                                               children: [
                                                 const Text(
                                                   'Journées similaires :',
                                                   style: TextStyle(
                                                     fontSize: 16,
                                                     fontWeight: FontWeight.bold,
                                                     color: Colors.white,
                                                   ),
                                                 ),"""

new_2 = """                                               children: [
                                                 Text(
                                                   AppLocalizations.of(context)?.similarJourneesFound ?? 'Journées similaires :',
                                                   style: const TextStyle(
                                                     fontSize: 16,
                                                     fontWeight: FontWeight.bold,
                                                     color: Colors.white,
                                                   ),
                                                 ),"""

old_3 = """                                           else if (lastSearchDate != null &&
                                               !hasResultsInCache)
                                             const Text(
                                               "Aucune journée similaire trouvée.",
                                               style: TextStyle(
                                                 color: Colors.white70,
                                                 fontStyle: FontStyle.italic,
                                               ),
                                             ),"""

new_3 = """                                           else if (lastSearchDate != null &&
                                               !hasResultsInCache)
                                             Text(
                                               AppLocalizations.of(context)?.noSimilarJourneesFound ?? "Aucune journée similaire trouvée.",
                                               style: const TextStyle(
                                                 color: Colors.white70,
                                                 fontStyle: FontStyle.italic,
                                               ),
                                             ),"""

old_4 = """                                                 label: Text(
                                                   hasResultsInCache
                                                       ? 'Mettre à jour'
                                                       : 'Rechercher des journées similaires',
                                                   style: const TextStyle(
                                                     color: Colors.white,
                                                   ),
                                                 ),"""

new_4 = """                                                 label: Text(
                                                   hasResultsInCache
                                                       ? 'Mettre à jour'
                                                       : (AppLocalizations.of(context)?.searchSimilarJournees ?? 'Rechercher des journées similaires'),
                                                   style: const TextStyle(
                                                     color: Colors.white,
                                                   ),
                                                 ),"""

# Spot 3: comments popup menu
old_5 = """                                  (BuildContext context) => [
                                   if (isMyComment || widget.isMyJournees)
                                     const PopupMenuItem(
                                       value: 'delete',
                                       child: Text(
                                         'Supprimer',
                                         style: TextStyle(color: Colors.red),
                                       ),
                                     ),
                                   if (!isMyComment)
                                     const PopupMenuItem(
                                       value: 'report',
                                       child: Text('Signaler'),
                                     ),
                                 ],"""

new_5 = """                                  (BuildContext context) => [
                                   if (isMyComment || widget.isMyJournees)
                                     PopupMenuItem(
                                       value: 'delete',
                                       child: Text(
                                         AppLocalizations.of(context)?.delete ?? 'Supprimer',
                                         style: const TextStyle(color: Colors.red),
                                       ),
                                     ),
                                   if (!isMyComment)
                                     PopupMenuItem(
                                       value: 'report',
                                       child: Text(AppLocalizations.of(context)?.report ?? 'Signaler'),
                                     ),
                                 ],"""

norm_content = content.replace('\r\n', '\n')
for i, (old, new) in enumerate([(old_1, new_1), (old_2, new_2), (old_3, new_3), (old_4, new_4), (old_5, new_5)], 1):
    old_n = old.replace('\r\n', '\n')
    new_n = new.replace('\r\n', '\n')
    if old_n in norm_content:
        norm_content = norm_content.replace(old_n, new_n, 1)
        print(f"[{i}] Replaced successfully")
    else:
        print(f"[{i}] Warning: not found")

with open('lib/home_page.dart', 'w', encoding='utf-8') as f:
    f.write(norm_content)
