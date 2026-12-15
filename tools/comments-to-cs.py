# python3 -I comments-to-cs.py in.ATG out.ATG: pococo's nested (* *) comments
# become C#'s /* */, outside strings and characters; lines stay put.
import sys
s = open(sys.argv[1], encoding='latin-1').read()
out = []; i = 0; n = len(s)
while i < n:
    c = s[i]
    if c in '"\'':
        j = i + 1
        while j < n and s[j] != c and s[j] != '\n':
            j += 2 if s[j] == '\\' else 1
        out.append(s[i:j + 1]); i = j + 1
    elif s.startswith('(*', i):
        depth = 1; j = i + 2
        while j < n and depth > 0:
            if s.startswith('(*', j): depth += 1; j += 2
            elif s.startswith('*)', j): depth -= 1; j += 2
            else: j += 1
        body = s[i + 2:j - 2].replace('/*', '/ *').replace('*/', '* /')
        out.append('/*' + body + '*/'); i = j
    else:
        out.append(c); i += 1
open(sys.argv[2], 'w', encoding='latin-1').write(''.join(out))
