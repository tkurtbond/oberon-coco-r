# python3 -I trace-diff.py cs-trace pococo-trace: diff after dropping the
# explained differences: node pos/line columns, literal order and escapes,
# cross-reference order, 65535 vs 1114111.
import re, sys, difflib

def norm(path):
    out, lits, xref = [], [], []
    sect = ''
    for line in open(path, encoding='latin-1'):
        line = line.rstrip('\n').rstrip('\r')
        if line in ('Graph nodes:', 'Cross reference list:', 'Literal Tokens:',
                    'First & follow symbols:', 'ANY and SYNC sets:', 'Symbol Table:') \
           or line.startswith('---------- '):
            sect = line
        if sect == 'Graph nodes:' and re.match(r'^\s*\d+ \w', line):
            line = line[:40].rstrip()
        elif sect == 'Cross reference list:' and line.startswith('  '):
            xref.append(line.rstrip()); continue
        elif re.match(r'^_?\w+ = ".*"\.$', line):
            line = line.replace('\\0', '\\u0000').replace('\\a', '\\u0007').replace('\\b', '\\u0008')
            lits.append(line); continue
        line = line.replace('65535', '1114111')
        out.append(line)
    return out + sorted(xref) + sorted(lits)

a, b = norm(sys.argv[1]), norm(sys.argv[2])
for l in difflib.unified_diff(a, b, lineterm='', n=0):
    if not l.startswith(('---', '+++')):
        print(l)
