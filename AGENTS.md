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
  `-->` markers, say) needs a bootstrap: in a scratch directory, build a
  coco from the committed `CRS.Mod` and the new CRA/CRX/Coco, generate
  the new `CRS.Mod` with it, copy that to `src`, then `make` and check
  the fixed point with `make test`.
- **The scanner frame keeps a V2.2 bridge until D3.6**: besides the
  `Scanner` object (`NewScanner`, `Scan`, `Peek`), `Reset` makes one
  module-level `scanner`, whose `Scan` keeps V2.2's globals (`pos`,
  `len`, `nextPos`, ...) up to date, skipping pragmas as V2.2's parser
  did, and `Error` gets the comment-not-closed error. Only CR.ATG's
  actions use them (`CRS.pos`, `CRS.GetName`, `CocoErr` through
  `CRS.Error`); the generated parsers do not.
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
