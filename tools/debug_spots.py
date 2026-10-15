import re

with open('lib/home_page.dart', 'r', encoding='utf-8') as f:
    c = f.read()

m1 = re.search(r'wordCount\s*>=\s*4[^\n]*\n[^\n]*\n[^\n]*', c)
print('m1:', repr(m1.group(0) if m1 else None))

m2 = re.search(r'const Text\(\s*[\'\"]Journ[^\'\"]*similaires', c)
print('m2:', repr(m2.group(0) if m2 else None))

m3 = re.search(r'isMyComment \|\| widget\.isMyJournees[^\;]*', c)
print('m3:', repr(m3.group(0) if m3 else None))
