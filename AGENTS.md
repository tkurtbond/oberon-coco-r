# AGENTS.md

Working notes for an agent in this repo: Coco/R, the compiler
generator, in Oberon-2, built with poc, the Peaseblossom Oberon-2
compiler (`~/Repos/Oberon/Peaseblossom`, installed as `/usr/bin/poc`).
It began as a port of Coco/R V2.2, the ETH Oberon version (the first
commit, and the tag `v2.2-poc`); since PLAN.md D4 it has the design of
Coco/R for C#. `README.md` says what it is and how to build it;
`docs/reference-manual.md`, the Reference Manual, documents it
completely; `docs/user-manual.md`, the User Manual, shows how to use
it by examples;
`PLAN.md` holds the work, numbered D (development), E (enhancements),
B (bug fixes). Cite the ID in commit messages.

## Build / test

```sh
make           # build/pococo
make test      # bootstrap check, tests/, examples/; ends "all tests passed"
make test-oc   # the same under -OC, in build-oc/tree; ends "... under -OC"
make install   # bin/pococo, the man page, the frames, under PREFIX (~/.local)
make clean
```

- poc writes `.sym`, `.ll` and `.o` beside the sources it compiles, so
  the `GNUmakefile` symlinks the sources into `build/` and runs poc
  there. A new module goes in `MODULES`.
- `make test` is the specification. It checks:
  - the bootstrap: `pococo` run on `src/Coco.ATG` must regenerate
    `src/CocoS.Mod` and `src/CocoP.Mod` byte for byte, also from CR LF
    and CR copies of the grammar;
  - its messages and traces against `tests/expected-*.txt`: the
    grammars that must read cleanly (`expected-good.txt`), a grammar
    per check of Tab's and DFA's, `trace.ATG`, the automaton of
    `states.ATG`, `parser.ATG`, and the notation of `chars.ATG`,
    `badchars.ATG`, `decls.ATG` and `order.ATG`, and the errors of
    actions and attributes cut off, `actions.ATG`, `open-action.ATG`,
    `open-attrs.ATG` and `open-string.ATG`, the options and trace
    letters of `options.ATG`, and text after the grammar,
    `after-end.ATG`, and resolvers, `resolvers.ATG` and
    `open-resolver.ATG`, and Unicode input, `uni.ATG`, `latin1.ATG` and
    `input.ATG`, and the errors no other test gave (PLAN.md D9.2),
    `semantic.ATG`, `noscanner.ATG`, `nogram.ATG` and `sync.ATG`; and
    which messages go to standard output and which to standard error
    (`expected-streams.txt`);
  - the command line's errors, and an output directory that cannot be
    written (`expected-cmdline.txt`);
  - that each of poCoco/R's errors and warnings is in the expected file
    `tests/messages.txt` names for it: a new message goes there, with
    a test that gives it; and that each is in
    `docs/reference-manual.md`, so a new message is explained there
    too (§8), on one line, as `grep -F` finds it;
  - the frames: looked for in `-frames`, then beside the grammar,
    `tests/frames/Copyright.frame` copied first, the old modules kept
    as `.old`, and the errors of a frame without `-->begin` or a
    marker (`expected-frames.txt`); and, after `make install` below
    `build/inst`, the installed frames found through `POCOCO_FRAMES`,
    and the message naming every directory searched
    (`expected-frames-installed.txt`);
  - the man page: `mandoc -T lint -W warning` finds nothing, and its
    SYNOPSIS is `pococo`'s usage line;
  - the trace files (`expected-trace-run.txt`), named after the grammar
    or the `-module` prefix, and `tests/trace.ATG`'s traces, which may
    differ from C#'s (`expected-trace-cs.txt`, made by C#'s Coco) only
    as `expected-trace-cs.diff` says;
  - the module names: calc made with `$module=`, `-module`, both, an
    empty prefix and bad ones (`expected-module.txt`), and its main
    program built and run against the renamed modules;
  - `tests/ScanTest.Mod` on `states.txt`, with the scanner made from
    `states.ATG` (`expected-scan.txt`), and `tests/ParseTest.Mod` on
    `parse.txt`, with the parser made from `parser.ATG`
    (`expected-parse.txt`) and on `parse-eof.txt`, text after the end
    (`expected-parse-eof.txt`), and `tests/CharsTest.Mod` on `chars.txt`
    and `tests/DeclsTest.Mod` on `decls.txt`, with the scanners made
    from `chars.ATG` and `decls.ATG` (`expected-chars-scan.txt`,
    `expected-decls-scan.txt`);
  - Unicode input (PLAN.md D8): `tests/UniTest.Mod` on `uni.txt` with
    the UTF-8 scanner made from `uni.ATG` (`expected-uni-scan.txt`),
    and made with `-input detect`, on `uni.txt` with and without a
    byte order mark (`expected-uni-detect.txt`); `uni-raw.ATG`, the
    same grammar in UTF-8, must give the same modules; and `-input`,
    `-encoding` and the Latin-1 `latin1.ATG`
    (`expected-input-flags.txt`);
  - `tests/SetTest.Mod`, the sets and Tab's lists (`expected-sets.txt`);
  - `tests/TwiceTest.Mod`, which compiles several grammars, some with
    errors, in one process (`expected-twice.txt`), and must write the
    same modules as separate runs and none for a run with errors;
  - the examples, generated, compiled and run, and `target/calc`;
    the User Manual's examples (first, scanner, errors, recovery,
    resolvers, ignorecase; `EXAMPLES` in GNUmakefile), each run on
    its `*.txt` inputs and compared with `expected-<input>.txt`;
  - the User Manual's quotes: a code block after a
    `<!-- file: path -->` line must appear, as whole lines, in that
    file (`tests/quotes.awk`);
    Taste's listing and output (`examples/taste/expected.txt`; C#'s,
    but for the addresses after a 4-byte CONST), from a file and from
    standard input, and its errors (`expected-errors.txt`).

