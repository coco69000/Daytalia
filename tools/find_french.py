import re

with open('lib/home_page.dart', 'r', encoding='utf-8', errors='replace') as f:
    lines = f.readlines()

for idx, line in enumerate(lines, 1):
    # Match any French words or typical UI texts
    matches = re.findall(r'[\'"]([^\'"]*[\w\s]{2,}[^\'"]*)[\'"]', line)
    for m in matches:
        # filter out code tokens, URLs, hex colors, firestore keys etc
        if any(w in m.lower() for w in ['erreur', 'supprim', 'modifi', 'signal', 'comment', 'aucun', 'journée', 'souvenir', 'rcent', 'récent', 'raction', 'réaction', 'annuler', 'fermer', 'envoyer', 'connect', 'vip', 'conseil', 'partag', 'mode ', 'qualit']):
            print(f"{idx}: {m}")
