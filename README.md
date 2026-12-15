# pococo: Coco/R for poc

Coco/R, the compiler generator by Hanspeter Mössenböck, in Oberon-2,
built with poc, the Peaseblossom Oberon-2 compiler
(`~/Repos/Oberon/Peaseblossom`), and generating Oberon-2 for poc. The
program is `pococo`. It began as a port of Coco/R V2.2, the Oberon
version from ETH; since PLAN.md D4 it has the design of Coco/R for C#,
ported to Oberon, and V2.2 survives in the history (see "History"
below).

pococo takes an attributed grammar (`.ATG`) and generates a scanner
and a recursive descent parser for it, as Oberon modules: for a
grammar named `X`, `XS.Mod` (the scanner) and `XP.Mod` (the parser).

The grammar notation is that of Coco/R for C#, described in its User
Manual (`UserManual.pdf`, on Coco/R's home page,
<https://ssw.jku.at/Research/Projects/Coco/>). This README gives what
is different here: the command line, the Oberon in the grammar and in
the generated modules, and what pococo adds or leaves out. `man
pococo` describes the command line too. A Reference Manual and a User
Manual of this version's own are to come (PLAN.md D9.4, D9.5).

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

`POC=/path/to/poc make` uses another poc. pococo and the scanners it
generates to read UTF-8 use pounicode (`~/Repos/Oberon/pounicode`),
the Unicode library for poc, installed in `~/.local/lib/poc`;
`POCLIBDIR=dir make` looks for it in `dir`. A program built with such
a scanner is compiled with `poc -library-path ~/.local/lib/poc`.

## The command line

```
pococo [-x] [-s] [-trace letters] [-frames dir] [-o dir] [-module prefix]
       [-input bytes|utf8|detect] [-encoding latin1|utf8] grammar.ATG
```

- `-o dir` writes the generated modules to `dir`. Default: the
  grammar's directory. When a generated module is already there,
  pococo renames it to `XS.Mod.old` (`XP.Mod.old`) before writing the
  new one, as C# does.
- `-frames dir` looks for the frame files `Parser.FRM` and
  `Scanner.FRM` in `dir`, and then in the grammar's directory; without
  it, in the grammar's directory only. Each file is looked for on its
  own, so one frame can be in `dir` and the other beside the grammar.
  A frame found in neither is looked for last in the installed frames
  (`share/pococo/frames` under the `PREFIX` pococo was built with), or
  in `$POCOCO_FRAMES` if it is set (set but empty: nowhere). The
  frames are in `frames/`.
- If there is a `Copyright.frame`, looked for the same way, pococo
  copies it to the top of both modules: a comment naming your
  license, say.
- `-module prefix` names the generated modules `prefixScanner` and
  `prefixParser`, in `prefixScanner.Mod` and `prefixParser.Mod`, in
  place of the grammar's name with `S` and `P`, as the grammar's
  `$module=prefix` does; it overrides that, with a warning. It is C#'s
  `-namespace`. The prefix must be an identifier.
- `-input bytes|utf8|detect` says what the generated scanner reads,
  as the grammar's `$input` does (below); it overrides that, with a
  warning.
- `-encoding latin1|utf8` says how pococo reads the grammar. Without
  it, pococo reads a grammar as C#'s Coco does: as UTF-8 if it starts
  with a byte order mark, and as Latin-1 if not.
- `-trace letters` switches on traces: the letters are C#'s, `A`
  (the automaton), `F` (the first and follow sets), `G` (the syntax
  graph), `I` (the computation of the first sets), `J` (the ANY and
  SYNC sets), `P` (statistics), `S` (the symbol table) and `X` (the
  cross reference). A letter it does not know is a command-line error.
  `-x` is `-trace X` and `-s` is `-trace F`; they can be combined:
  `-xs`.
- The traces go to `GrammarTrace.txt` in the output directory, named
  after the grammar (`CalcTrace.txt`), or `prefixTrace.txt` with
  `-module`; pococo says `trace output is in path`. A run with no
  traces writes none, and leaves one from an earlier run alone. (C#
  writes `trace.txt` beside the grammar.)

### Messages and exit status

Errors are reported as `file:line:col: (pos N) message`, where `N` is
the byte offset in the file, from 0, as V2.2 reported positions, and
warnings as `file:line:col: (pos N) warning: message`. Errors and
warnings go to standard error, and so does the last line, `N errors
detected` (`1 error detected`). The banner and the progress line
(`grammar.ATG checking ... +parser +scanner generated`) go to standard
output, and so does the usage that `-h` asks for; a wrong command line
writes `pococo:`, its error and the usage to standard error.

The exit status is 0 on success, 1 if the grammar has errors, a frame
file is missing or incomplete, or a module cannot be written, and 2 if
the command line is wrong. pococo writes the generated modules only
at the end, and only if everything succeeded, so a failed run writes
none of them. `tests/messages.txt` lists every message pococo gives,
with the test that gives it.

## The grammar notation

What follows is what differs from C#'s notation, as its User Manual
describes it. `src/Coco.ATG`, the grammar of grammars, is written in
this notation, and `examples/` and `tests/` show the rest.

### Oberon in the grammar

- **Actions, attributes and resolvers** hold Oberon. The declarations
  after `COMPILER X` (an `IMPORT` list, then constants, types,
  variables and procedures) are copied into the parser, inside its
  `Parse` procedure, where they can use what the actions use (below).
  Actions are read with the grammar's tokens, so an Oberon string
  holding a backslash, `"\"`, does not end where Oberon ends it: write
  `5CX`.
- **Two sections may follow those declarations**, in either order,
  each at most once:

  ```
  GLOBAL
    CONST maxNumber = 1000000;   (* module-level declarations *)
  FIELDS
    results*: LONGINT;           (* fields of the parser record *)
  ```

  `GLOBAL` holds what must be at module level, such as exported types
  and procedures: it is copied before the `Parser` type, so the
  parser's fields can use its types. `FIELDS` adds fields to the
  `Parser` record, where a program that runs the parser finds its
  results.
- **Attributes** are written `<...>`, or `<. ... .>` when they hold a
  `>`, as in `Show <. n, n > 9 .>`. Output attributes are VAR
  parameters: `Expr <VAR n: LONGINT>`.
- **A resolver**, `IF (condition)` at the start of an alternative, or
  of the body of an option or iteration, makes the parser test the
  condition, an Oberon expression, in place of the lookahead, so a
  grammar that is not LL(1) can be parsed. It may call procedures from
  the grammar's declarations, and use `la`, `t` and `scanner` (whose
  `ResetPeek` and `Peek` look ahead). `IF` is a keyword, so it cannot
  name a symbol. `tests/parser.ATG` has examples.