## Layout and what may change

- `Coco.Cod`, `oberon-text/`: the distribution as it came. Never edit.
- `src/`: the sources, plain text with LF line ends. `Coco.ATG` is the
  grammar of grammars; `CocoS.Mod` and `CocoP.Mod` are generated from
  it. `Tab`, `DFA`, `ParserGen`, `BitSet` and `CharSet` port C#'s
  classes; `Coco.Mod` is a library (`Coco.Compile`, D4.6), with no
  module state, and `CocoMain.Mod` the command line. `CRF.Mod` reads
  and writes plain text files. These modules are GPL (`COPYING`): each
  starts with a comment naming its C# origin, or the port, and the
  license; keep that in new ones.
- `src/Copyright.frame`: the GPL notice Coco copies to the top of
  `CocoS.Mod` and `CocoP.Mod`, found beside `Coco.ATG` (PLAN.md D7.4).
  It must not go in `frames/`, or every module `make test` generates
  would get it.
- `frames/Parser.FRM`, `frames/Scanner.FRM`: the frames the generated
  modules are copied from, from the line after `-->begin`; the GPL
  comment before it is not copied. `-->name` marks where ParserGen and
  DFA insert code; Tab's `CopyFramePart` reports a missing marker. No
  marker may appear in the comment before `-->begin`, as text. The
  markers must be used in the order they come in the frame:
  `DFA.WriteScanner` writes Scanner.FRM's in that order, and a new one
  goes in both at once. Most of D8's (`-->imports`, `-->read`,
  `-->addch`, ...) are empty in a byte scanner, or hold its old code.
- `target/calc`: the reentrant scanner and parser that D3's new frames
  are to generate, written by hand (PLAN.md D3.1). `make test` builds
  and runs them. "grammar:" comments mark the parts made per grammar.
- `tests/`: grammars Coco is run on, the output expected, and the test
  programs above. `tests/testsuite/` is C# Coco/R's test suite,
  translated (PLAN.md E9.1); its `expected-*.txt` are poCoco/R's output.
- `tools/`: the scripts that compare poCoco/R with C# Coco/R (PLAN.md
  E9). `make test` does not use them. A change to what poCoco/R reports
  or traces can be checked against C# with `tools/compare-cs.sh`.
