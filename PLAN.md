# PLAN.md

The port of Coco/R V2.2 (Oberon, ETH) to poc, and the work after it.

## Conventions for this plan

- Three sections: **Development**, the stages that build the project
  (D1, D2, ...); **Enhancements**, new functionality (E1, E2, ...);
  **Bug Fixes**, defects (B1, B2, ...).
- An ID is never reused or renumbered, even after its work is done or
  dropped. A new effort takes the next unused number in its section.
- A phase is the effort's ID plus a number: Phase D2.1. An item within
  a phase adds a letter: D2.1a.
- Heading levels: `##` a section, `###` one effort, `####` a phase or
  other part of an effort, `#####` an item within a phase.
- Each effort's state is in its text (Done, Open, Fixed). Commit
  messages cite its ID.

## Development

### Development D1: Unpack the distribution

Done. `Coco.Cod` is an `AsciiCoder.DecodeFiles %` archive: each file
compressed with `AsciiCoder.Compress`, then coded 3 bytes to 4
characters from `0` (48). Decoded with a Python port of
`AsciiCoder.Decode` and `Expand`, every file's end check passing, into
`oberon-text/` (Oberon V4 Texts); their text, with CR line ends made
LF, HistoryElems (`1CX`) and two stray `0FEX` bytes dropped, is in
`src/`. The decoder was not kept; the module it ports is
`/usr/local/sw/src/lang/Oberon/OberonPlus/OberonIDE_linux_x86_64/demos/OberonSystem3/AsciiCoder.Mod`.

### Development D2: Build with poc

Done.

#### Phase D2.1: Compile the modules

Done. Only `PROCEDURE *Show` (CRA, CRX) failed; the marker is gone.
poc's `Texts` and `Oberon` (voc's) serve the rest.

#### Phase D2.2: Plain text files

Done. `CRF.Mod`: `Open` reads a file into a text with every line end a
CR, which CRS, the generated scanners and CRX's source copying expect;
`Store` writes a text with CRs made LFs, ending in a line end.
`OpenFrame` and `StoreOutput` use `CRF.frameDir` and `CRF.outDir`.

#### Phase D2.3: A command-line program

Done. `Coco.Mod`: `coco [-x] [-s] [-frames dir] [-o dir] grammar.ATG`,
errors as `file:line:col: message`, exit status 1 on errors, 2 on a bad
command line. `CRT.generated` carries the grammar's result out of the
parser.

#### Phase D2.4: Tests

Done. `make test`: CR.ATG regenerates CRS.Mod and CRP.Mod unchanged
(and a coco built from those reproduces them); `examples/calc`
generates, compiles and runs.

## Enhancements

### Enhancement E1: Install

Open. A `make install` that puts `coco` on PATH and the frame files
where it finds them without `-frames`, e.g. `$(PREFIX)/share/coco`,
with `coco` looking there after the grammar's directory.

### Enhancement E2: Diagnostics on standard error

Open. Everything goes to `Oberon.Log`, which is standard output. Errors
(Coco's `Error`, CRT's grammar checks) would go to standard error, as
poc's do; the progress line (`checking +parser +scanner done`) and the
traces stay on standard output.

### Enhancement E3: Line and column in generated compilers' errors

Open. A generated parser calls its error procedure with a position
only. A helper in CRF (`LineCol(t, pos, line, col)`, as in Coco.Mod)
would let a compiler report `file:line:col`, and `examples/calc` would
show it.

### Enhancement E4: Size model

Open. Built with the default `-O2` (16-bit INTEGER, as on the Oberon
system). Check the limits that follow (CRS's `col` and line counts,
table sizes in CRT) and whether `-OC` builds and passes `make test`.

### Enhancement E5: Documentation of the grammar notation

Open. `src/Coco.Tool` is the only guide in the repo and is written for
the Oberon system. Write a plain guide to the notation and to writing a
main module for a generated compiler, or find Coco.Report and point to
it.

## Bug Fixes

### Bug B1: A missing frame file stops coco without its path

Fixed. CRA and CRX printed `Scanner.FRM not found` (or `Parser.FRM`)
and stopped with `HALT(99)`. `CRF.OpenFrame` now checks for them: a
missing frame file gives `coco: frame file <path> not found; give the
frame files' directory with -frames`, an empty one `coco: frame file
<path> is empty`, and either stops coco with status 1.

### Bug B2: A failed run leaves some generated modules written

Fixed. CRX wrote the parser as soon as it was made, before CRA opened
`Scanner.FRM`; so a missing scanner frame, or a scanner that could not
be made deterministic (CRA.WriteScanner's `ok`), left `XP.Mod` written
by a run that failed, and the original wrote `XS.Mod` even then.
`CRF.StoreOutput` now only keeps each module; Coco writes them with
`CRF.WriteOutputs` after the parse, and only if `CRT.generated`. If the
output directory cannot be written, poc's `Files` stops coco itself,
with `-- file not created: <path>` and status 99, before anything is
written.
