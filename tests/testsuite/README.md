# Coco/R's test suite, in pococo's notation

These grammars are the test suite of Coco/R for C#, `Doc/TestSuite.zip`
from <https://ssw.jku.at/Research/Projects/Coco/>, by Hanspeter
Mössenböck and the University of Linz, under the GNU General Public
License, as pococo is (COPYING). PLAN.md E9.1 compared pococo with Coco/R
for C# on them.

They are translated to pococo's notation, and changed no further:

- `/* */` and `//` comments are `(* *)`;
- `TestSem.ATG` drops its `using System.Collections;`, which is text
  before `COMPILER` that pococo does not skip, and the `'` in its last
  action, which would open a character in an Oberon action.

The actions are still C#. pococo copies them into the modules it
writes without reading them, so the grammars are checked, and the
modules generated, but not compiled.

`make test` runs pococo on each grammar, with the trace the grammar's
`$` pragma asks for. It compares the messages and the trace with
`expected-X.txt`, which is pococo's output. C#'s own expected outputs
in the zip file differ from it only in what PLAN.md E9.1 accounts for:

- positions, which pococo gives as line, column and offset;
- the order of the literals and of the cross reference, the lines of
  `SYNC`, `ANY`, `[` and `{` nodes (PLAN.md D4.3), and the escapes
  traces use;
- 1114111 where C# gives 65535 as the largest character (D8);
- `TestTokens1`: for `B2 = '\u0007'.` and `C2 = "\b".`, C# reports
  "tokens B2 and B1 cannot be distinguished" and the same for C2 and
  C1, where pococo reports "token string declared twice": pococo
  takes each as the same literal as B1 or C1, however it is spelled
  (PLAN.md E9);
- `TestReached`: C# 2007 counted "B cannot be reached" as an error;
  C# 2014 and pococo give a warning.
