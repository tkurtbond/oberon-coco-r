#!/bin/bash
# compare-cs.sh OUTDIR [GRAMMAR.ATG ...]: run pococo and Coco/R for C# on
# each grammar (by default every .ATG under tests, examples and src) and
# show how their messages and traces differ (PLAN.md E9).
#
# Needs a built pococo (build/pococo), dotnet, and C# Coco/R built from its
# sources:
#   CS_DLL     the built Coco.dll
#   CS_FRAMES  the directory of C#'s Scanner.frame and Parser.frame
# Run it from the top of the repository. OUTDIR gets a directory for each
# grammar, with poc/ and cs/ (each run's files), msgs.diff and trace.diff.
#
# The grammar is given to C# with its comments made /* */ and its CHR(n)
# made '\uXXXX'; a CHR above FFFF stays, and C# reports it. What is left
# in the diffs is accounted for in PLAN.md E9.
set -u
: "${CS_DLL:?set CS_DLL to C# Coco/R's Coco.dll}"
: "${CS_FRAMES:?set CS_FRAMES to the directory of C#'s frames}"
[ $# -ge 1 ] || { echo "usage: $0 OUTDIR [GRAMMAR.ATG ...]" >&2; exit 2; }
R=$(pwd)
T=$R/tools
W=$(realpath -m "$1"); shift
[ -x "$R/build/pococo" ] || { echo "no build/pococo: run make first" >&2; exit 2; }
if [ $# -eq 0 ]; then set -- $(find tests examples src -name '*.ATG' | sort); fi
mkdir -p "$W"
for f in "$@"; do
  g=$(echo "${f%.ATG}" | tr / _)
  b=$(basename "$f")
  d=$W/$g
  mkdir -p "$d/poc" "$d/cs"
  cp "$f" "$d/poc/"
  python3 -I "$T/comments-to-cs.py" "$f" "$d/cs/$b"
  python3 -I "$T/chr-to-cs.py" "$d/cs/$b"
  (cd "$d/poc" && POCOCO_FRAMES= "$R/build/pococo" -trace AFGIJSX -frames "$R/frames" -o . "$b" > out.txt 2>&1; echo "status $?" >> out.txt)
  (cd "$d/cs" && dotnet "$CS_DLL" "$b" -trace AFGIJSX -frames "$CS_FRAMES" -o . > out.txt 2>&1; echo "status $?" >> out.txt)
  # the messages alone, without positions; C# indents its checker's warnings,
  # and starts some with Warning:
  sed -n -e 's/^[^ ]*:[0-9]*:[0-9]*: (pos [0-9]*) \(warning: \)\{0,1\}//p;t' -e '/^Tokens /p' "$d/poc/out.txt" > "$d/poc/msgs.txt"
  tr -d '\r' < "$d/cs/out.txt" | sed -n -e 's/^\(-- line [0-9]* col [0-9]*: \)\{0,1\}Warning: //p;t' -e 's/^-- line [0-9]* col [0-9]*: //p;t' -e 's/^  //p;t' -e '/^Tokens /p' > "$d/cs/msgs.txt"
  diff "$d/cs/msgs.txt" "$d/poc/msgs.txt" > "$d/msgs.diff"
  pt=$(ls "$d/poc/"*Trace.txt 2>/dev/null | head -1)
  if [ -e "$d/cs/trace.txt" ] && [ -n "$pt" ]; then
    python3 -I "$T/trace-diff.py" "$d/cs/trace.txt" "$pt" > "$d/trace.diff"
  else
    echo "no trace from one of them" > "$d/trace.diff"
  fi
  printf '%-40s %s/%s  msgs %3d  trace %4d\n' "$f" \
    "$(tail -1 "$d/cs/out.txt" | tr -d '\r')" "$(tail -1 "$d/poc/out.txt")" \
    "$(grep -c '^[<>]' "$d/msgs.diff")" "$(grep -c '^[-+]' "$d/trace.diff")"
done