- **Comments** in a grammar are Oberon's, `(* ... *)`, and nest; C#'s
  `//` and `/* */` are not comments here.

### Characters, strings and tokens

- `'x'` is a character and `"..."` a string; both take the escapes
  `\\ \' \" \r \n \t \0 \a \b \f \v`, and `\uXXXX` or `\xXXXX` with
  exactly four hex digits, as in C#.
- A literal is the same token however it is written: `"a"`, `'a'` and
  `"a"` are one. (C# keeps each spelling, and makes them three.)
- A character set may hold characters up to `U+10FFFF` (C# stops at
  `U+FFFF`), so `ANY` holds every code point. A character above
  `￿` has no escape: write it as itself, in a grammar in UTF-8, or
  with `CHR(n)`. A surrogate, `\ud800` to `\udfff`, is not a
  character. A scanner that reads bytes never sees a character above
  `0FFX`, so its tokens and literals may use only `0X` to `0FFX`.
- `IGNORECASE` goes after the declarations, `GLOBAL` and `FIELDS`, and
  before `CHARACTERS`. It makes the scanner, the literals and the
  character sets ignore case: `A .. Z` are lowered in a scanner that
  reads bytes, and every letter pounicode's `Unicode.ToLower` lowers in
  one that reads code points. A token's `val` is as written.
- Identifiers may contain `_`.
- Lines in the input may end in LF, CR LF or CR. A lone CR reaches the
  grammar as LF, but a CR LF as CR then LF, so a grammar declares
  `eol = '\n'` and puts `'\r'` in `IGNORE`.

### Options and trace switches

Options are pragmas `$name=value`:

- `$checkEOF=false` leaves out the generated parser's check that the
  input ends after the start symbol; by default it reports "EOF
  expected" for text after it, as C#'s does. pococo itself reports text
  after a grammar's `END X.`.
- `$module=prefix` names the generated modules `prefixScanner` and
  `prefixParser` (C#'s `$namespace`); `-module` overrides it. The
  prefix must be an identifier, or empty, for none.
- `$input=bytes|utf8|detect` says what the generated scanner reads
  (PLAN.md D8). `bytes`, the default, reads bytes: a character is `0X`
  to `0FFX`, Latin-1. `utf8` reads UTF-8, a character a code point up
  to `U+10FFFF`, and skips a byte order mark at the start. `detect`
  reads UTF-8 if the input starts with a byte order mark, and bytes if
  not, as C#'s scanner does. `-input` overrides it. It must come
  before `CHARACTERS`, `TOKENS`, `PRAGMAS`, `COMMENTS` and `IGNORE`.

A grammar can also switch traces on with `$` and the letters of
`-trace`, or V2.2's digits: 0 is A, 1 F, 2 G, 3 I, 4 J, 6 S, 7 X and
8 P. They go to the trace file, as `-trace`'s do. An unknown option, a
value `$checkEOF` does not take, or a letter that is no trace switch
gives a warning; C# ignores them.

### V2.2's notation

pococo still reads grammars written for Coco/R V2.2
(`oberon-text/Coco.Tool` describes its notation):

- `CHR(n)` is a character, and may begin or end a range: `CHR(0) ..
  CHR(31)`.
- `'abc'`, a character of more than one character, is taken as the
  string `"abc"`, with the warning `use "..." for a string`.
- `IGNORE CASE` is `IGNORECASE`, with the warning `use IGNORECASE`. It
  must come before the other sections.
- The sections may come in any order, and more than once; one out of
  C#'s order (`CHARACTERS`, `TOKENS`, `PRAGMAS`, `COMMENTS`, `IGNORE`)
  gives a warning, `TOKENS should come before IGNORE`, as does a second
  `CHARACTERS`, `TOKENS` or `PRAGMAS`.

### Errors pococo reports that C# does not

- A comment not closed by the end of the input is an error, at the
  comment's start, in the grammar and in the input of a generated
  scanner. (C#'s scanner silently ends the input.)
- A string cut off by the end of the file in an action or in
  attributes is reported at the string, and an action or attributes
  not closed by the end of the file where they start.
- Text after `END X.` is an error, and no modules are written.

## The generated scanner

The scanner module `XS` holds `Token`, `Buffer`, `Errors` and
`Scanner`. `XS.OpenFile(name)` reads a file into a `Buffer` (NIL if it
cannot), all of it in memory, and `XS.OpenString(s)` takes a string.
`XS.NewScanner(buffer)` makes a scanner, whose `Scan` returns the next
`Token`, and whose `Peek` and `ResetPeek` look ahead. A token has its
`kind`, `pos` (the byte offset of its start, from 0), `line` and `col`
(from 1), and `val`, its text, a `POINTER TO ARRAY OF CHAR` ending in
`0X`. Input may contain any byte, `0X` included.

The scanner reports errors, such as a comment not closed, through its
`errors`, an `XS.Errors`, which writes `file:line:col: (pos N)
message` to standard error and counts them in `count`; its `Error` and
`Warning` take `line, col, pos, msg`, and `fileName`, if set, begins
each message. Oberon has no format strings, so to report another way,
extend `Errors` and override `Error` and `Warning` (C# has
`errMsgFormat`).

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

## The generated parser

The parser module `XP` holds `Errors` and `Parser`.
`XP.NewParser(scanner)` makes a parser, with its `errors`, an
`XP.Errors`, which extends `XS.Errors` with `SynErr(line, col, pos,
n)`, giving the message pococo made for syntax error `n`, and
`SemErr(line, col, pos, msg)`; the scanner shares it. `p.Parse`
parses, and `p.errors.count` says how many errors it found. Set
`p.errors.fileName` to begin each message with the file's name, or
give the parser an extension of `XP.Errors` to report them some other
way.

The productions become procedures nested inside `Parse`, after the
grammar's declarations. An action can use `t` (the token just
recognized: `t.val^` is its text), `la` (the lookahead token), `p`
(the parser, whose `FIELDS` it may set), `SemErr(msg)` and
`Warning(msg)`, which report at `t`. A production must not be named
after one of `Parse`'s locals or helpers (`p`, `t`, `la`, `errDist`,
`scanner`, `SynErr`, `SemErr`, `Warning`, `Get`, `Expect`, `StartOf`,
`ExpectWeak`, `WeakSeparator`, `Parse`; also `symSet`, `setSize`,
`maxT` and `minErrDist`): pococo reports one that is.

Each scanner and parser has its own state, so several can run at once:
an action may even make another parser with `NewParser` and run it to
the end before its own goes on (`examples/include/`). Neither module
needs a runtime module from pococo.

A main program reads the file, makes a scanner and a parser, and
parses:

```oberon
buffer := CalcS.OpenFile(name);
IF buffer = NIL THEN (* cannot read name *) END;
parser := CalcP.NewParser(CalcS.NewScanner(buffer));
parser.errors.fileName := CalcS.NewString(name);
parser.Parse;
IF parser.errors.count = 0 THEN (* use parser's FIELDS *) END
```

## pococo as a library

The module `Coco` is Coco/R as a library, with no module state, so a
program can compile any number of grammars in one process:

```oberon
ok := Coco.Compile(srcName, frameDir, lastFrameDir, outDir, module,
                   ddt, input, encoding, errors)
```

does what the command line does once it has read its arguments, and
returns TRUE if there were no errors and the modules were written.
`""` for `frameDir` or `outDir` is the grammar's directory, and for
`lastFrameDir` no installed frames; `module`, `input` and `encoding`
are `-module`, `-input` and `-encoding`, `""` for none; `ddt` holds
the trace letters. `errors` NIL reports to standard error, as pococo
does. `CocoMain` is the command line, and `tests/TwiceTest.Mod` an
example.

## Differences from Coco/R for C#, in short

- The program is `pococo`, and it generates Oberon-2 for poc: the
  modules `XS` and `XP`, or `prefixScanner` and `prefixParser`, in
  place of `Scanner.cs` and `Parser.cs`.
- The grammar's declarations, `GLOBAL` and `FIELDS` take the place of
  C#'s class members; attributes and actions are Oberon.
- Comments in grammars are `(* *)`, nested.
- V2.2's notation is still read.
- A literal is one token however it is written.
- Characters go up to `U+10FFFF`; what the generated scanner reads is
  chosen with `$input` or `-input`, bytes by default.
- `-encoding` says how the grammar is read.
- Messages give the byte offset, `(pos N)`, and go to standard error;
  the generated `Errors` is extended to report another way.
- More errors and warnings: comments, strings, actions and attributes
  left open, text after the grammar, unknown options and trace
  letters.
- The trace file is named after the grammar, in the output directory.
- A frame starts after its `-->begin` line, and the installed frames
  are looked in last.

PLAN.md gives each decision and its reason, in the "Decided" entries
of D3 to D8.

### Not carried over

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

## Examples

- `examples/calc/`: a calculator, a grammar using `GLOBAL` and
  `FIELDS`, a main module, and the input it is tested on.
- `examples/context/`: a grammar with a `CONTEXT` token.
- `examples/include/`: the calculator with an `include "file"`
  statement, whose action parses the file with a parser of its own.
- `examples/taste/`: Taste, C#'s example compiler (D9.1): `taste
  prog.TAS [input]` compiles a program, lists its code and runs it on
  a stack machine, its `read` statements reading `input` or standard
  input. Its symbol table is in the grammar's declarations, and its
  code generator, `CodeGen`, is a module of its own.

`make test` generates, compiles and runs each of them.

## Layout

- `Coco.Cod`: the original distribution, an Oberon `AsciiCoder`
  archive.
- `oberon-text/`: its files decoded, in Oberon V4 Text format, as they
  came.
- `src/`: the sources. `Coco.ATG` is the grammar of grammars, and
  `CocoS.Mod` and `CocoP.Mod` the scanner and parser pococo generates
  from it, committed so that pococo can be built (see "Changing
  pococo" below). `Tab`, `DFA` and `ParserGen` are the symbol table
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
- `tests/`: grammars, the messages and traces pococo gives for them,
  `messages.txt`, and test programs for the scanners and parsers it
  generates, its sets, and its use as a library.
- `COPYING`: the GNU General Public License, version 2 (see below).
- `PLAN.md`: what was done and what is left.

## Changing pococo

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
`CR.ATG`). D5 to D8 brought C#'s notation, its checks, its generated
code's features and Unicode input; D9 renamed the program `pococo`.

## License

Coco/R V2.2's ETH sources (`Coco.Cod`, `oberon-text/`, and `src/` in
the first commit and at the tag `v2.2-poc`) came with no license
statement.

pococo, in `src/`, is derived from Coco/R for C#, Copyright (c)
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

So the scanners and parsers pococo generates for your grammars are
not covered by the GPL, nor is the code pococo copies into them from
the frames, `frames/Parser.FRM` and `frames/Scanner.FRM`. The frames
themselves are GPL, with the exceptions: each says so in a comment
before its `-->begin`, which pococo does not copy. pococo's own
generated modules, `src/CocoS.Mod` and `src/CocoP.Mod`, are part of
Coco/R and GPL: `src/Copyright.frame` puts the notice at their top.
