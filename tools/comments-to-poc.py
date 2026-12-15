# python3 -I comments-to-poc.py in.ATG out.ATG: C#'s /* */ and // comments
# become (* *), outside strings and characters; lines stay where they are.
import sys
s = open(sys.argv[1], encoding='latin-1').read().replace('\r\n', '\n')
out = []; i = 0; n = len(s)
while i < n:
    c = s[i]
    if c in '"\'':
        j = i + 1
        while j < n and s[j] != c and s[j] != '\n':
            j += 2 if s[j] == '\\' else 1
        out.append(s[i:j + 1]); i = j + 1
    elif s.startswith('/*', i):
        j = s.find('*/', i + 2)
        body = s[i + 2:j].replace('(*', '( *').replace('*)', '* )')
        out.append('(*' + body + '*)'); i = j + 2
    elif s.startswith('//', i):
        j = s.find('\n', i)
        if j < 0: j = n
        body = s[i + 2:j].replace('(*', '( *').replace('*)', '* )')
        out.append('(*' + body + ' *)'); i = j
    else:
        out.append(c); i += 1
open(sys.argv[2], 'w', encoding='latin-1').write(''.join(out))
