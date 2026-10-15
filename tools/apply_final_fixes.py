import re

with open('lib/home_page.dart', 'r', encoding='utf-8') as f:
    c = f.read()

# Fix 1: confirm button
c = re.sub(
    r"child:\s*Text\(\s*wordCount\s*>=\s*4\s*\?\s*'[^']+'\s*:\s*'[^']+'",
    "child: Text(\n                                     wordCount >= 4\n                                         ? (AppLocalizations.of(context)?.confirmMyJournee ?? 'Confirmer ma journée')\n                                         : 'Écrivez pour confirmer'",
    c,
    count=1
)

# Fix 2: 'Journées similaires :' in detail
c = re.sub(
    r"const\s+Text\(\s*'Journ[^\']*similaires\s*:\'",
    "Text(\n                                                   AppLocalizations.of(context)?.similarJourneesFound ?? 'Journées similaires :'",
    c,
    count=1
)

# Fix 3: "Aucune journée similaire trouvée."
c = re.sub(
    r"const\s+Text\(\s*\"Aucune\s+journ[^\"]*similaire\s+trouv[^\"]*\"\s*,",
    "Text(\n                                               AppLocalizations.of(context)?.noSimilarJourneesFound ?? \"Aucune journée similaire trouvée.\",",
    c,
    count=1
)

# Fix 4: 'Rechercher des journées similaires'
c = re.sub(
    r"\?\s*'Mettre[^\']*jour'\s*:\s*'Rechercher\s+des\s+journ[^\']*similaires'",
    "? 'Mettre à jour'\n                                                       : (AppLocalizations.of(context)?.searchSimilarJournees ?? 'Rechercher des journées similaires')",
    c,
    count=1
)

# Fix 5: comment popup menu delete & report
old_comments = """if (isMyComment || widget.isMyJournees)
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
                                    ),"""

new_comments = """if (isMyComment || widget.isMyJournees)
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
                                    ),"""

if old_comments in c:
    c = c.replace(old_comments, new_comments, 1)
    print("Fixed comments popup menu!")
else:
    print("Warning: old_comments not found directly, checking normalized...")
    c = c.replace(old_comments.replace('\r\n', '\n'), new_comments, 1)

with open('lib/home_page.dart', 'w', encoding='utf-8') as f:
    f.write(c)

print("Saved lib/home_page.dart successfully!")
