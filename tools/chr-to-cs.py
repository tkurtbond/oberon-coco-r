# python3 -I chr-to-cs.py file.ATG: CHR(n) (n <= 0FFFFH) becomes '\uXXXX' between
# CHARACTERS and PRODUCTIONS, outside actions, strings and /* */ comments
# (run it after comments-to-cs.py). C# has no CHR; above FFFF it is left.
import re, sys
p = sys.argv[1]
s = open(p, encoding='latin-1').read()
out = []; i = 0; n = len(s); on = False; act = False
while i < n:
    c = s[i]
    if not act and s.startswith('CHARACTERS', i): on = True
    if s.startswith('PRODUCTIONS', i): on = False
    if s.startswith('(.', i): act = True
    if s.startswith('.)', i): act = False
    if c in '"\'':
        j = i + 1
        while j < n and s[j] != c and s[j] != '\n':
            j += 2 if s[j] == '\\' else 1
        out.append(s[i:j + 1]); i = j + 1; continue
    if s.startswith('/*', i):
        j = s.index('*/', i) + 2; out.append(s[i:j]); i = j; continue
    m = re.compile(r'CHR\((\d+|[0-9A-F]+H)\)').match(s, i)
    if on and not act and m:
        v = m.group(1); v = int(v[:-1], 16) if v.endswith('H') else int(v)
        if v <= 0xFFFF:
            out.append("'\\u%04x'" % v); i = m.end(); continue
    out.append(c); i += 1
open(p, 'w', encoding='latin-1').write(''.join(out))
