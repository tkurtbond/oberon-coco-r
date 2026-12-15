# Coco/R for poc

Coco/R, the compiler generator by Hanspeter Mössenböck, in Oberon-2,
built with poc, the Peaseblossom Oberon-2 compiler
(`~/Repos/Oberon/Peaseblossom`). It began as a port of Coco/R V2.2,
the Oberon version from ETH. Since PLAN.md D4 it has the design of
Coco/R for C#, ported to Oberon, and V2.2 survives in the history (see
"History" below).

Coco/R takes an attributed grammar (`.ATG`) and generates a recursive
descent parser and a scanner for it, as Oberon modules: for a grammar
named `X`, `XS.Mod` (the scanner) and `XP.Mod` (the parser).

## Building

```sh
make          # build build/pococo
make test     # pococo regenerates its own scanner and parser unchanged,
              # gives the messages and traces expected, and the
              # examples generate, compile and run
make install  # install pococo, its man page and the frames in ~/.local
make clean
```

`make install PREFIX=dir` installs in `dir` instead (`bin/pococo`,
`share/man/man1/pococo.1`, `share/pococo/frames/`), and `DESTDIR` is
put before it, for packaging; `make uninstall` takes them away.
`man pococo` then describes the command line.

`POC=/path/to/poc make` uses another poc. Coco and the scanners it
generates to read UTF-8 use pounicode (`~/Repos/Oberon/pounicode`),
the Unicode library for poc, installed in `~/.local/lib/poc`;
`POCLIBDIR=dir make` looks for it in `dir`. A program built with such
a scanner is compiled with `poc -library-path ~/.local/lib/poc`.

## Using it

```
pococo [-x] [-s] [-trace letters] [-frames dir] [-o dir] [-module prefix]
       [-input bytes|utf8|detect] [-encoding latin1|utf8] grammar.ATG
```

- `-trace letters` switches on traces, as C#'s does: the letters are
  those of the `$` pragma, below. A letter it does not know is a
  command-line error.
- `-x` is `-trace X`, a cross-reference list.
- `-s` is `-trace F`, the start symbols and followers of each
  nonterminal. They can be combined: `-xs`.
- The traces go to `GrammarTrace.txt` in the output directory, named
  after the grammar (`CalcTrace.txt`), or `prefixTrace.txt` with
  `-module`; Coco says `trace output is in path`. A run with no traces
  writes none, and leaves one from an earlier run alone. C# writes
  `trace.txt` beside the grammar.
- `-frames dir` looks for the frame files `Parser.FRM` and
  `Scanner.FRM` in `dir`, and then in the grammar's directory; without
  it, in the grammar's directory only. They are in `frames/`. Each
  file is looked for on its own, so one frame can be in `dir` and the
  other beside the grammar. A frame found in neither is looked for
  last in the installed frames (`share/pococo/frames` under the
  `PREFIX` pococo was built with), or in `$POCOCO_FRAMES` if it is set
  (set but empty: nowhere).
- If there is a `Copyright.frame`, looked for the same way, Coco
  copies it to the top of both modules: a comment naming your
  license, say.
- A frame starts with a line `-->begin`: Coco skips everything before
  it, so a frame can carry a comment of its own. A frame without it,
  or without one of the markers Coco puts the grammar's code at, is
  "incomplete or corrupt", an error.
- When a generated module is already there, Coco renames it to
  `XS.Mod.old` (`XP.Mod.old`) before writing the new one, as C# does.
- `-o dir` writes the generated modules to `dir`. Default: the
  grammar's directory.
- `-module prefix` names the generated modules `prefixScanner` and
  `prefixParser`, in `prefixScanner.Mod` and `prefixParser.Mod`, in
  place of the grammar's name with `S` and `P`, as the grammar's
  `$module=prefix` does; it overrides that, with a warning. It is the
  equivalent of C#'s `-namespace`. The prefix must be an identifier.
- `-input bytes|utf8|detect` says what the generated scanner reads,
  as the grammar's `$input` does (below); it overrides that, with a
  warning.
- `-encoding latin1|utf8` says how Coco reads the grammar. Without
  it, Coco reads a grammar as C#'s Coco does: as UTF-8 if it starts
  with a byte order mark, and as Latin-1 if not.

