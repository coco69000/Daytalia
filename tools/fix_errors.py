with open('lib/home_page.dart', 'r', encoding='utf-8') as f:
    c = f.read()

c = c.replace(
    "content: Text('Erreur: $e'),",
    "content: Text('${AppLocalizations.of(context)?.errorPrefix ?? \"Erreur : \"}$e'),"
)

c = c.replace(
    "SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),",
    "SnackBar(content: Text('${AppLocalizations.of(context)?.errorPrefix ?? \"Erreur : \"}$e'), backgroundColor: Colors.red),"
)

c = c.replace(
    "SnackBar(content: Text('Erreur lors de la réaction: $e'))",
    "SnackBar(content: Text('${AppLocalizations.of(context)?.errorPrefix ?? \"Erreur : \"}$e'))"
)

with open('lib/home_page.dart', 'w', encoding='utf-8') as f:
    f.write(c)

print('Updated error snackbars!')
