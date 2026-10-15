# -*- coding: utf-8 -*-
import os
import re
import sys

sys.stdout.reconfigure(encoding='utf-8')

files_to_check = [
    'lib/main.dart',
    'lib/home_page.dart',
    'lib/profil_page.dart',
    'lib/journee_page.dart',
    'lib/autobiographie_page.dart',
    'lib/profiluser_page.dart',
    'lib/JourneeEnDirectPage_page.dart',
    'lib/memories_page.dart',
    'lib/souvenir_page.dart',
    'lib/addamis_page.dart',
    'lib/time_capsule_page.dart',
    'lib/inscription_page.dart',
    'lib/onboarding_tutorial_page.dart'
]

pattern = re.compile(r'Text\(\s*([\"\'])(.*?)\1')

suspicious = []
for fpath in files_to_check:
    if not os.path.exists(fpath):
        continue
    with open(fpath, 'r', encoding='utf-8') as f:
        lines = f.readlines()
    for idx, line in enumerate(lines):
        line_str = line.strip()
        if line_str.startswith('//') or line_str.startswith('*') or line_str.startswith('/*'):
            continue
        if 'AppLocalizations' in line or '??' in line:
            continue
        # Also check previous line if it had ??
        if idx > 0 and '??' in lines[idx-1]:
            continue
        # Check match
        for m in pattern.finditer(line):
            text_val = m.group(2)
            if len(text_val) > 3 and (any(c in 'éèêàùçôîïÉÈÀ' for c in text_val) or any(w in text_val.lower() for w in ['supprimer', 'modifier', 'enregistrer', 'ajouter', 'fermer', 'annuler', 'erreur', 'chargement', 'connexion', 'amis', 'recherche'])):
                suspicious.append((fpath, idx + 1, text_val))

print(f"Total suspicious literals found: {len(suspicious)}")
for f, l, t in suspicious[:50]:
    print(f"{f}:{l} -> \"{t}\"")