Errors are reported as `file:line:col: (pos N) message`, where `N` is
the byte offset in the file, from 0, as V2.2 reported positions, and
warnings as `file:line:col: (pos N) warning: message`. Errors and
warnings go to standard error, and so does the last line, `N errors
detected` (`1 error detected`); the banner, the progress line
(`grammar.ATG checking +parser +scanner generated`) go to standard
output, and so does the usage that `-h` asks for; a wrong
command line writes its error and the usage to standard error. The exit status is 0
on success, 1 if the grammar has errors or a frame file is missing,
2 if the command line is wrong, and 99 if poc's `Files` cannot create
an output file (it says `-- file not created: <path>`). Coco writes the
generated modules only at the end, and only if everything succeeded,
so a failed run writes none of them. A grammar can also set
the trace switches with the pragma `$` and digits or C#'s letters:
0 or A traces the automaton, 1 or F lists the first and follow sets
(as `-s`), 2 or G prints the syntax graph, 3 or I traces the
computation of the first sets, 4 or J prints the ANY and SYNC sets,
6 or S lists the symbol table, 7 or X the cross reference (as `-x`),
and 8 or P prints statistics. The traces go to the trace file, as
`-trace`'s do. Any other letter gives a warning.

Options are pragmas `$name=value`:
- `$checkEOF=false` leaves out the generated parser's check that the
  input ends after the start symbol; by default it reports "EOF
  expected" for text after it, as C#'s does. Coco itself reports text
  after a grammar's `END name.`.
- `$module=prefix` names the generated modules `prefixScanner` and
  `prefixParser` (C#'s `$namespace`); `-module` overrides it. The
  prefix must be an identifier, or empty, for none.
- `$input=bytes|utf8|detect` says what the generated scanner reads
  (PLAN.md D8). `bytes`, the default, reads bytes, as before: a
  character is `0X` to `0FFX`, Latin-1. `utf8` reads UTF-8, a
  character a code point up to `U+10FFFF`, and skips a byte order mark
  at the start. `detect` reads UTF-8 if the input starts with a byte
  order mark, and bytes if not. `-input` overrides it. It must come
  before CHARACTERS, TOKENS, PRAGMAS, COMMENTS and IGNORE.

An unknown option, or a value `$checkEOF` does not take, gives a
warning.

The grammar notation is Coco/R for C#'s, and still takes V2.2's
(`oberon-text/Coco.Tool`) (PLAN.md D5); `src/Coco.ATG` is written in
it. What it adds to V2.2's:
- `'x'` is a character and `"..."` a string; both take the escapes
  `\\ \' \" \r \n \t \0 \a \b \f \v`, and `\uXXXX` or `\xXXXX`
  with exactly four hex digits. A `'...'` of more than one character
  is still taken as a string, with the warning `use "..." for a
  string`. `CHR(n)` still works too.
- CHARACTERS take ranges: `'a' .. 'z'`, `CHR(0) .. CHR(31)`. A set
  may hold characters up to `U+10FFFF`, `CHR(1114111)`; a scanner that
  reads bytes never sees those above `0FFX`, and its tokens and
  literals may use only `0X` to `0FFX`. A character above `\uffff`
  has no escape: write it as itself, in a grammar in UTF-8, or with
  `CHR(n)`. A surrogate, `\ud800` to `\udfff`, is not a character.
- Identifiers may contain `_`.
- A literal is the same token however it is written: `"a"`, `'a'` and
  `"\u0061"` are one.
- `IGNORECASE`, after IMPORT, GLOBAL and FIELDS and before
  CHARACTERS, makes the scanner and the grammar's literals and
  character sets ignore case: `A .. Z` are lowered, or, in a scanner
  that reads UTF-8, every letter pounicode's `Unicode.ToLower` lowers;
  a token's `val` is as written. V2.2's `IGNORE CASE` still works, with a
  warning, if it comes before the other sections.
- The sections should come in C#'s order, CHARACTERS, TOKENS, PRAGMAS,
  COMMENTS, IGNORE, each of the first three once; others are read with
  a warning.
- Attributes are written `<...>`, or `<. ... .>` when they hold a
  `>`, as in `Show <. n, n > 9 .>`. A string in an action or in
  attributes that a line end or the end of the file cuts off is
  reported at the string, and an action or attributes not closed by
  the end of the file where they start.
- A resolver, `IF (condition)` at the start of an alternative, or of
  the body of an option or iteration, makes the parser test the
  condition, an Oberon expression, in place of the lookahead: so a
  grammar that is not LL(1) can be parsed. It may call procedures from
  the grammar's declarations, and use `la`, `t` and `scanner` (whose
  `ResetPeek` and `Peek` look ahead). Coco warns of a resolver where
  there is no LL(1) conflict, one an earlier alternative keeps from
  being evaluated, and one not at an alternative. `tests/parser.ATG`
  has examples. `IF` is a keyword, so it cannot name a symbol.
