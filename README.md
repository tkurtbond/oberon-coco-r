# poCoco/R: Coco/R for poc

Coco/R, the compiler generator by Hanspeter Mössenböck, in Oberon-2,
built with poc, the Peaseblossom Oberon-2 compiler
(`~/Repos/Oberon/Peaseblossom`), and generating Oberon-2 for poc. The
project is poCoco/R; its command is `pococo`, and its sources are in
the directory `pococo-r` (the repository and the release tarballs are
named so too). It began as a port of Coco/R V2.2, the Oberon
version from ETH; since PLAN.md D4 it has the design of Coco/R for C#,
ported to Oberon, and V2.2 survives in the history (see "History"
below).

poCoco/R takes an attributed grammar (`.ATG`) and generates a scanner
and a recursive descent parser for it, as Oberon modules: for a
grammar named `X`, `XS.Mod` (the scanner) and `XP.Mod` (the parser).

`docs/reference-manual.md`, the Reference Manual, documents poCoco/R
completely: the command line, the grammar notation, the scanner and
parser it generates, the frames, its use as a library, every message
it gives with what it means and how to fix it, and how it differs
from Coco/R for C# and from Coco/R V2.2. `man pococo` describes the
command line. `docs/user-manual.md`, the User Manual, shows how to
use poCoco/R by examples, from a first grammar to the Taste compiler;
start there.

For background and history: poCoco/R's notation is that of Coco/R for
C#, whose User Manual (`UserManual.pdf`, on Coco/R's home page,
<https://ssw.jku.at/Research/Projects/Coco/>) explains it at length,
with the ideas behind it; and `oberon-text/Coco.Tool` describes Coco/R
V2.2, the Oberon version poCoco/R began as. The Reference Manual says
where poCoco/R differs from both (§9).

## Building

```sh
make          # build build/pococo
make test     # pococo regenerates its own scanner and parser unchanged,
              # gives the messages and traces expected, and the
              # examples generate, compile and run
make test-oc  # the same, built under poc's -OC size model
make install  # install pococo, its man page and the frames in ~/.local
make clean
```

`make install PREFIX=dir` installs in `dir` instead (`bin/pococo`,
`share/man/man1/pococo.1`, `share/pococo/frames/`), and `DESTDIR` is
put before it, for packaging; `make uninstall` takes them away.

`POC=/path/to/poc make` uses another poc. poCoco/R and the scanners it
generates to read UTF-8 use pounicode (`~/Repos/Oberon/pounicode`),
the Unicode library for poc, installed in `~/.local/lib/poc`;
`POCLIBDIR=dir make` looks for it in `dir`. A program built with such
a scanner is compiled with `poc -library-path ~/.local/lib/poc`.

## Using poCoco/R

```
pococo [-x] [-s] [-trace letters] [-frames dir] [-o dir] [-module prefix]
       [-input bytes|utf8|detect] [-encoding latin1|utf8] [-lines] grammar.ATG
pococo -map
```

reads the grammar and writes `XS.Mod` and `XP.Mod` beside it, or in
`-o dir`, from the frames in `frames/`, found with `-frames dir` or
installed; the Reference Manual's §2 gives the options, the files, the
traces and the exit status. Errors and warnings are reported as
`file:line:col: (pos N) message`, on standard error; §8 explains each.

- **The notation** (§3) is C#'s, with Oberon in the declarations,
  attributes, actions and resolvers, `GLOBAL` and `FIELDS` sections
  for module-level declarations and the parser's fields, `(* *)`
  comments, characters up to `U+10FFFF`, the options `$checkEOF`,
  `$module` and `$input`, and V2.2's notation still read.
- **The generated scanner** (§4) and **parser** (§5) are Oberon
  modules with no module state and no runtime module; their `Errors`
  is extended to report errors another way. §5.5 shows a main program.
- **The frames** (§6) are the templates they are made from.
- **`Coco.Compile`** (§7) is poCoco/R as a library: any number of
  grammars in one process.
- **The differences** from Coco/R for C#, and what of it is not
  carried over, are in §9.1, and those from V2.2 in §9.2; PLAN.md gives
  each decision and its reason, in the "Decided" entries of D3 to D8.

