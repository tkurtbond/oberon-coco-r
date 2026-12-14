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
              # and examples/calc and examples/context generate,
              # compile and run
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

Errors are reported as `file:line:col: message`. The exit status is 0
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
`file:line:col: message` to standard error). The parser frame still
uses V2.2's interface, `XS.Reset(buffer, errorProc)` and `XS.Get`, until
PLAN.md D3.6. Input may contain any byte, `0X` included. The parser module `XP`
has `XP.Errors`, which extends `XS.Errors` with `SynErr(line, col, n)`,
giving the message Coco made for syntax error `n`, and
`SemErr(line, col, msg)`; `XP.NewErrors()` makes one. Until the parser
is an object (PLAN.md D3.5), it reports a syntax error through the
error procedure given to `XS.Reset`, which can pass it on to `SynErr`
as `examples/calc/CalcMain.Mod` does. Lines may end in LF,
CR LF or CR. A lone CR reaches the grammar as LF, but a CR LF as CR
then LF, so a grammar declares `eol = CHR(10)` and ignores CHR(13).
`examples/calc/` shows a complete program: a grammar, a main module,
and the input it is tested on.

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
