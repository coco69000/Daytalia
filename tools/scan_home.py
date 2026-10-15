import re

with open('lib/home_page.dart', 'r', encoding='utf-8') as f:
    lines = f.readlines()

for idx, line in enumerate(lines, 1):
    # Match text literals that look like UI strings
    if any(k in line for k in ['Text(', 'tooltip:', 'SnackBar(', 'showDialog', 'AlertDialog', 'hintText:', 'labelText:']):
        # print if it contains quotes with non-code letters
        if re.search(r'["\'][A-ZÀ-Ÿa-z].*?["\']', line) and not line.strip().startswith('//'):
            print(f"{idx}: {line.strip()[:100]}")