- `examples/`: calc, context (a CONTEXT token), include (a parser
  run from an action) and taste (C#'s Taste, PLAN.md D9.1), with their
  input and output; and the User Manual's first, scanner, errors,
  recovery, resolvers and ignorecase (PLAN.md D9.5); ast, Taste
  parsed into a tree (PLAN.md E8), whose output must match the Java
  original's; and oberon2,
  poc's Oberon-2 with -strict (PLAN.md E7), which `make test` also runs
  on poc's sources in `POCSRC` (default `../Peaseblossom/src`). A
  change to an example the User Manual quotes means changing the
  quote too, or `make test` fails.
- `man/pococo.1`: the man page, in mdoc. Keep its SYNOPSIS and options
  in step with `CocoMain`'s usage line; `make test` checks the
  SYNOPSIS, and the sections must stay in mdoc's order.

## Things to know

- **Indent with two spaces, never tabs** (PLAN.md E11): the modules,
  the frames, and the code DFA, ParserGen and Tab write into the
  generated modules. Only `GNUmakefile`, `oberon-text/`,
  `tests/testsuite/` and the Taste programs keep tabs.
- **CocoS.Mod and CocoP.Mod are generated** from `Coco.ATG` with
  `frames/Scanner.FRM`, `frames/Parser.FRM` and `src/Copyright.frame`.
  Change the grammar or the frames, then regenerate them
  (`build/pococo -frames frames -o src src/Coco.ATG`; it leaves
  `src/*.Mod.old`, which git ignores),
  rebuild, run `make test`, and commit them together. A change made
  only by hand in CocoS.Mod or CocoP.Mod fails `make test`.
- **A feature Coco.ATG is to use must be in poCoco/R first**: add it to
  Tab, DFA, ParserGen or the frames, build, regenerate; only then use
  it in Coco.ATG, build, and regenerate again. Keep a working `pococo`
  (`build/pococo`, or one built from the last commit) at hand while doing
  so.
- **CRF.Store makes the file with `Platform.New` before writing it**
  (PLAN.md B4): poc's `Files.New` makes nothing on disk, and halts the
  program with status 99 when a file cannot be made, so a module that
  cannot be written would never be reported as "cannot write".
- **docs/reference-manual.md documents poCoco/R completely** (the
  notation, the command line, the generated modules, the frames,
  `Coco.Compile`, every message, the differences from C# and V2.2); a
  change to any of those goes there, and in `man/pococo.1` if it is
  the command line (PLAN.md D9.4). Its Contents list links to its `##`
  and `###` headings, and its cross references are `§n.n`: keep them
  in step when a section is added or moved. README.md gives only a
  short overview pointing to its sections.
- **Names**: the project is poCoco/R, its command is `pococo`, and its
  directory, repository and tarballs are `pococo-r`. In the docs,
  prose about the project or the tool as a whole says poCoco/R; the
  command, where it is typed, run or installed, is `` `pococo` `` in
  code font. Identifiers (`POCOCO_FRAMES`, `PococoConfig`) and quoted
  messages (`pococo: unknown option`) keep their spelling.
- **Releases** (PLAN.md E23): tagged `vX.Y.Z`, as poc's are, signed,
  with the message "poCoco/R X.Y.Z"; Z for fixes only, Y for new
  features. Each has a GitHub release titled "poCoco/R X.Y.Z" with
  `pococo-r-X.Y.Z.tar.gz` (`git archive --prefix=pococo-r-X.Y.Z/`)
  and its signature, `pococo-r-X.Y.Z.tar.gz.asc`. The user signs the
  tag and the tarball. The first release, `v1.0`, predates the scheme
  and keeps its tag.
- **Line ends: the grammar is read as bytes, frames as Oberon texts.**
  Coco reads the grammar with `CocoS.OpenFile` into a `CocoS.Buffer`;
  the scanners (`EOL = 0AX`) make a lone CR an LF and give CR LF as CR
  then LF, so grammars say `eol = '\n'` and put `'\r'` in
  `IGNORE`. Frames are read with `CRF.Open` (through `Tab.OpenFrame`),
  which makes every line end a CR, and output written with
  `CRF.Store`, which makes CRs LFs: read them through CRF, never with
  `Texts.Open` on a plain file.
- **Coco's front end uses the generated interface**: Coco.ATG's
  actions read `t` and `la` and report errors with `SemErr`. Tab, DFA
  and ParserGen report through the `CocoS.Errors` they are given.
  `ParserGen.src` is the grammar's `Buffer`, which the actions are
  copied from.
- **Do not pipe `pococo` into `head`.** SIGPIPE kills it, and poc's Texts
  runtime leaves its `.tmp.N.PID` files behind in the current
  directory. Write the output to a file in `/usr/local/sw/tmp` instead.
- **Generated parsers nest the grammar's declarations and productions
  inside `Parse`**, after `SynErr`, `SemErr` and `Warning` and before
  `Get` (so pragma actions can use the declarations). poc accepts
  CONST/VAR after procedures in a declaration sequence, but needs a
  procedure declared before it is called.
- **Token constants** (PLAN.md D7.3): both generated modules declare
  `nameSym*` for each named token and pragma, and `maxT*`. A frame's
  own names must not end in `Sym`, or a token could clash with them
  (the scanner's no-token kind is `noKind`).
- **Texts.WriteLn writes a CR**; the code generators' `$` in `PutS`
  strings is a line end too. Both become LF on output.
- Generated code must compile with poc: test a change to the code
  generators (DFA, ParserGen) or the frames with `make test`, whose
  examples and `tests/states.ATG`, `tests/parser.ATG`,
  `tests/chars.ATG` and `tests/decls.ATG` (IGNORECASE) cover grammars
  other than Coco's own.
- **The installed frames** (PLAN.md D9.6): a frame not in `-frames`
  or beside the grammar is looked for last in `Tab.lastFrameDir`:
  `$POCOCO_FRAMES` if set (empty: none), else
  `PococoConfig.framesDir`, a module make writes into `build/` with
  `$(PREFIX)/share/pococo/frames`. `make test` sets `POCOCO_FRAMES`
  empty, so an installed poCoco/R's frames cannot hide a missing one.
- `Oberon.Log` echoes to standard output; `Oberon.Par` and selections
  do not apply. `HALT(n)` exits with status n.
- **poCoco/R builds under both of poc's size models** (PLAN.md E4):
  `make` and `make test` use the default, `-O2` (INTEGER 16 bits,
  LONGINT 32, as on the Oberon system); `make test-oc` runs every test
  under `-OC` (32 and 64) in a copy of the tree in `build-oc/tree`, so
  the expected outputs, which name `build/`, serve both. Run both
  before a commit. Use LONGINT for what can pass 32767; a value for
  `Utf8` is a `Utf8.Rune` (`SYSTEM.INT32`), which a LONGINT is not
  under `-OC`: convert with `VAL(Utf8.Rune, x)`, not `SHORT`, which is
  16 bits under `-O2`. The generated scanner's characters are its
  `Char` type, `Utf8.Rune` or LONGINT (the frame marker `-->chartype`).
- **Coco.ATG is in D5's notation** (D5.5): `'\n'`, `'A' .. 'Z'`.
  V2.2 Coco can no longer build it; `CHR(n)` is still legal, and the
  examples and tests use both.
- **A backslash in an action** must not be in an Oberon string:
  actions are scanned with Coco.ATG's tokens, where `\` escapes, so
  `"\"` does not end. Write `5CX` (PLAN.md D5.1).
- Temporary files go in `/usr/local/sw/tmp`, not `/tmp`.
- **Coco/R for C# is the reference.** Its sources are in
  `/usr/local/sw/src/coco-r/CS/src`. To build it, copy the `*.cs` and
  `*.frame` files to a scratch directory, add a `coco.csproj` (Sdk
  `Microsoft.NET.Sdk`, `OutputType` Exe, `TargetFramework` net10.0), and
  run `dotnet build -c Release -o out`. Run it as `out/Coco g.atg -o dir
  -frames dir -trace FX`; it writes its traces to `trace.txt` beside
  the grammar. Its notation is D5's. It has no `CHR(n)` (use `'\n'`),
  its comments are `/* */`, and IGNORE comes last among the
  declarations. Plain grammars written with strings and no actions read
  the same in both.
- **pounicode** (`~/Repos/Oberon/pounicode`) is the Unicode library
  for poc: `Utf8` (runes, decoding and encoding), `Unicode` (properties,
  `ToLower`, `Fold`), `Utf8Strings`, and `Utf8Files` (`SkipBom`).
  Coco and the UTF-8 and detect scanners it generates use it (PLAN.md
  D8), so `make` and `make test` need it. It installs in
  `~/.local/lib/poc` (`make install` in its repo); the GNUmakefile
  passes `-library-path $(POCLIBDIR)` to poc, `~/.local/lib/poc` by
  default.
- **Unicode input** (PLAN.md D8): `$input=bytes|utf8|detect` or
  `-input` chooses what a generated scanner reads. A code-point scanner
  keeps `val` in UTF-8 and `pos` in bytes, and counts `col` in
  characters. CocoS is made with `$input=detect`, so Coco reads a
  grammar with a byte order mark as UTF-8 (`-encoding` forces either);
  Tab's `Unescape` decodes it, and `CharSet.maxChar` is 10FFFFH.