- Actions are read with the same tokens, so an Oberon string holding
  a backslash, `"\"`, is not ended where Oberon ends it: write `5CX`.

The generated scanner reads a `Buffer`: `XS.OpenFile(name)` reads a
file (NIL if it cannot) and `XS.OpenString(s)` takes a string.
`XS.NewScanner(buffer)` makes a scanner, whose `Scan` returns the next
`Token` (`kind`, `pos`, `line`, `col`, `val`), and whose `Peek` and
`ResetPeek` look ahead; it reports errors, such as a comment not
closed, through its `errors` (`XS.Errors`, which writes
`file:line:col: (pos N) message` to standard error; its `Error` and
`Warning` take `line, col, pos, msg`). Input may contain any
byte, `0X` included. Lines may end in LF, CR LF or CR. A lone CR
reaches the grammar as LF, but a CR LF as CR then LF, so a grammar
declares `eol = '\n'` and ignores `'\r'`.

A scanner made with `$input=utf8` or `detect` reads code points: its
`Buffer`'s `Read` and `Peek` return them, and its `utf8` field says
whether the buffer is read as UTF-8 or as Latin-1 bytes, which
`SetUtf8(on)` changes. A token's `val` is always UTF-8, its `pos` the
byte offset, and its `col` counts characters. A byte sequence that is
not UTF-8 reads as `U+FFFD`, one character for each of its maximal
parts, as Unicode recommends. The scanner imports pounicode's `Utf8`,
and `Unicode` too for IGNORECASE.

Both modules export a constant for each token kind with a name, the
tokens and pragmas a grammar declares and `EOF`: the name with `Sym`
after it, `identSym`, `EOFSym` (C# writes `_ident`). Tokens written as
literals, `"while"`, have none. `maxT` is the highest token kind. The
parser's actions and resolvers write `identSym`, a program that uses
the scanner alone `XS.identSym`.

The parser module `XP` has a parser object: `XP.NewParser(scanner)`
makes one, with its `errors` (`XP.Errors`, which extends `XS.Errors`
with `SynErr(line, col, pos, n)`, giving the message Coco made for
syntax error `n`, and `SemErr(line, col, pos, msg)`), which the scanner
shares;
`p.Parse` parses, and `p.errors.count` says how many errors it found.
Set `p.errors.fileName` to begin each message with the file's name,
or give the parser an extension of `XP.Errors` to report them some
other way. Each parser has its own state, so several can run at once:
an action may even make another parser with `NewParser` and run it to
the end before its own goes on.

The productions become procedures nested inside `Parse`, and so do the
grammar's declarations (those after `IMPORT`). An action can use `t`
(the token just recognized: `t.val^` is its text), `la` (the
lookahead token), `p` (the parser), `SemErr(msg)` and `Warning(msg)`,
which report at `t`. A production must not be named after one of
`Parse`'s locals or helpers (`p`, `t`, `la`, `errDist`, `scanner`,
`SynErr`, `SemErr`, `Warning`, `Get`, `Expect`, `StartOf`,
`ExpectWeak`, `WeakSeparator`, `Parse`; also `symSet`, `setSize`,
`maxT` and `minErrDist`). Two sections may follow the declarations:

```
GLOBAL
  CONST maxNumber = 1000000;   (* module-level declarations *)
FIELDS
  results*: LONGINT;           (* fields of the parser record *)
```

`examples/calc/` shows a complete program: a grammar using both, a
main module, and the input it is tested on. `examples/taste/` is a
larger one, C#'s Taste: a small language compiled to a stack machine
and run. `examples/include/` adds an
`include "file"` statement, whose action parses the file with a parser
of its own.