## Examples

- `examples/calc/`: a calculator, a grammar using `GLOBAL` and
  `FIELDS`, a main module, and the input it is tested on. With no
  file it reads standard input a line at a time (`OpenInput`, E12).
- `examples/context/`: a grammar with a `CONTEXT` token.
- `examples/include/`: the calculator with an `include "file"`
  statement, whose action parses the file with a parser of its own.
- `examples/taste/`: Taste, C#'s example compiler (D9.1): `taste
  prog.TAS [input]` compiles a program, lists its code and runs it on
  a stack machine, its `read` statements reading `input` or standard
  input. Its symbol table is in the grammar's declarations, and its
  code generator, `CodeGen`, is a module of its own.
- `examples/ast/`: Coco/R's AST example (E8), from its Java: `ast
  prog.TAS` parses a Taste program into an abstract syntax tree and
  prints it. The tree is a module of its own, `AST`, built with output
  attributes.
- `examples/c/`: Coco/R's ANSI C 89 grammar (E10), `c [-d] file ...`:
  its resolvers ask whether a name is a type's, so the actions keep a
  table of the names in scope, entering those `typedef` declares; with
  `-d` it prints them. C.atg's resolvers that made its parser loop for
  ever are fixed, and `SYNC`s let it go on after a syntax error and
  find the errors after it (E14).
- `examples/java/`: Coco/R's Java 1.4 grammar (E13), `javaparse [-d]
  file ...`: its resolvers peek at the tokens ahead to tell
  declarations from statements and casts from expressions, and its
  actions check each declaration's modifiers and that an expression
  used as a statement does something; with `-d` it prints the
  declarations. Java.ATG's defects in those checks are fixed, and
  `assert` added. `SYNC`s let it go on after a syntax error and find
  the errors after it (E15).
- `examples/oberon2/`: a parser for poc's Oberon-2 (E7), `oberon2
  [-strict] file ...`; with `-strict` it reports each of poc's
  extensions with `poc -strict`'s message. `make test` also has it
  read poCoco/R's sources and poc's (`POCSRC`, default
  `../Peaseblossom/src`). `SYNC`s let it go on after a syntax error
  and find the errors after it (E15).
- `examples/first/`, `scanner/`, `errors/`, `recovery/`,
  `resolvers/`, `ignorecase/`: the User Manual's examples (a first
  grammar, a scanner alone, a main module with its own `Errors`, SYNC
  and WEAK, resolvers, IGNORECASE), each with its inputs and the
  output expected for them (`expected-*.txt`).

`make test` generates, compiles and runs each of them, and checks
the output of those that have an `expected-*.txt`.

A larger example is in a repository of its own,
[pococo-yacc](https://github.com/tkurtbond/pococo-yacc): the yacc
grammars of Heirloom doctools' pic, grap and eqn rewritten for
poCoco/R and checked against bison, with hand-written lexers, and a
tutorial on turning a yacc grammar into a poCoco/R one.

## Layout

- `Coco.Cod`: the original distribution, an Oberon `AsciiCoder`
  archive.
- `oberon-text/`: its files decoded, in Oberon V4 Text format, as they
  came.
- `src/`: the sources. `Coco.ATG` is the grammar of grammars, and
  `CocoS.Mod` and `CocoP.Mod` the scanner and parser poCoco/R generates
  from it, committed so that poCoco/R can be built (see "Changing
  poCoco/R" below). `Tab`, `DFA` and `ParserGen` are the symbol table
  and checks, the scanner generator, and the parser generator; `Coco`
  is Coco/R as a library (`Coco.Compile`), and `CocoMain` its command
  line. `BitSet` and `CharSet` are sets; `CRF` reads and writes plain
  text files. `Copyright.frame` is copied to the top of `CocoS.Mod`
  and `CocoP.Mod`. `make` writes `PococoConfig.Mod`, which names the
  installed frames directory, into `build/`.
- `frames/`: the frames, `Parser.FRM` and `Scanner.FRM`.
- `examples/`: the examples above.
- `man/pococo.1`: the man page, in mdoc.
- `target/calc/`: the scanner and parser that D3's frames generate,
  written by hand first (D3.1), used by `make test`.
- `tests/`: grammars, the messages and traces poCoco/R gives for them,
  `messages.txt`, and test programs for the scanners and parsers it
  generates, its sets, and its use as a library. `tests/testsuite/`
  is Coco/R's own test suite, in poCoco/R's notation (PLAN.md E9).
- `tools/`: scripts that run `pococo` and Coco/R for C# on the same
  grammars and compare them (PLAN.md E9); they need `dotnet`.
- `docs/reference-manual.md`: the Reference Manual (PLAN.md D9.4).
- `docs/user-manual.md`: the User Manual (PLAN.md D9.5).
- `COPYING`: the GNU General Public License, version 2 (see below).
- `PLAN.md`: what was done and what is left.

## Changing poCoco/R

`src/CocoS.Mod` and `src/CocoP.Mod` are generated from `src/Coco.ATG`,
and `make test` checks that poCoco/R generates them again byte for byte.
After a change to `Coco.ATG` or to the frames, regenerate them with
the `pococo` just built, and commit them with the change:

```sh
make && build/pococo -frames frames -o src src/Coco.ATG && make && make test
```

Coco.ATG can use a new feature of the notation, or of the frames,
only once poCoco/R has it: first add the feature, build, and regenerate;
then use it in Coco.ATG, build, and regenerate again.

## History

The first commit holds Coco/R V2.2's ETH sources, decoded to plain
text, in `src/`; the tag `v2.2-poc` holds them ported to poc. That
port compiled them almost unchanged: it dropped the obsolete
`PROCEDURE *` marker, added `CRF.Mod` to read and write plain text
files, made `Coco.Mod` a program with a command line, and later made
the generated scanners and parsers reentrant objects (PLAN.md D3).

PLAN.md D4 then replaced V2.2's internals, module globals with fixed
limits (300 symbols, 1500 graph nodes, ...), with the design of Coco/R
for C#: a `Tab` object (symbols, graph, sets, checks), a `DFA` object
(the automaton and the scanner generator) and a `ParserGen` object,
with no limits but memory, and no state kept between grammars. It was
built beside V2.2 in `next/`, with V2.2 generating its scanner and
parser, until it could generate them itself; D4.7 moved it into `src/`
and removed V2.2's modules (`CRS`, `CRP`, `CRT`, `CRA`, `CRX`, `Sets`,
`CR.ATG`). D5 to D8 brought C#'s notation, its checks, its generated
code's features and Unicode input; D9 renamed the program `pococo`.

## License

Coco/R V2.2's ETH sources (`Coco.Cod`, `oberon-text/`, and `src/` in
the first commit and at the tag `v2.2-poc`) came with no license
statement.

poCoco/R, in `src/`, is derived from Coco/R for C#, Copyright (c)
1990, 2004 Hanspeter Mössenböck, University of Linz, extended by M.
Löberbauer and A. Wöß, with improvements by Pat Terry. Like it, it is
free software: you can redistribute it and/or modify it under the
terms of the GNU General Public License as published by the Free
Software Foundation, either version 2 of the License, or (at your
option) any later version. It is distributed in the hope that it will
be useful, but WITHOUT ANY WARRANTY; without even the implied warranty
of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See `COPYING`
for the license.

It carries Coco/R's two exceptions, in their words:

> As an exception, it is allowed to write an extension of Coco/R that
> is used as a plugin in non-free software.
>
> If not otherwise stated, any source code generated by Coco/R (other
> than Coco/R itself) does not fall under the GNU General Public
> License.

So the scanners and parsers poCoco/R generates for your grammars are
not covered by the GPL, nor is the code poCoco/R copies into them from
the frames, `frames/Parser.FRM` and `frames/Scanner.FRM`. The frames
themselves are GPL, with the exceptions: each says so in a comment
before its `-->begin`, which poCoco/R does not copy. poCoco/R's own
generated modules, `src/CocoS.Mod` and `src/CocoP.Mod`, are part of
Coco/R and GPL: `src/Copyright.frame` puts the notice at their top.
