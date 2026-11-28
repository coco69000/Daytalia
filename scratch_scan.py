import re,glob,os
pat=re.compile(r"(['\"])([^'\"\n]*(?:[éèàêçùôûîâ]|\b(?:Le|La|Les|Une|Un|Votre|Vous|Ajouter|Supprimer|Erreur|Annuler|Voir|Mon|Mes|Aucun|Aucune|Impossible|Chargement)\b)[^'\"\n]*)\1")
for f in glob.glob('lib/**/*.dart',recursive=True):
    if 'l10n' in f or 'firebase_options' in f: continue
    for i,l in enumerate(open(f,encoding='utf-8'),1):
        s=l.strip()
        if s.startswith('//') or 'debugPrint' in s or 'print(' in s or s.startswith('import'): continue
        if '//' in s and pat.search(s.split('//')[0]) is None: continue
        if pat.search(s): print(f"{os.path.basename(f)}:{i}: {s[:160]}")
