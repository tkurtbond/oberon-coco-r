# Coco/R for poc

Coco/R V2.2, the compiler generator by Hanspeter Mössenböck, in its
Oberon version from ETH, ported to build with poc, the Peaseblossom
Oberon-2 compiler (`~/Repos/Oberon/Peaseblossom`).

Coco/R takes an attributed grammar (`.ATG`) and generates a recursive
descent parser and a scanner for it, as Oberon modules: for a grammar
named `X`, `XS.Mod` (the scanner) and `XP.Mod` (the parser).

## Building

```sh
make          # build build/coco
make test     # coco regenerates its own scanner and parser unchanged,
              # the examples generate, compile and run, and
              # build/next/coco gives the messages expected
make next     # build build/next/coco, the new design (see below)
make clean
```

`POC=/path/to/poc make` uses another poc.

## Using it

```
coco [-x] [-s] [-frames dir] [-o dir] grammar.ATG
```

- `-x` prints a cross-reference list.
- `-s` prints the start symbols and followers of each nonterminal.
  Options can be combined: `-xs`.
- `-frames dir` reads the frame files `Parser.FRM` and `Scanner.FRM`
  from `dir`. They are in `src/`. Default: the grammar's directory.
- `-o dir` writes the generated modules to `dir`. Default: the
  grammar's directory.

Errors are reported as `file:line:col: (pos N) message`, where `N` is
the byte offset in the file, from 0, as V2.2 reported positions. The exit status is 0
on success, 1 if the grammar has errors or a frame file is missing,
2 if the command line is wrong, and 99 if poc's `Files` cannot create
an output file (it says `-- file not created: <path>`). Coco writes the
generated modules only at the end, and only if everything succeeded,
so a failed run writes none of them. A grammar can also set
the trace switches with the pragma `$digits` (see the comment at the
top of `src/Coco.Mod`).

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
declares `eol = CHR(10)` and ignores CHR(13).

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
main module, and the input it is tested on. `examples/include/` adds an
`include "file"` statement, whose action parses the file with a parser
of its own.

## Layout

- `Coco.Cod`: the original distribution, an Oberon `AsciiCoder`
  archive.
- `oberon-text/`: its files decoded, in Oberon V4 Text format, as they
  came.
- `src/`: the sources, as plain text, ported. The first commit holds
  them as they came, so `git diff <first commit> HEAD -- src` shows
  the port.
- `examples/calc/`: a small grammar, used by `make test`.
- `examples/context/`: a grammar with a `CONTEXT` token (B3), used by
  `make test`.
- `examples/include/`: the calculator with an `include` statement,
  which runs a second parser from an action (D3.7), used by
  `make test`.
- `target/calc/`: the scanner and parser that D3's frames generate,
  written by hand first (D3.1), used by `make test`.
- `tests/`: grammars with errors, and the messages Coco gives for them.
- `next/`: the new Coco, which ports the design of Coco/R for C#
  (PLAN.md D4), and `next/tests/`, the messages it gives.
- `COPYING`: the GNU General Public License, version 2 (see below).
- `PLAN.md`: what was done and what is left.

`src/Coco.Tool` is the original's tool text, which describes how Coco
was used within the Oberon system; it also explains the grammar
notation, with examples.

## The port

The ETH sources compiled with poc almost unchanged. The port:

- drops the obsolete `PROCEDURE *` marker (in `CRA.Mod`, `CRX.Mod`);
- adds `CRF.Mod`, which reads and writes plain text files, in place of
  `Texts.Open` and `Texts.Close`, which write Oberon's binary format;
- rewrites `Coco.Mod` from an Oberon command (`Coco.Compile`) into a
  program with a command line;
- adds `CRT.generated`, set by the grammar's final action in `CR.ATG`
  and `CRP.Mod`, so `coco` can exit with a failing status.

## The new design (next/)

PLAN.md D4 replaces V2.2's internals, module globals with fixed limits
(300 symbols, 1500 graph nodes, ...), with the design of Coco/R for C#:
a `Tab` object (symbols, graph, sets, checks), a `DFA` object (the
automaton and the scanner generator) and a `ParserGen` object, with no
limits but memory. It is built in `next/` and moves into `src/` when
it can reproduce itself (D4.7).

`next/Coco.ATG` is the grammar of grammars, with the C# version's
actions in Oberon. It is written in V2.2's notation, which it also
describes for now, so `build/coco` generates its scanner and parser
(`make next` does that, in `build/next`). So far (D4.1) `Tab`, `DFA`
and `ParserGen` are stand-ins: `build/next/coco` reads a grammar and
reports its errors, with the C# version's messages, but neither checks
the grammar nor generates anything.

## License

Coco/R V2.2's ETH sources (`Coco.Cod`, `oberon-text/`, and `src/`)
came with no license statement.

The new Coco in `next/` is derived from Coco/R for C#, Copyright (c)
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
covered by the GPL.
