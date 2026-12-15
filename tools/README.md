# Comparing poCoco/R with Coco/R for C#

These scripts redo PLAN.md E9: run `pococo` and Coco/R for C# on the same
grammars, and show where their messages and traces differ. They are
not needed to build or test poCoco/R.

You need a built `pococo` (`make`), Python 3, and `dotnet` with C#
Coco/R built from its sources (from
<https://ssw.jku.at/Research/Projects/Coco/>). To build it, put
`Coco.csproj` from here in a directory with C#'s `Coco.cs`, `DFA.cs`,
`Parser.cs`, `ParserGen.cs`, `Scanner.cs` and `Tab.cs`, unchanged, and
run `dotnet build -o bin` there; E9 used .NET 10 (change
`TargetFramework` for another). `bin/Coco.dll` is `CS_DLL`, and
`CS_FRAMES` is the directory of C#'s `Scanner.frame` and
`Parser.frame`. Then, from the top of the repository:

```
CS_DLL=/path/to/Coco.dll CS_FRAMES=/path/to/cs/frames \
  tools/compare-cs.sh /some/scratch/dir [GRAMMAR.ATG ...]
```

With no grammars it runs every `.ATG` under `tests`, `examples` and
`src`, `tests/testsuite` included. It prints one line for each grammar,
with each one's status and the number of lines that differ in the
messages and in the traces. It leaves the runs in the scratch
directory, one directory for each grammar, with `poc/`, `cs/`,
`msgs.diff` and `trace.diff`. Every difference that remains is
accounted for in PLAN.md E9.

- `compare-cs.sh`: the comparison.
- `comments-to-cs.py in out`: poCoco/R's nested `(* *)` comments become
  `/* */`, which C# reads.
- `chr-to-cs.py file`: `CHR(n)` in the character sets becomes
  `'\uXXXX'`, as C# has no `CHR`. Run it after `comments-to-cs.py`.
- `trace-diff.py cs-trace pococo-trace`: diffs two traces, leaving out
  the differences PLAN.md D4.3 and D8 record: node positions and lines,
  the order of literals and of the cross reference, escapes, and the
  largest character.
- `comments-to-poc.py in out`: C#'s `/* */` and `//` comments become
  `(* *)`. It translated Coco/R's test suite into `tests/testsuite`.

Run the Python scripts with `python3 -I` when the grammars are not
your own.