## Not carried over

Some features of Coco/R for C# and C++ have no counterpart here, on
purpose (PLAN.md D7.7):

- `-lines`: C# and C++ write `#line` directives into the generated
  code, so that the compiler's messages for an action name the line in
  the grammar. poc has no such directive, so there is no `-lines`, and
  a message about an action names the line in the generated parser.
- Header files and include guards: C++'s `-->headerdef` frame marker,
  its namespace guards and its `COCO_` macros exist because C++ splits
  a class into a header and its code. An Oberon module is one file,
  and its exported names are its interface.
- `Init` and `Destroy`: C++'s generated parser calls methods of these
  names before and after parsing, if the grammar declares them. In
  Oberon, put the code in an action at the start and at the end of the
  start symbol's production, which does the same.

## Layout

- `Coco.Cod`: the original distribution, an Oberon `AsciiCoder`
  archive.
- `oberon-text/`: its files decoded, in Oberon V4 Text format, as they
  came.
- `src/`: the sources. `Coco.ATG` is the grammar of grammars, and
  `CocoS.Mod` and `CocoP.Mod` the scanner and parser pococo generates
  from it, committed so that pococo can be built (see "Changing Coco"
  below). `Tab`, `DFA` and `ParserGen` are the symbol table and
  checks, the scanner generator, and the parser generator; `Coco` is
  Coco/R as a library (`Coco.Compile`), and `CocoMain` its command
  line. `BitSet` and `CharSet` are sets; `CRF` reads and writes plain
  text files. `Copyright.frame` is copied to the top of `CocoS.Mod`
  and `CocoP.Mod`.
- `frames/`: the frames, `Parser.FRM` and `Scanner.FRM`.
- `examples/calc/`: a small grammar, used by `make test`.
- `examples/context/`: a grammar with a `CONTEXT` token (B3), used by
  `make test`.
- `examples/include/`: the calculator with an `include` statement,
  which runs a second parser from an action (D3.7), used by
  `make test`.
- `examples/taste/`: Taste, C#'s example compiler (D9.1): `taste
  prog.TAS [input]` compiles a program, lists its code and runs it,
  its `read` statements reading `input` or standard input. Its symbol
  table is in the grammar's declarations, and its code generator,
  `CodeGen`, is a module of its own. Used by `make test`.
- `man/pococo.1`: the man page, in mdoc.
- `target/calc/`: the scanner and parser that D3's frames generate,
  written by hand first (D3.1), used by `make test`.
- `tests/`: grammars, the messages and traces Coco gives for them,
  and test programs for the scanners and parsers it generates, its
  sets, and its use as a library.
- `COPYING`: the GNU General Public License, version 2 (see below).
- `PLAN.md`: what was done and what is left.

`oberon-text/Coco.Tool` is the original's tool text, which describes
how Coco was used within the Oberon system; it also explains the
grammar notation, with examples; pococo reads it, with the additions
under "Using it" (PLAN.md D5).

## Changing Coco

`src/CocoS.Mod` and `src/CocoP.Mod` are generated from `src/Coco.ATG`,
and `make test` checks that pococo generates them again byte for byte.
After a change to `Coco.ATG` or to the frames, regenerate them with
the pococo just built, and commit them with the change:

```sh
make && build/pococo -frames frames -o src src/Coco.ATG && make && make test
```

Coco.ATG can use a new feature of the notation, or of the frames,
only once pococo has it: first add the feature, build, and regenerate;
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
`CR.ATG`).

## License

Coco/R V2.2's ETH sources (`Coco.Cod`, `oberon-text/`, and `src/` in
the first commit and at the tag `v2.2-poc`) came with no license
statement.

Coco in `src/` is derived from Coco/R for C#, Copyright (c)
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

So the scanners and parsers Coco generates for your grammars are not
covered by the GPL, nor is the code Coco copies into them from the
frames, `frames/Parser.FRM` and `frames/Scanner.FRM`. The frames
themselves are GPL, with the exceptions: each says so in a comment
before its `-->begin`, which Coco does not copy. Coco's own generated
modules, `src/CocoS.Mod` and `src/CocoP.Mod`, are part of Coco/R and
GPL: `src/Copyright.frame` puts the notice at their top.
