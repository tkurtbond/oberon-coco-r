# AGENTS.md

Working notes for an agent in this repo: Coco/R V2.2, the ETH Oberon
version of the compiler generator, ported to build with poc, the
Peaseblossom Oberon-2 compiler (`~/Repos/Oberon/Peaseblossom`, installed
as `/usr/bin/poc`). `README.md` says what it is and how to use it;
`PLAN.md` holds the work, numbered D (development), E (enhancements),
B (bug fixes). Cite the ID in commit messages.

## Build / test

```sh
make           # build/coco
make test      # bootstrap check and examples/; ends "all tests passed"
make clean
```

- poc writes `.sym`, `.ll` and `.o` beside the sources it compiles, so
  the `GNUmakefile` symlinks the sources into `build/` and runs poc
  there. A new module goes in `MODULES`.
- `make test` is the specification: `coco` run on `src/CR.ATG` must
  regenerate `src/CRS.Mod` and `src/CRP.Mod` byte for byte.

## Layout and what may change

- `Coco.Cod`, `oberon-text/`: the distribution as it came. Never edit.
- `src/`: the sources, plain text with LF line ends. The first commit
  holds them unported; `git diff <first commit> HEAD -- src` is the
  port. Keep changes to the ETH modules small and marked, so that diff
  stays readable.
- `src/CRF.Mod`, `src/Coco.Mod`: the port's own code (files, the
  command line).
- `src/Parser.FRM`, `src/Scanner.FRM`: the frames the generated modules
  are copied from; `-->name` marks where CRX and CRA insert code.
- `target/calc`: the reentrant scanner and parser that D3's new frames
  are to generate, written by hand (PLAN.md D3.1). `make test` builds
  and runs them. "grammar:" comments mark the parts made per grammar.
- `tests/`: grammars Coco is run on to check its messages, with the
  output expected.
- `next/`: the new Coco, the C# design (PLAN.md D4). `make next` builds
  `build/next/coco`: `build/coco` generates `CocoS.Mod` and `CocoP.Mod`
  from `next/Coco.ATG` into `build/next` (not committed), and poc
  compiles them with `next/*.Mod` and `src/CRF.Mod`. A new module goes
  in `NEXT_MODULES`. `next/Coco.Mod` is a library (`Coco.Compile`, D4.6),
  with no module state; `next/CocoMain.Mod` is the command line. It writes the scanner (`<Grammar>S.Mod`, D4.4) and
  the parser (`<Grammar>P.Mod`, D4.5) from `src/`'s frames, so it runs
  with `-frames src`. `make test-next` (part of `make test`) checks its
  messages and traces against `next/tests/expected-*.txt` (a grammar
  per check of Tab's and DFA's, `trace.ATG`, the automaton of
  `states.ATG`, and `parser.ATG`); runs `next/tests/ScanTest.Mod` on
  `states.txt` with the scanner made from `states.ATG`
  (`expected-scan.txt`) and `next/tests/ParseTest.Mod` on `parse.txt`
  with the parser made from `parser.ATG` (`expected-parse.txt`); runs
  `next/tests/SetTest.Mod`, the tests of the sets and Tab's lists
  (`expected-sets.txt`); and checks the fixed point: a coco built from
  the `CocoS.Mod` and `CocoP.Mod` that `build/next/coco` writes
  writes them again, byte for byte (`build/next/fix`); and runs
  `next/tests/TwiceTest.Mod`, which compiles several grammars, some
  with errors, in one process (`expected-twice.txt`). Its modules are GPL
  (`COPYING`): each starts with a comment naming its C# origin and the
  license; keep that in new ones.

## Things to know

- **CRS.Mod and CRP.Mod are generated** from `CR.ATG` with
  `Scanner.FRM` and `Parser.FRM`. Change the grammar or the frames,
  then regenerate them (`build/coco -o src src/CR.ATG`, or into a
  scratch directory and copy) and commit them together. A change made
  only by hand in CRP.Mod or CRS.Mod fails `make test`.
- **Line ends: the grammar is read as bytes, frames as Oberon texts.**
  Since D3.2 Coco reads the grammar with `CRS.OpenFile` into a
  `CRS.Buffer`; the scanners (`EOL = 0AX`) make a lone CR an LF and
  give CR LF as CR then LF, so grammars say `eol = CHR(10)` and put
  `CHR(13)` in `IGNORE`. Frames are still read with `CRF.OpenFrame`,
  which makes every line end a CR, and output written with
  `CRF.Store`, which makes CRs LFs: read them through CRF, never with
  `Texts.Open` on a plain file.
- **A frame change that the running coco cannot generate** (new
  `-->` markers, or ones moved: CRX and CRA consume them in a fixed
  order, `GenCompiler`'s and `WriteScanner`'s, so moving `NewParser`
  before `Parse` moved a `-->scanner` in CRX too) needs a bootstrap: in a scratch directory, build a
  coco from the committed `CRS.Mod` and the new CRA/CRX/Coco, generate
  the new `CRS.Mod` with it, copy that to `src`, then `make` and check
  the fixed point with `make test`.
- **Coco's front end uses the generated interface** (D3.6): CR.ATG's
  actions read `t` and `la` (`t.val`, `t.pos`, `la.pos`, `la.col`) and
  report errors with `CocoErr(nr)`, which maps the number to a message
  and calls `SemErr`. CRA cannot reach the parser: it records its first
  error in `CRA.errNr`, which CR.ATG's `CRAErr` reports after the CRA
  calls. `CRX.src` is the grammar's `Buffer`, set by Coco.Mod.
- **Generated parsers nest the grammar's declarations and productions
  inside `Parse`**, after `SynErr`, `SemErr` and `Warning` and before
  `Get` (so pragma actions can use the declarations). poc accepts
  CONST/VAR after procedures in a declaration sequence, but needs a
  procedure declared before it is called.
- **Texts.WriteLn writes a CR**; the code generators' `$` in `PutS`
  strings is a line end too. Both become LF on output.
- Generated code must compile with poc: test a change to the code
  generators (CRA, CRX) or the frames with `make test`, whose
  `examples/calc` and `examples/context` (a CONTEXT token) cover
  grammars other than Coco's own.
- `Oberon.Log` echoes to standard output; `Oberon.Par` and selections
  do not apply. `HALT(n)` exits with status n.
- The size model is poc's default, `-O2` (INTEGER 16 bits), matching
  the Oberon system's (PLAN.md E4).
- Temporary files go in `/usr/local/sw/tmp`, not `/tmp`.
- **Coco/R for C# is the reference for next/.** Its sources are in
  `/usr/local/sw/src/coco-r/CS/src`. To build it, copy the `*.cs` and
  `*.frame` files to a scratch directory, add a `coco.csproj` (Sdk
  `Microsoft.NET.Sdk`, `OutputType` Exe, `TargetFramework` net10.0), and
  run `dotnet build -c Release -o out`. Run it as `out/Coco g.atg -o dir
  -frames dir -trace FX`; it writes its traces to `trace.txt` beside
  the grammar. Its notation is D5's. It has no `CHR(n)` (use `'\n'`),
  its comments are `/* */`, and IGNORE comes last among the
  declarations. Plain grammars written with strings and no actions read
  the same in both.
