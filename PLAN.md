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

### Development D3: Reentrant generated compilers

Done (D3.1 to D3.7). This effort, with D4 to D9, makes Coco/R for Oberon reentrant and
adds what the maintained versions (C#, Java and C++, 2014–2018, from
<https://ssw.jku.at/Research/Projects/Coco/>) add to V2.2. Their home
page says of the Oberon version that it "is not further developed and
differs from the C# and Java versions. It is also non-reentrant."

In V2.2 every module keeps its state in globals: the generated scanner
(`src`, `pos`, `nextPos`, ...), the generated parser (`sym`, `errDist`),
and Coco's own CRS, CRP, CRT, CRA and CRX. A program can run only one
generated parser at a time, and an action cannot start a second parser,
for example to read an included file. Since 2005 the C# version makes
`Buffer`, `Scanner`, `Parser` and `Errors` objects, and the generated
code keeps only read-only tables in statics.

D3 changes only the frames, and the parts of CRA and CRX that fill
them, so that V2.2 Coco generates the new shape. Coco's own CRS and CRP
are generated from those frames, so D3 also makes Coco's front end
reentrant. D4 then makes Coco's internals reentrant.

#### Phase D3.1: The target, written by hand

Done. Write `examples/calc`'s scanner and parser by hand in the shape
the frames will produce, and compile and run them with poc, before
changing the generator.

Decided (2026-12-14):

- Productions are procedures nested inside `Parse`. `t`, `la` and
  `errDist` are locals of `Parse`, so actions write `t.val`, as in
  C#, and each call of `Parse` has its own state. poc handles this:
  a test of nested forward declarations (`PROCEDURE ^Expr`), mutual
  recursion through them, procedures three levels deep using an outer
  procedure's locals, value and VAR parameters, and `Parse` calling
  itself, gave the right values in every frame.
- A grammar's per-parser state is declared in a new grammar section
  whose fields Coco copies into the parser record. Nested procedures
  could also keep it in locals of `Parse`, but the record lets a
  program read the results after `Parse` returns.
- Token constants take a `Sym` suffix: `identSym`, `numberSym`.

The result is in `target/calc`: `CalcS.Mod` and `CalcP.Mod` as the
frames should produce them, with comments marking the parts generated
for each grammar; `Calc.ATG`, the grammar they stand for, in the new
notation; a main module; and `PeekTest.Mod`. `make test` builds and
runs them (`test-target`). What it settled:

- The scanner module holds `Token`, `Buffer` and `Scanner`, and the
  parser module holds `Errors` and `Parser`, as in C#. A generated
  compiler needs no runtime module from Coco.
- `Buffer` reads the whole file into memory (`OpenFile`, which returns
  NIL if the file cannot be read), or a string (`OpenString`, as in
  C++). Reading from a stream is left for later.
- Characters are LONGINT, and `EOF` is -1. The generated tests are
  written as `ORD("0")` comparisons. The start table covers 0 to 255.
- `Token.val` is a `POINTER TO ARRAY OF CHAR` ending in 0X, so actions
  write `t.val[i]` or `t.val^`.
- `Errors` has `count`, `fileName`, `Error`, `Warning`, `SemErr` and
  `SynErr`. Messages go to standard error as `file:line:col: message`.
  Oberon has no format strings, so a program changes the format by
  extending `Errors` and overriding `Error` and `Warning`, rather than
  through C#'s `errMsgFormat`. There are no exceptions either: where C#
  throws `FatalError`, the Oberon code returns NIL or halts.
- `Parse` is a type-bound procedure of `Parser`. Its locals are `t`,
  `la`, `errDist` and `scanner`, and its nested procedures are `Get`,
  `Expect`, `ExpectWeak`, `WeakSeparator`, `StartOf`, `SynErr`,
  `SemErr` and `Warning`, followed by the productions. A grammar's own
  names must avoid all of these, and `p` (D3.5b).
- The grammar's fields are set by the start symbol's first action;
  `NewParser` does not touch them.
- As in C#, `t` and `la` cannot be reached once `Parse` returns.
- As in C#, an unterminated comment silently ends the input. Decided
  (2026-12-14): the scanner reports "comment not closed" at the
  comment's start instead (D3.3).
- Decided (2026-12-14): the grammar's declarations (after `COMPILER`
  and its `IMPORT`) are copied inside `Parse`, before the productions,
  so helper procedures can use `t`, `la`, `SemErr` and `p` as C#'s
  helper methods do. Declarations that must be at module level, such as
  exported procedures, go in a section of their own (D3.5c).

#### Phase D3.2: Buffer

Done. `Scanner.FRM` has the `Buffer` of `target/calc/CalcS.Mod`: the
whole input in memory (D3.1 chose that over reading through
`Files.Rider`), made by `OpenFile(name)`, which returns NIL if the file
cannot be read, or `OpenString(s)`, with `Read` and `Peek` (which give
`EOF = -1` at the end), `Pos`, `SetPos` and `GetString(beg, end)`. The
scanner is still module-global (the `Scanner` object is D3.3), and
`Reset(buffer, errProc)` starts it.

- Line ends: `EOL = 0AX`. `NextCh` makes a lone CR an LF, and gives a
  CR LF as CR then LF, so grammars put `CHR(13)` in `IGNORE` (C# does
  the same). Input may use LF, CR LF or CR. `CR.ATG` and
  `examples/calc/Calc.ATG` now say `eol = CHR(10)` and ignore `cr =
  CHR(13)`.
- Coco reads the grammar with `CRS.OpenFile`, not `CRF.Open`;
  `Coco.LineCol` and `CRX.CopySourcePart` take CR LF and a lone CR as
  one line end, so a grammar with any line ends gives the same
  modules. Frames still go through `CRF` and `Texts`, which is fine
  until D7.4.
- CRA's generated code for a comment start that turns out not to be
  one, and for the end of a `CONTEXT` token, moves back with
  `buffer.SetPos` instead of reopening a `Texts.Reader`.
- `make test` also runs `CR.ATG` with CR LF and with CR line ends (both
  must give the same `CRS.Mod` and `CRP.Mod`) and the calc example on
  input with each kind of line end.

Left for D3.3, which replaces `ch: CHAR` with a LONGINT: `0X` in the
input still ends it (`NextCh` makes `EOF` the character `0X`), and
lines, columns and lengths are still INTEGER.

#### Phase D3.3: Token and Scanner

Done. `Scanner.FRM` generates the `Scanner` object of
`target/calc/CalcS.Mod`. `NewScanner(buffer)` makes one; `Scan`
returns the next `Token`, and `Peek` and `ResetPeek` look ahead through
a token list, skipping pragmas (kinds above `maxT`). A `Token` has
`kind`, `pos`, `col`, `line`, `val` and `next`; `val` is a
`POINTER TO ARRAY OF CHAR`, and the scanner's text buffer doubles as
needed, so there is no 127-character `maxLexLen`. Lines and columns
count from 1.

- `ch` is a LONGINT and the end of input is `EOF = -1`, so a `0X` byte
  is an ordinary character: it no longer ends the input.
- The start table has 256 entries, filled in once by the module body:
  CRA fills 0..127, the frame zeroes 128..255. Characters with no
  start state, and characters past 255, give `noSym`. The literals are
  a CASE in `CheckLiteral`, as before; there is no literal table.
- An unclosed comment is reported as "comment not closed" at the
  comment's start, and the next token is `EOF`. C# ends the input
  silently.
- CRA's code generators write the scanner as methods on `s: Scanner`:
  `CommentN(): BOOLEAN`, the IGNORE loop at `-->scan1` and the states
  at `-->scan2`.
- A base `Errors` type (`count`, `fileName`, `WritePos`, `Error`,
  `Warning`, `NewErrors`) lives in the scanner module, since the scanner
  must report the unclosed comment. Each scanner gets one from
  `NewScanner`. The parser module's `Errors` is to extend it, adding
  `SynErr` and `SemErr`, and `NewParser` to give the scanner the
  parser's. `target/calc` now does that, in place of D3.1's `Errors`
  in the parser module only.
- Until D3.6 moves Coco's front end to the new frames, the frame keeps
  V2.2's interface as a layer over one module-level scanner: `Reset`,
  `Get`, `GetName`, `pos`, `len`, `line`, `col` (from 0, as V2.2
  counted), `nextPos` and the rest, `errors` and `Error`. An unclosed
  comment there calls `Error(commentNotClosed, pos)`, with
  `commentNotClosed = 300`, which `Coco.Mod` reports. Those globals stay
  INTEGER until D3.6. `Parser.FRM`, `CR.ATG` and `CRP.Mod` did not
  change.
- `make test` also runs the calc example on input with a `0X` in a
  comment and with an unclosed comment, the generated calc scanner
  against `target/calc/PeekTest.Mod`, Coco on a grammar with an
  unclosed comment (`tests/open-comment.ATG`), and the hand-written
  calc on an unclosed comment.

#### Phase D3.4: Errors

Done. `Parser.FRM` generates the `Errors` of `target/calc/CalcP.Mod`:
`ErrorsDesc` extends the scanner module's (D3.3), which has `count`,
`fileName`, `Error`, `Warning` and `WritePos`, and adds
`SemErr(line, col, msg)` and `SynErr(line, col, n)`, with
`NewErrors`. By default messages go to standard error as
`file:line:col: message`; a program extends `Errors` and overrides
`Error` and `Warning` to report them some other way.

- `SynErr` is a CASE on `n`, one `e.Error(line, col, "...")` for each
  message, which CRX writes at the frame's new `-->messages` marker. The
  list of messages no longer trails the generated module for the user
  to copy. `-->baseErrors` names the scanner module.
- Coco uses the generated messages: `Coco.Error` gets the text of a
  syntax error from `CRP`'s `SynErr`, through an `Errors` that writes
  to its log, so its hand-copied list of them is gone. Its own messages
  (200 and up) and its output on standard output are unchanged (E2's
  half for Coco is D6.3).
- Until D3.5, the generated parser still reports a syntax error through
  V2.2's error procedure (`XS.Error(n, XS.nextPos)`). A program's
  procedure passes it on to `SynErr` with `XS.nextLine` and
  `XS.nextCol + 1`, as `examples/calc/CalcMain.Mod` now does. An
  unclosed comment comes there with only its position, so the calc
  example reports it without a line.
- `make test` also runs the calc example on input with syntax errors
  (`examples/calc/bad.txt`) and Coco on a grammar with an invalid
  alternative (`tests/syntax.ATG`).

#### Phase D3.5: Parser

Done. A `Parser` object holding `scanner`, `errors`, `t` (the last token
read), `la` (the lookahead token) and `errDist` (minErrDist = 2), with
`Get`, `Expect`, `ExpectWeak`, `WeakSeparator`, `StartOf`, `SynErr`,
`SemErr` and `Parse`. A grammar's per-parser state is held in the
parser too (D3.1). The productions, and `Get` and the other helpers
they call, are nested inside `Parse`. Actions use `t` and `la`, not
the scanner's `pos` and `len`.

`Parser.FRM` is rewritten in `target/calc`'s shape: `NewParser(scanner)`
makes a parser whose `errors` (a new `Errors`) the scanner shares, and
`Parse` holds `t`, `la`, `errDist` and `scanner` as locals, with
`SynErr`, `SemErr`, `Warning`, the grammar's declarations, then `Get`,
`Expect`, `StartOf`, `ExpectWeak`, `WeakSeparator` and the productions
nested in it. CRX writes `la.kind` for `sym`, calls `SynErr`, and
indents the nested productions. A syntax error is reported only after
`minErrDist` (2) tokens have been read without one, so Coco's own
second message at the same token (`tests/open-comment.ATG`) is gone.
Pragma actions run inside `Get`.

Coco's parser is generated from the new frame, but CR.ATG's actions
are still V2.2's (D3.6). Until then the scanner frame keeps a bridge:
the module-level `scanner` that `Reset` makes keeps V2.2's globals
(`pos`, `len`, `nextPos`, ...) up to date in its `Scan`, leaving the
current token where it was after a pragma, as V2.2's parser did.
CR.ATG's `SemErr` is renamed `CocoErr`, since the frame now has a
`SemErr`. Coco.Mod makes the parser with an `Errors` of its own, which
writes syntax errors to the log as `Error` does the numbered ones.
`examples/calc` and `examples/context` are rewritten for the new
interface, and `examples/calc/big.txt` tests `SemErr`.

##### D3.5a: The parser-state section

Done. Pick the section's keyword, add it to CR.ATG, and have CRX copy
its field declarations into the parser record type. Decided
(2026-12-14): the keyword is `FIELDS`, as `target/calc` uses.
`CRT.fieldsPos` records it, from its first token to the end of its
last; CRX indents it under the record's own fields.

##### D3.5b: Reserved names

Done. CRX reports an error for a production or symbol named after one
of `Parse`'s locals or helpers (D3.1), rather than leaving poc to
report it in the generated module. `CRX.Reserved(name)` lists them;
CR.ATG reports error 228, "name reserved by the generated parser", at
a production so named (`tests/sections.ATG`). Only productions need
it: tokens and pragmas become numbers in the generated parser.

##### D3.5c: Declarations inside Parse

Done. CRX copies the grammar's declarations inside `Parse`, ahead of
the productions (D3.1), and a new section, its keyword still to be
picked, holds declarations for module level. Decided (2026-12-14): the
keyword is `GLOBAL`. `CRT.globalPos` records it, and CRX copies it
after the `Errors` type, before the `Parser` type, so the parser's
fields can use its types. `GLOBAL` and `FIELDS` follow the plain
declarations, in either order, each at most once (error 227). The
declarations inside `Parse` come before `Get`, so that pragma actions
can use them; that puts CONST and VAR after procedures, which poc
accepts.

#### Phase D3.6: Coco's front end on the new frames

Done. Rewrite CR.ATG's actions for the new interface: `CRS.pos` becomes
the token's position and `CRS.Error` (through `CocoErr`, D3.5) becomes
`SemErr`, and drop the scanner frame's V2.2 bridge (`Reset`, the
globals, `GetName`, `Error`). Coco.Mod makes
the scanner, parser and errors objects. CRX's `CopySourcePart` and
CRA's copying of comment text read from the `Buffer`, not from a
`Texts.Text`. Regenerate CRS.Mod and CRP.Mod, which become the new
fixed point for `make test`. Keep CRF only for output.

CR.ATG's actions use the parser's tokens: `t.val` for `GetName`,
`t.pos` and `t.line` for the current token's place, `la.pos` and
`la.col` for the lookahead's, `la.val` in the `$` pragma (whose action
runs with the pragma as `la`), and `p.errors.count` for `CRS.errors`.
`CocoErr(nr)` now holds the message table that was `Coco.Error`, and
reports through the frame's `SemErr` at `t`, as V2.2 reported at
`CRS.pos`; like a syntax error, it is dropped within `minErrDist` (2)
tokens of the last error, rather than V2.2's 8 characters. CRA cannot
reach the parser, so its `SemErr` keeps the first error number in
`CRA.errNr`, which CR.ATG reports (`CRAErr`) after each call of
`ConvertToStates`, `NewComment` and `MatchDFA`; CRA no longer imports
CRS. `CRX.src` is the grammar's `Buffer`, which Coco.Mod sets and
`CopySourcePart` reads. Coco.Mod makes the scanner and parser with
`NewScanner` and `NewParser` and gives both one `Errors`, which writes
every error to the log; `LineCol` and the numbered `Error` are gone.
The scanner frame keeps only the `Scanner` object. Frames are still
read through `CRF.OpenFrame` (a `Texts.Text`), as are the generated
modules written with `CRF.Store`. `make test`'s expected outputs did
not change.

#### Phase D3.7: Tests

Done. `examples/calc` moves to the new interface. A new test proves
reentrancy: an `include "file"` statement whose action runs a second
parser to the end while the first is part-way through, then lets the
first continue. Update AGENTS.md (the CR line-end notes) and README.

`examples/calc` moved to the new interface in D3.5. `examples/include`
is the calculator with `include "file";`, whose action makes a parser
with `NewParser`, gives it the file (relative to the including file's
directory), runs it to the end, and adds its error count to its own;
the outer parser then goes on from its lookahead token. Each parser
prints its results at its end, so `make test` checks the order
(`main.txt` includes `sub.txt`, which includes `subsub.txt`), that
errors in an included file carry its name and positions (`bad.txt`),
and that a `FIELDS` field limits the nesting (`loop.txt` includes
itself). For an action to call `NewParser`, the parser frame now
declares it before `Parse`, and CRX writes that `-->scanner` marker
before `Parse`'s. AGENTS.md's line-end notes were already right after
D3.6; it now says that moving a frame marker needs a bootstrap. README
describes the example and lists `target/` and `tests/`.

### Development D4: Coco's internals as objects, without fixed limits

Done (D4.1 to D4.7). CRT, CRA and CRX keep their tables in module globals with fixed
sizes: 300 symbols, 256 terminals, 128 nonterminals, 1500 graph nodes,
128 condition sets, 50 character classes, and 16-character names. The
C# version splits Coco into a `Tab` object (symbols, graph, sets and
checks), a `DFA` object (the automaton and the scanner generator) and
a `ParserGen` object. They reach each other through the parser and have
no limits but memory. D4 ports that design to Oberon-2 as new modules,
using V2.2 Coco to bootstrap them.

Decided (2026-12-14): port the C# design rather than evolve V2.2. The
C# sources (and the Java and C++ ones) are GPL v2 or later, with two
exceptions: an extension used as a plugin may be non-free, and code
Coco generates is not covered. So Coco itself becomes GPL as the port
lands; generated compilers stay free of that license, as in C#.

#### Phase D4.1: Bootstrap

Done. The last commit of the V2.2 design is tagged `v2.2-poc`. The new
Coco is built in `next/`, into `build/next/coco` (`make next`); D4.7
moves it into `src/`, and its tests into `tests/`.

- `next/Coco.ATG` is C#'s `Coco.atg` with its actions in Oberon, in
  the notation V2.2 accepts, which it also describes until D5. C#'s
  parts that V2.2's notation has no syntax for (char tokens, ranges,
  `IGNORECASE`, option pragmas, resolvers) wait for D5 and D6.1;
  V2.2's `IMPORT`, `GLOBAL`, `FIELDS`, `CHR(n)` and `IGNORE CASE`
  stay. The parser's `FIELDS` are `tab`, `dfa` and `pgen`.
- `build/coco` generates `CocoS.Mod` and `CocoP.Mod` from it into
  `build/next`, with `src/`'s frames; they are not committed.
- `Tab`, `DFA` and `ParserGen` are stand-ins with the operations the
  actions call. `Tab` keeps its symbols and character classes in
  lists, so that the actions find what they declared; everything else
  does nothing, and `GrammarOk` is FALSE. D4.3 to D4.5 fill them in.
  `CharSet` is a stand-in too, a bit set of `0X`–`0FFX` (D4.2a).
- `next/Coco.Mod` has V2.2's command line and reuses `src/CRF.Mod`
  (since D4.6, `next/CocoMain.Mod` has the command line).
- `make test` runs `test-next`: the grammars here that read without
  errors still do, and those in `tests/` and `next/tests/errors.ATG`
  give the messages in `next/tests/`. The semantic messages are C#'s
  (for example "GLOBAL given twice", "attribute mismatch between
  declaration and use of this symbol"); the error in an attribute or
  action string (`badString`), D5.3's, comes with them.
- License: `COPYING` (GPL v2) and a README section, which quotes the
  exceptions and says that the V2.2 sources came with no license. Each
  module in `next/` names its origin and license in its first comment.

The fixed point, the new Coco regenerating `CocoS.Mod` and `CocoP.Mod`,
needed D4.3 to D4.5; `make test-next` checks it since D4.5.

#### Phase D4.2: Sets and lists

Done. `next/BitSet.Mod` is
the bit set, in place of `Sets` and its fixed `CRT.Set`, and of C#'s
`BitArray`: `New(n)`, `Count`, `Get`, `Set(i, val)`, `Clone`, `Fill`,
`Clear`, `Elements`, `Equals`, `Intersects`, `Includes`, `Or`, `And`,
`Subtract` and `Not`. A set has a size, given when it is made, that
`Fill` and `Not` work within, as a `BitArray`'s does; unlike a
`BitArray`, setting an element past the size grows the set, and sets of
different sizes can be combined, so Tab need not resize them as symbols
are added.

The lists are typed growable arrays in `Tab`, one type for each
element type, in place of C#'s `ArrayList`s: `SymbolList` (for
`terminals`, `pragmas` and `nonterminals`, kept apart as C# keeps
them), `NodeList` (`nodes`) and `ClassList` (`classes`), each with
`Add`, `Get(i)` and a read-only `count`. A symbol, node or class's `n`
is its index in its list, so `Get(n)` finds it, as C#'s `classes[n]`
does. `NewSym` and `FindSym` now work as C#'s: terminals and
nonterminals are numbered apart, and pragmas are numbered later, by
`RenumberPragmas`. Typed arrays rather than one generic list keep out
type guards, at the cost of the same `Add` three times. The DFA's
states, actions and comments stay linked lists, as they are in C#; the
lists in Tab's checks (`NoCircularProductions`'s pairs) and the
literals table are left to D4.3.

`next/tests/SetTest.Mod` tests both sets and the lists: it prints sets
made by each operation, then checks every operation against an array of
`BOOLEAN` on random sets, and checks the lists' numbering, `Get`,
`FindSym` and `FindCharClass` as they grow past their first array. `make test-next` runs it and compares its output with
`next/tests/expected-sets.txt`.

##### D4.2a: CharSet

Done. `next/CharSet.Mod` is now a character set that is a list of
ranges, as C#'s `CharSet` is, ascending, none overlapping or touching,
with the same interface as D4.1's stand-in (`Get`, `Set`, `Clone`,
`Equals`, `Elements`, `First`, `Or`, `And`, `Subtract`, `Includes`,
`Intersects`, `Fill`) and `SetRange`. `head` and the ranges are
exported read-only, for the DFA to walk. Where C#'s `Or`, `And` and
`Subtract` go one character at a time, these merge whole ranges. The
elements are code points `0` to `maxChar`, `0FFFFH` as in C#, so
`ANY` is all of them; the grammar's `CHR(n)` must be no larger. Until
D8, when the scanners read bytes, D4.4's scanner generator is to cut
the sets off at `0FFX`; `maxChar` then stays as it is.

#### Phase D4.3: Tab

Done. `next/Tab.Mod` ports Tab.cs:
- Symbols (`t`, `nt` and `pr`, with a token kind) and `Node`s, as
  pointers.
- The graph operations, `DelGraph`, `DelSubGraph` and `DelNode`.
- The literals, which are kept in the order they are declared.
- First, follow, ANY and SYNC sets.
- The checks: `NtsComplete`, `AllNtReached`, `NoCircularProductions`,
  `AllNtToTerm`, `CheckResolvers` and `CheckLL1`.
- The traces: `$1`–`$4`, `$6` and `$7`, and `-s` and `-x`.

`next/tests` has a grammar for each check and one for the traces.
Apart from their positions, the messages and the traces are the same as
those of Coco/R for C# (built with dotnet, 2014-12-22 sources), except
where noted below. The
same holds for the first and follow sets of `next/Coco.ATG` and
`src/CR.ATG`, with their actions taken out.

Where it differs from C#:
- The checks' messages have positions, where C#'s and V2.2's have
  none. `Symbol` and `Node` have a column (`col`) and byte position
  (`beg`) beside the line, which `Coco.ATG` records from the tokens
  (`SymAt`, `NodeAt`). It also gives a line to the nodes C# leaves at
  line 0: `[`, `{`, an action, ANY, SYNC, and an empty alternative (at
  the token after it). Each message is at what it is about:
  - "No production for B": B's first use.
  - "B cannot be reached", "B cannot be derived to terminals" and
    "B deletable": B's production.
  - "A --> B": the B in A's production.
  - The LL(1) warnings: the alternative that conflicts, the `[` or
    `{`, or the ANY.
  The messages lose C#'s leading indentation, and `next/Coco.Mod`
  writes "warning: " before every warning, so the resolver warnings
  lose their "Warning: " (this much of D6.3 is done).
- Tab cannot reach the parser, so "empty token not allowed" is
  reported by `Coco.ATG`'s `Sym`, and `StrToGraph` gives an eps graph
  for `""`.
- Traces go to `Oberon.Log`, as V2.2's do, not to `trace.txt` (D4.6
  decides; D7.6 gives them a file).
- The cross reference list is sorted by ordinal comparison, as Java's
  is. C#'s sorts by the current culture.
- Left for later phases:
  - `Escape`, `Unescape` (strings were taken as they are; D5.1 brought
    them) and `SetOption`: D5.
  - Resolvers: `CheckResolvers` is ported, but the grammar notation
    cannot write one until D6.1.
- Once `GrammarOk` passes, Coco prints " +parser +scanner generated",
  though ParserGen is a stand-in until D4.5. Until D4.4 the token kinds
  in the symbol table (`$6`) stayed `fixedToken`, and `Node.state` was
  left out.

From D6.2, the port brings the deletable warnings (D6.2a), the
unreachable warnings (D6.2b) and the new LL(1) warnings (D6.2c). As
in C#, each is printed when its check runs, so it comes before
" +parser".

#### Phase D4.4: DFA

Done. `next/DFA.Mod` ports DFA.cs:
- `State` (an extension of `Tab.State`, so that `Node.state`, left out
  of D4.3, can hold one), `Action`, `Target`, `Melted` and `Comment`.
- The automaton: `NumberNodes` (with C#'s `renumIter`), `FindTrans`,
  `Step`, `ConvertToStates` and `MatchLiteral`.
- Making it deterministic: `MakeUnique`, `SplitActions`, `MeltStates`,
  `FindCtxStates`, `DeleteRedundantStates` and `CombineShifts`. It is
  made deterministic again when `WriteScanner` finds it changed
  (`dirtyDFA`).
- `PrintStates` (`$0`, C#'s `$A`), and the errors in token and comment
  declarations.
- `WriteScanner`, which writes the scanner `<grammar>S.Mod` from
  `Scanner.FRM` the way V2.2's CRA does: a CASE on the state in a
  LOOP, the comments as methods of the Scanner, and the literals in a
  CASE on their first character. `next/Coco.Mod` now writes it
  (`CRF.WriteOutputs`) when there are no errors. The parser comes in
  D4.5.

`next/tests/dfa.ATG` has the errors, and `next/tests/states.ATG` the
states trace, which is the same as C#'s. `make test-next` also builds
the scanner generated from `states.ATG` and runs it on
`next/tests/states.txt` (`ScanTest.Mod`). By hand: with every scanner
`make test` uses generated by `build/next/coco` instead of V2.2 (the
examples', `CocoS.Mod`, and `src/CRS.Mod`, from which V2.2 regenerates
`CRP.Mod` unchanged), `make test` passes.

Where it differs from C# and V2.2:
- **Going back to the longest token.** When a scanner passes a final
  state and then gets stuck, C#'s goes back to the last final state;
  V2.2's returns all it read as `noSym`. The new scanner does what C#'s
  does: `NextToken` in `Scanner.FRM` gains `recKind` and `recLen`
  (no new markers, so no bootstrap; `src/CRS.Mod` is regenerated).
  So `12AB` with `number = digit {hex} "H"` is `12` and then `AB`.
- **Bytes.** Until D8 the scanner leaves out the characters above
  `0FFX` (`CharSet.maxChar` is `0FFFFH`, D4.2a): a transition on those
  alone is dropped, and the start table is written as assignments for
  the bytes.
- **Positions.** The errors C# reports with `parser.SemErr`, at the
  parser's last token, go to `errors.Error` at what they are about:
  the token for "token might be empty" and "tokens X and Y cannot be
  distinguished", the `{` for "contents of {...} must not be
  deletable", the delimiter for the comment errors. `Coco.ATG`'s
  `TokenFactor` now gives its nodes positions. "Tokens X and Y cannot
  be distinguished" (capital T), which C# reports with none, is at the
  later of the two tokens. As in C#, it can come twice for one pair.
- Because DFA does not go through the parser's `SemErr`, which drops
  an error that comes too soon after another, "tokens kw2 and kw
  cannot be distinguished" was not dropped after "token string declared
  twice" as it is in C#. E9 changed this: a string declared twice is
  no longer matched against the automaton, so it gives only "token
  string declared twice".
- `MakeDeterministic` forgets the melted states of an earlier run,
  whose sets hold state numbers that `DeleteRedundantStates` has
  since changed.
- IGNORE CASE is read but not yet in the scanner: `WriteScanner` warns
  that it is not. It came with D5.2a, which removed the warning.
- The states trace goes to `Oberon.Log`, as Tab's traces do (D4.6).

#### Phase D4.5: ParserGen

Done. `next/ParserGen.Mod` ports ParserGen.cs. `WriteParser` writes
the parser `<grammar>P.Mod` from `Parser.FRM` the way V2.2's CRX does:
the same frame markers in the same order, the productions nested in
`Parse` after forward declarations of them (which Oberon needs and C#
does not; `$5` leaves them out, as in V2.2), the error messages as the
cases of `Errors.SynErr`, and `symSet` set by `InitSets`.
`GenCode` is C#'s. `WriteStatistics` (`$8`) gives C#'s counts.
`next/Coco.Mod` writes the parser before the scanner, as C# does.

With the productions put in V2.2's order, the parsers it writes for
the grammars of `make test` are V2.2's byte for byte, but for the sets
of ANYs (below). Its error messages for `next/tests/trace.ATG` are
those of C#'s `Parser.cs`, and its calls of `First` trace (`$3`) the
same nodes in the same order, so `expected-trace.txt` has them now.

Tests in `make test-next`:
- `next/tests/parser.ATG` (warnings in `expected-parser.txt`) has a
  CASE, a choice of more than 5 alternatives that overlap (an IF
  chain), an ANY limited by the alternatives and what follows, a WEAK
  separator, attributes and a pragma with an action.
  `next/tests/ParseTest.Mod` runs the parser made from it on
  `parse.txt` (`expected-parse.txt`), errors and recovery included.
- The fixed point: a coco built from the `CocoS.Mod` and `CocoP.Mod`
  that `build/next/coco` writes from `next/Coco.ATG` writes them again,
  byte for byte.

By hand: the examples' parsers and scanners generated by
`build/next/coco` instead of V2.2 compile, and their runs in `make
test` give the expected output.

Where it differs from V2.2:
- **The order of the productions** is C#'s, that in which the grammar
  first names the nonterminals; V2.2 allocates them from the top of
  its table, so its order is the reverse.
- **ANY.** An ANY that does not stand for exactly the terminals already
  checked is tested, with an error message of its own, as in C#; V2.2
  takes any token. The set of an ANY holds terminals only; V2.2's has
  bits set above `maxT`.
- **CASE** only for a choice of more than 5 alternatives with no
  overlap and no resolver (C#'s `UseSwitch`, D7.2); V2.2 makes a CASE
  of any choice of more than 5.

Where it keeps V2.2's ways: an option whose first set is what is
already checked has no test; actions keep their indentation less the
column they start at (blanks only); the code is indented with spaces.
No checkEOF (D7.1) and no token constants (D7.3) yet; both came later.

#### Phase D4.6: Coco

Done. Coco has no module state, so a program can run it on any number
of grammars in one process. Decided (2026-12-14):
- **A library and a command line.** `next/Coco.Mod` is the library:
  `Compile(srcName, frameDir, outDir, ddt, errors)` does what C#'s
  `Main` does once it has read the command line, and returns TRUE if
  there were no errors. `""` for `frameDir` or `outDir` is the
  grammar's directory; `ddt` is a string of trace switches
  (`Tab.SetDDT`); `errors` NIL gives `Coco.NewErrors(srcName)`, which
  reports to `Oberon.Log`. `next/CocoMain.Mod` reads the command line,
  V2.2's until D7.6 (`-x` is `$7`, `-s` `$1`), and sets the exit status.
  D7.6 adds `-trace`.
- **Traces** go to `tab.trace`, a text that `Tab.New` sets to
  `Oberon.Log`; DFA's states trace and ParserGen's statistics use it
  too. D7.6 gives it a file of its own. `Tab.BeginLine` takes the text
  it is to start a line in.
- **CRF's globals** are Tab's fields, as in C#: `srcName`, `srcDir`,
  `frameDir`, `outDir`, and the modules kept until all are made.
  `tab.OpenFrame`, `tab.StoreOutput` and `tab.WriteOutputs` replace
  `CRF.OpenFrame`, `CRF.StoreOutput` and `CRF.WriteOutputs`, which V2.2
  keeps until D4.7. A missing or empty frame and a module that cannot
  be written are errors through `errors`, not a `HALT`; after one,
  `Coco.ATG` generates nothing more, and nothing is written. A grammar
  that cannot be read is an error too.

`next/tests/TwiceTest.Mod`, in `make test-next`, compiles six grammars
in one process: two with errors, one with a missing frame, one that
cannot be read, and two good ones, `Calc.ATG` twice. The good ones'
modules must be those `build/next/coco` writes, and the others must
write none.

#### Phase D4.7: Retire V2.2

Done. CRS, CRP, CRT, CRA, CRX, Sets, V2.2's Coco.Mod, CR.ATG and
Coco.Tool are deleted from `src/`; the first commit and the `v2.2-poc`
tag keep them (`oberon-text/` has Coco.Tool as it came). CRF keeps
`Join`, `Dir`, `Open` and `Store`; its globals, `OpenFrame`,
`StoreOutput` and `WriteOutputs` are gone, as Tab does their work since
D4.6. Decided (2026-12-14):
- **next/ moves into src/**, and `next/tests/` into `tests/`, whose
  V2.2 messages (`expected-open-comment.txt`, `-sections`, `-syntax`)
  give way to the new coco's. `make next` and `make test-next` are
  gone: `make` builds `build/coco`, the new one, and `make test` runs
  all the checks.
- **The bootstrap**: `src/CocoS.Mod` and `src/CocoP.Mod`, generated
  from `src/Coco.ATG`, are committed, as CRS and CRP were. `make test`
  checks that coco regenerates them byte for byte, also from CR LF and
  CR copies of Coco.ATG (D3.2); that replaces V2.2's bootstrap and
  D4.5's fixed point.
- **The examples** and `target/calc`'s PeekTest are generated by the
  new coco, with the output expected as before.
- **The license**: `src/` is GPL, and CRF has the header too. The
  frames have none, as they are copied whole into every generated
  module, which the second exception leaves free; README says so.
- **The banner** is "Coco/R - Compiler-Compiler (Oberon, after the C#
  version)".

### Development D5: The grammar notation of Coco/R 2014

Done (2026-12-14). What the C# `Coco.atg` accepts and V2.2's CR.ATG does not. Each
item comes with a test grammar, and with error tests where it adds an
error.

Decided (2026-12-14): comments in grammars stay `(* *)` only, nested,
since grammars carry Oberon code; C#'s `//` and `/* */` are not taken
over. V2.2's `CHR(n)` and `IGNORE CASE` are still accepted, so old
grammars keep working; `IGNORE CASE` gives a warning that names the
new form. `CHR(n)` was to give one too, but D5.5 decided it stays
legal without a warning.

#### Phase D5.1: Characters and sets

Done (2026-12-14). `tests/chars.ATG` uses all three, with `$06`
traces, and `tests/CharsTest.Mod` runs its scanner on
`tests/chars.txt` (`expected-chars-scan.txt`); `tests/badchars.ATG`
gives the errors and warnings. Decided:
- **`'abc'`**, a char token of more than one character, is still taken
  as the string `"abc"`, in sets and as a literal, with the warning
  `use "..." for a string`, so that V2.2 grammars keep working. An
  empty `''`, or a longer one beside `..`, is "unacceptable character
  value", as C#'s `Char` reports it.
- **`CHR(n)`** is accepted without a warning, and stays so (D5.5).
  It may begin or end a range: `CHR(1) .. CHR(31)`.
- **One name per literal**: `Sym` makes a literal's name the escaped
  form of its characters in double quotes (`Tab.Escape` of
  `Tab.Unescape`), so `"a"`, `'a'` and `"\u0061"` are the same token.
  C# keeps the grammar's spelling, so for it they are three. E9 kept
  this, and documented it (reference manual §3.6), but the traces and
  messages now show a literal as the grammar first spells it, as C#
  does; the generated modules still use the escaped name.
- **Characters above `0FFX`** (`\u0100` and up) may be in a character
  set (CharSet holds `0` to `0FFFFH`; the scanner's automaton stops at
  `0FFX`), but a literal with one is "character value too large",
  until D8.
- **The literal check** (`DFA.GenLiterals`) compares the token with an
  Oberon string, in double quotes, or in single quotes if the literal
  holds a double quote. If it holds both quotes, a control character
  or one above `7EX`, it compares `s.tlen` and each character instead,
  e.g. `(s.tlen = 2) & (s.tval[0] = "'") & (s.tval[1] = 1X)`.
- **`\x` and `\u`** take exactly four hex digits, as in C#; anything
  else is "bad escape sequence in string or character".

Also:
- The generated parser's error messages keep a literal's escapes but
  put it in single quotes, as before; a double quote in it becomes
  `\u0022`, as the message is an Oberon string: `'\u0022q' expected`.
- `Coco.ATG` was written so that the coco of the last commit could
  read it, then regenerated twice: its one new form is the range in
  `printable` (added once the first regeneration could read it), and
  its backslash is `CHR(92)`. Its tokens are C#'s: `string` (`"..."`
  with escapes), `char` (`'...'` with escapes, of any length, for the
  above) and `badString` for either.
- Actions are scanned with these tokens too, so an Oberon string that
  holds a backslash, such as `"\"` or `'\'`, now reads as a string
  that does not end, and gives "bad string in semantic action". Write
  `5CX` instead. D5.3 may lift this.

##### D5.1a: Character literals

Done. `'x'` as a character, with the escapes `\\ \' \" \r \n \t \0 \a
\b \f \v \uXXXX \xXXXX`, in sets and in tokens. Strings accept the same
escapes. (In V2.2, `'...'` and `"..."` are both strings.)

##### D5.1b: Ranges

Done. `'a' .. 'z'` in CHARACTERS.

##### D5.1c: Underscores

Done. `_` in identifiers.

#### Phase D5.2: Declarations

Done (2026-12-14). D5.2c to D5.2g came with the port of C#'s grammar
and DFA in D4.1 and D4.4; D5.2 checked them against C# and added
`tests/decls.ATG`, a grammar that uses them with IGNORECASE, whose
scanner `tests/DeclsTest.Mod` runs on `tests/decls.txt`
(`expected-decls-scan.txt`), and `tests/order.ATG`, the warnings and
errors of D5.2a and D5.2b. Decided:
- **Order**: V2.2's sections in any order are still read, but one out
  of C#'s order gives a warning, `TOKENS should come before IGNORE`,
  as does a second CHARACTERS, TOKENS or PRAGMAS section, `PRAGMAS
  should be given once`. `Coco.ATG` was put in order.
- **`IGNORE CASE`** is still read, with the warning `use IGNORECASE`,
  but it is an error after CHARACTERS, TOKENS, PRAGMAS, COMMENTS or
  IGNORE, which were read with case.
- **Lowering** is of `A .. Z` only, in sets, literals and the scanner,
  as the scanner reads bytes; C# lowers every letter. See D8.
- **IGNORECASE goes where C# has it**: after the semantic
  declarations, here IMPORT, GLOBAL and FIELDS, and before CHARACTERS.

##### D5.2a: IGNORECASE

Done. `IGNORECASE`, a keyword after the declarations, in place of
V2.2's `IGNORE CASE`. It makes literals case-insensitive, and
character sets too: `Coco.ATG` lowers them as it reads them. The
generated scanner has C#'s `valCh`, the character as read, for
`t.val`, and lowers `s.ch`, which the automaton sees (the frame's
`-->casing1` to `-->casing3`). `CheckLiteral` compares a lowered copy
of the token, in an array as long as the longest literal, and returns
at once for a longer token; C# lowers the whole of `t.val`. Without
IGNORECASE the scanner is as it was.

##### D5.2b: Fixed section order

Done, as warnings (above). C#'s order: `[IGNORECASE] [CHARACTERS]
[TOKENS] [PRAGMAS] {COMMENTS} {IGNORE}`.

##### D5.2c: Named literal tokens

Done. `name = "literal".` in TOKENS, so a production can name the token
or spell out the literal. Literals that only appear in productions stay
unnamed.

##### D5.2d: Fixed tokens

Done. Tokens such as `'a' ('b' | 'c')`, which have more than one
spelling but are not a character class (C#'s `fixedToken`).

##### D5.2e: Token checks

Done. The errors "literal tokens must not contain blanks", "empty token
not allowed" and "token might be empty", reported by `Coco.ATG`'s
`Literal` and `DFA`'s `ConvertToStates` (`tests/errors.ATG`,
`tests/badchars.ATG`, `tests/dfa.ATG`).

##### D5.2f: Comment delimiters

Done (`DFA.CommentStr`, `tests/dfa.ATG`). The check that comment delimiters are one or two characters long.

##### D5.2g: Pragmas in character classes

Done. A pragma that matches a terminal class is allowed: it is a
`litToken`, found by `CheckLiteral` (`trace` in `tests/decls.ATG`).

#### Phase D5.3: Attributes and actions

Done (2026-12-14). `<. .>` attributes, which may contain `>`, and the
`badString` token, which reports a string a line end cuts off at that
string, came with the port of C#'s grammar in D4.1; `tests/parser.ATG`
now has `Show <. n, n > 9 .>`, which ParseTest runs. Decided, beyond
C#, which reports these at the end of the file:
- **A string the end of the file cuts off** in an action or in
  attributes, with no line end after it, is reported at the string:
  the scanner gives an unknown token that starts with a quote, which
  `ANY` would take silently (`Coco.ATG`'s `OpenString`).
- **An action or attributes not closed** at the end of the file are
  reported where they start, "semantic action not closed" or
  "attributes not closed", as the scanner reports a comment
  (`NotClosed`); the error at the end of the file is not reported.

Tested by `tests/actions.ATG` (bad strings), `open-action.ATG`,
`open-attrs.ATG` and `open-string.ATG`.

#### Phase D5.4: Options

Done (2026-12-14). Option pragmas `$name=value` (C#'s `optionSym`,
`Coco.ATG`'s `Option`), and the `$` trace switches take C#'s letters
(`A F G I J P S X`) as well as V2.2's digits (`Switches`; `Tab.SetDDT`
had them since D4.1). Decided:
- **`$checkEOF`** came with D7.1, done here: the generated parser
  expects EOF after the start symbol unless `$checkEOF=false`. Coco's
  own parser checks this too, before it generates, so text after a
  grammar's `END name.` is an error and no modules are written.
- **`$module=prefix`** was read into `Tab.moduleName`, with the
  warning "$module is not yet used (PLAN.md D7.5)", until D7.5 used
  it.
- **Warnings C# does not give**: an unknown option ("unknown option
  $colour"), a value `$checkEOF` does not take ("$checkEOF takes true
  or false"; C# takes anything but `true` as false), and the first
  letter in a `$` pragma that is no trace switch ("unknown trace
  switch Z"), so that `$checkEOF = false`, spaced, which is the trace
  switches C, H, E, ..., does not go unnoticed.

Tested by `tests/options.ATG` (its parser has no `Expect(0)`, which
the GNUmakefile checks, and `parser.ATG`'s has), `tests/after-end.ATG`,
and ParseTest on `tests/parse-eof.txt`.

#### Phase D5.5: Coco.ATG in the new notation

Done (2026-12-14). Coco.ATG's character sets are written with
characters, escapes and ranges: `letter = 'A' .. 'Z' + 'a' .. 'z' +
'_'`, `digit = '0' .. '9'`, `eol = '\n'`, `cr = '\r'`, `tab = '\t'`,
`backslash = '\\'`, `printable = ' ' .. '~'`. V2.2 Coco can no longer
build it. Decided:
- **`CHR(n)` stays legal, without a warning**, in place of the
  warning D5 planned.
- **The examples and tests use both forms**: `eol = '\n'` beside
  `cr = CHR(13)`, `'\t'` beside `CHR(32)` in IGNORE, and so on in
  `parser.ATG`, `states.ATG` and `decls.ATG`. `chars.ATG`,
  `badchars.ATG` and `errors.ATG` test `CHR(n)` itself, and are as
  they were.
- **`CHR(28)` left Coco.ATG's IGNORE**: 1CX was V2.2's Oberon-text
  element marker, and grammars are read as bytes. It is the only
  change to the generated `CocoS.Mod`; `CocoP.Mod` is unchanged.

### Development D6: Grammar analysis

Done (2026-12-14).

#### Phase D6.1: Conflict resolvers

Done (2026-12-14). `IF (condition)` at the start of an alternative, or of the body
of an option or iteration, makes a `rslv` node. The parser tests the
condition, which is copied from the source, in place of the lookahead
set. This is the C# way to parse non-LL(1) grammars, usually with
`scanner.Peek` (D3.3). `CheckResolvers` warns "Misplaced resolver: no
LL(1) conflict" and "Misplaced resolver: no alternative", and reports
"Resolver will never be evaluated". `Expected0` does not look through
resolvers. (D4.3 ported `CheckResolvers` and `Expected0`.)

D6.1 added the front end, Coco.ATG's `Resolver` and `Condition`, as
C#'s; Tab and ParserGen needed no change. As with actions (D5.3), a
string a line end cuts off in a condition is "bad string in resolver",
and a condition the end of the file cuts off is "resolver not closed",
reported at its `IF`. `tests/resolvers.ATG` gives the three warnings
and `tests/open-resolver.ATG` the errors. `tests/parser.ATG`'s `Let`
and `Pick` have resolvers in an iteration, an option and alternatives,
which call `Follows`, a declared procedure that uses `ResetPeek` and
`Peek`; ParseTest runs them. Until D7.3 brought token constants, a
resolver compared `val` or token kinds by number.

#### Phase D6.2: Warnings

Done in D4.3. As in C#, report these as warnings that do not stop generation,
where V2.2 reports errors or nothing:

##### D6.2a: Deletable nonterminals

Done in D4.3. "X deletable" for a nonterminal that can derive the empty string.

##### D6.2b: Unreachable nonterminals

Done in D4.3. A nonterminal that the start symbol cannot reach.

##### D6.2c: New LL(1) warnings

Done in D4.3. "contents of [...] or {...} must not be deletable", and an ANY
node that matches no symbol.

#### Phase D6.3: Messages

Done (2026-12-14). Coco's messages give `file:line:col`, warnings say "warning"
(both done in D4.3 for Tab's checks; the parser's messages already had
positions), and the run ends with "N errors detected" and status 1. Errors go to
standard error, the rest to standard output: this finishes E2.

Decided:
- **The summary is always written**, as C#'s is: "0 errors detected"
  after a clean run, and "1 error detected", not C#'s "1 errors".
- **Errors and warnings go to standard error** (`Coco.Errors`), and so
  does the summary, so that `coco g.ATG >/dev/null` still shows it.
  Before writing one, Coco ends the log's line if it is not at the
  start of one, so the two read in order when they are merged.
- **Command-line errors** ("coco: no grammar given") and the usage
  after them go to standard error; `-h` writes the usage to standard
  output.
- **CocoMain writes the summary**, not `Coco.Compile`, so a program
  that calls Compile (TwiceTest) writes none.
- Coco.ATG's last action ends the log's line only if it is not ended
  already, which takes away the empty line after a run with errors.
- `tests/expected-streams.txt` checks each stream alone.

### Development D7: Generated-code features

Done (2026-12-14).

#### Phase D7.1: checkEOF

Done with D5.4 (2026-12-14). Unless `$checkEOF=false`, the parser
expects EOF after the start symbol: `ParserGen` writes `Expect(0)`
after its call in `Parse`.

#### Phase D7.2: CASE for alternatives

Done in D4.5 (`UseCase`, C#'s `UseSwitch`). A choice of more than 5 alternatives, with no resolvers and no
LL(1) overlap, becomes a `CASE la.kind OF`. Up to 3 tokens test as
`(la.kind = n) OR ...`, and larger sets use `StartOf(n)`. Set 0 is the
union of all SYNC sets.

#### Phase D7.3: Token constants

Done (2026-12-14). A constant for each named terminal and pragma, and `maxT`, so that
actions and main modules can name token kinds. C# writes `_name`, which
is not an Oberon identifier, so the Oberon names take a `Sym` suffix:
`identSym` (D3.1).

- `Tab.WriteTokenConsts` writes `nameSym* = n;` for each terminal and
  pragma whose name starts with a letter, as C#'s `GenTokens` and
  `GenPragmas` do: EOF's is `EOFSym`; literals and noSym (`???`) have
  none. All are exported, and so is `maxT`; `maxP` and `nrSets` are
  not.
- Both modules declare them, with the same numbers: the parser at the
  frame's `-->constants`, so that actions and resolvers write
  `identSym`, and the scanner at `-->declarations`, so that a program
  that only scans writes `XS.identSym` without importing the parser.
  The parser writes numbers, not `XS.identSym`, so that it does not
  depend on a generated scanner.
- The scanner frame's own `eofSym` is now the generated `EOFSym`, and
  its `noSym` is `noKind`, so that no frame name ends in `Sym` and no
  token's constant can clash with one (a token named `no` would have).
- Coco.ATG's pragmas are `ddt` and `option` (they were `ddtSym` and
  `optionSym`, which would make `ddtSymSym`), and its actions test
  `la.kind` against `EOFSym`, not 0.
- `tests/parser.ATG`'s `Name` names token kinds by their constants,
  for the pragma and for the tokens `skip` takes as ANY; ScanTest,
  CharsTest and DeclsTest stop at `XS.EOFSym`. target/calc follows.

#### Phase D7.4: Frames

Done (2026-12-14). The frames moved from `src/` to `frames/`, and Tab
reads them: `Tab.Frame`, with `OpenFrame`, `CopyFramePart` and `Read`,
shared by DFA and ParserGen.

##### D7.4a: Copyright.frame

Done. If there is a `Copyright.frame`, looked for as the frames are,
DFA and ParserGen copy all of it to the top of the module, before the
frame. `src/Copyright.frame` puts the GPL notice, with Coco/R's
exceptions, at the top of `CocoS.Mod` and `CocoP.Mod`; it is beside
`Coco.ATG`, not in `frames/`, so that other grammars' modules do not
get it.

##### D7.4b: Frame lookup

Done. Each file is looked for on its own, in the `-frames` directory,
if given, then in the grammar's directory, as C#'s `OpenFrame` does.
Not found, the error names both: "frame file Parser.FRM not found in
dir or grammardir", and without `-frames` it says to give one. The
installed frames are left to E1.

##### D7.4c: Frame markers and checks

Done. Everything up to and including the `-->begin` line is skipped,
so each frame now starts with a comment naming it, under the GPL with
the exceptions, and saying that the modules generated from it are
not. A frame without `-->begin`, or without a marker DFA or ParserGen
asks for, gives "incomplete or corrupt frame file path: -->name not
found", an error, so no module is written, rather than copying to the
end.

##### D7.4d: Old output

Done. `Tab.WriteOutputs` renames a module that is already there to
`name.Mod.old` (`CRF.KeepOld`) before writing the new one. `*.old` is
in `.gitignore`.

`make test` builds `build/frames/` to check all four:
`tests/frames/Copyright.frame` copied first, one frame from `-frames`
and one from the grammar's directory, no `.old` the first time and the
previous modules as `.old` the second, and the errors of a frame
without `-->begin` or `-->pragmas` (`tests/expected-frames.txt`).

#### Phase D7.5: Module names

Done (2026-12-14). The equivalent of C#'s `-namespace` and Java's
`-package`: a `-module prefix` option and a `$module=prefix` pragma,
which name the generated modules `<prefix>Scanner` and
`<prefix>Parser`. Without them, the modules are `<Grammar>S` and
`<Grammar>P` as before.

- `Tab.ModuleNames` gives both names, for DFA and ParserGen.
  `Tab.moduleName` is now an array, "" for none, and
  `Tab.moduleArg` says it came from the command line.
- `-module` wins over `$module`, as C#'s `-namespace` does over
  `$namespace`, but with the warning "-module overrides $module".
- The prefix must be an identifier (`Tab.IsIdent`): `$module=a.b` is
  the error "$module needs an identifier" at the pragma, and
  `-module 9x` the error "-module needs an identifier: 9x", so no
  modules are written. An empty prefix, `$module=`, is none.
- `Coco.Compile` takes the prefix as a new parameter, `module`, after
  `outDir`; CocoMain and TwiceTest pass it.
- `make test` makes calc with `$module=Pre`, with `-module Calc` as
  well, with `$module=` and with the two bad prefixes
  (`tests/expected-module.txt`), checks the files each writes, and
  builds and runs calc's main program against `PreScanner` and
  `PreParser`, and `CalcScanner` and `CalcParser`.

#### Phase D7.6: Trace output

Done (2026-12-14). `-trace letters` and the `$` switches write to a
trace file in the output directory (`tab.trace`, D4.6). The output
covers the automaton, first and follow sets, the graph, ANY and SYNC
sets, statistics, the symbol table and the cross-reference. Decided:

- **The file** is `GrammarTrace.txt`, named after the grammar
  (`CalcTrace.txt`), or `prefixTrace.txt` with `-module` or `$module`
  (D7.5), so that grammars that share an output directory do not
  overwrite each other's; `trace.txt` if a grammar breaks off before
  its name. C# writes `trace.txt` beside the grammar. `tab.trace` is
  a text of its own, and `Tab.WriteTrace` writes it after the parse,
  errors or not, and says "trace output is in path" on standard
  output, as C# does.
- **No traces, no file**: an empty trace is not written, and a trace
  file from an earlier run is left alone.
- **`-trace letters`** takes the letters and digits of `$` (A F G I J P
  S X, 0 to 9); any other letter is a usage error (status 2), where C#
  ignores it. `-x` and `-s` stay, as `-trace X` and `-trace F`.
- **Tests**: the loop over the checked grammars prints each trace file
  after the messages, so the expected files keep their traces; the
  progress line is no longer cut by them. `expected-trace-run.txt`
  checks the names, a run without traces, `-x -s` and a bad letter.
  `tests/expected-trace-cs.txt` is C#'s `trace.txt` for
  `tests/trace.ATG` with `-trace AP` (its comment made `/* */`), and
  `tests/expected-trace-cs.diff` the only differences allowed from
  ours, those D4.3 decided: the line of SYNC, ANY, `[` and `{` nodes,
  which C# leaves 0, and the order of the cross reference list.

#### Phase D7.7: Not carried over

Done (2026-12-14). Recorded in the README, under "Not carried over",
and not implemented:

##### D7.7a: -lines

Done. C# and C++ write `#line` directives. poc has no such directive.

##### D7.7b: Header and include guards

Done. C++'s `-->headerdef`, namespace guards and `COCO_` macros have no
counterpart in Oberon.

##### D7.7c: Init and Destroy

Done. C++'s generated parser calls `Init` and `Destroy` if the grammar
declares them. In Oberon, code at the start and end of the start
symbol's production does the same, so there is no counterpart.

### Development D8: Unicode input

Done (2026-12-14). C# reads UTF-8 when the file starts with a byte order mark (EF BB
BF), and its scanner works on 16-bit characters. In poc, CHAR is 8 bits
and INTEGER is 16 bits under `-O2` (E4), and there is no LONGCHAR. The
plan: `Buffer` decodes UTF-8 to code points in LONGINT; character
classes and the DFA use the range sets of D4.2a; a token's `val` holds
the UTF-8 bytes. Without a byte order mark, input is read as Latin-1
bytes. V2.2's mapping of everything above `7FX` to a blank ends.

Decided (2026-12-14): the reading is chosen when the scanner is
generated, with three settings:
- **bytes**, the default: the scanner as it is now, reading Latin-1
  bytes, smaller, and the same for existing grammars;
- **UTF-8**: the scanner reads UTF-8 and gives code points;
- **detect**: the scanner chooses when it runs, UTF-8 if the input
  starts with a byte order mark and bytes otherwise, as C#'s does.

How the setting is given (an option such as `$utf8=...` after D5.4, a
command-line flag, or both) is still to decide. IGNORECASE follows the
setting: a byte scanner lowers only `A .. Z` (D5.2); one that reads
code points can lower every letter, as C#'s `char.ToLower` does. The
parser is the same whichever setting is used.

The library is pounicode (`~/Repos/Oberon/pounicode`), installed in
`~/.local/lib/poc` and used with `poc -library-path ~/.local/lib/poc`:
`Utf8.Decode` reads code points (invalid bytes become U+FFFD),
`Utf8Files.SkipBom` finds the byte order mark for detect, and
`Unicode.ToLower`, simple case mapping one code point to one as C#'s
`char.ToLower`, lowers for IGNORECASE (`Unicode.Fold` if folding
suits better). Only scanners generated with the UTF-8 or detect
setting import it, and coco itself if it reads UTF-8 grammars; a byte
scanner imports nothing more than now. `make test` will then need
pounicode installed.

Decided (2026-12-14), the rest:
- The setting is the option `$input=bytes|utf8|detect`, and the flag
  `-input` (D8.1), which overrides it with the warning "-input
  overrides $input", as `-module` does `$module`.
- Code points go up to U+10FFFF, not C#'s U+FFFF: `CharSet.maxChar`
  is 10FFFFH, so ANY holds every code point. There is no new escape;
  a character above U+FFFF is written as itself in a UTF-8 grammar.
- Coco reads a grammar as C# does: UTF-8 if it starts with a byte
  order mark, Latin-1 bytes otherwise; its own scanner is generated
  with the detect setting. The flag `-encoding latin1|utf8` makes it
  read the grammar one way or the other whatever its start (D8.4).
- The UTF-8 code is in the one `Scanner.FRM`, at markers where DFA
  writes it; a byte scanner is as before.
- IGNORECASE in a scanner that reads code points lowers with
  `Unicode.ToLower`.
- Invalid UTF-8 becomes U+FFFD, as pounicode decodes it; the UTF-8
  setting skips a byte order mark at the start; detect without one
  reads bytes.

#### Phase D8.1: The setting

Done (2026-12-14). `Tab.input` holds the setting, `bytes`, `utf8` or `detect`, and
`Tab.inputArg` says it came from `-input`. `$input` must come before
the scanner's sections (CHARACTERS, TOKENS, PRAGMAS, COMMENTS,
IGNORE), as IGNORECASE does in C#, since the sets and literals are
made with it. `Coco.Compile` takes it, and the grammar's encoding
(D8.4), as new parameters.

#### Phase D8.2: The frame

Done (2026-12-14). In a scanner that reads code points, `Buffer.Read` and `Peek`
decode UTF-8 when the buffer reads it (`utf8`), set by `OpenFile` and
`OpenString` from the setting and the byte order mark, and by
`SetUtf8`. `pos` stays a byte offset, so `SetPos` and `GetString` work
as before; `col` counts characters. `AddCh` writes the token's text,
`t.val`, as UTF-8, so a byte read as Latin-1 is two bytes in it from
80X on. `SetScannerBehindT` and a context's `apx` count those bytes.
A character above 0FFX takes its start state from an `ELSIF` chain
DFA writes at `-->start`, not from the table. The frame's new markers,
`-->imports`, `-->buffer`, `-->bufferprocs`, `-->open`, `-->read`,
`-->peek`, `-->addch`, `-->behind` and `-->start`, are empty in a byte
scanner, or hold the code it had before.

#### Phase D8.3: DFA

Done (2026-12-14). In a scanner that reads code points, DFA keeps the transitions
above 0FFX, which it drops for bytes. `CheckLiteral` compares a
literal's UTF-8 bytes. IGNORECASE lowers `ch` with `Unicode.ToLower`,
and `CheckLiteral` a copy of the token, code point by code point.
Coco.ATG lowers the sets and literals the same way.

#### Phase D8.4: Coco reads UTF-8 grammars

Done (2026-12-14). Coco.ATG sets `$input=detect`, so `CocoS` reads a grammar with a
byte order mark as UTF-8, and Tab's `Unescape` reads a token's text as
UTF-8. `-encoding latin1|utf8` gives `CocoS.Buffer.SetUtf8`. Escape
writes a character above U+FFFF as itself, as there is no escape for
it. GLOBAL's and FIELDS' text ends where their last token does,
counted in characters, so a grammar read as UTF-8 copies it whole.
A byte scanner reports a literal with a character above 0FFX as
"character value too large"; one that reads code points, a surrogate
as "a surrogate is not a character". A set may hold characters a byte
scanner never reads, as before, without a message.

#### Phase D8.5: Tests and documentation

Done (2026-12-14). A UTF-8 grammar, with its scanner run on UTF-8 input; detect
with and without the byte order mark; IGNORECASE on letters beyond
`A .. Z`; a Latin-1 grammar; the README and AGENTS.md; `make test`
builds with `-library-path ~/.local/lib/poc`. `tests/uni.ATG` (escapes)
and `tests/uni-raw.ATG` (UTF-8 with a byte order mark) must give the
same modules; `tests/UniTest.Mod` runs uni.ATG's scanner on
`uni.txt`, which holds a byte that is not UTF-8, as read (utf8) and
under `-input detect` with and without a byte order mark;
`tests/latin1.ATG` is a Latin-1 grammar, also read with `-encoding
utf8`; `tests/input.ATG` has the errors of `$input`, and
`expected-input-flags.txt` those of the flags.

### Development D9: Examples, tests and documentation

Done (2026-12-14): D9.1 to D9.6 are done.

Decided (2026-12-14):
- The program is `pococo`, not `coco`: the Oberon it generates is for
  poc, and C#'s, Java's and C++'s programs are all called Coco. The
  build output (`build/pococo`), the usage line, the `pococo:` before a
  command-line error, the installed directories and the man page take
  the name; the modules (`Coco`, `CocoMain`, `CocoS`, `CocoP`), the
  grammar `Coco.ATG` and the repository keep Coco, the name of Coco/R
  (D9.6).
- `make install` installs the program, its man page and the frames;
  the program looks for a frame in the installed frames directory last
  (D9.6).
- A man page, `man/pococo.1`, in mdoc; `make test` lints it with
  mandoc and checks its SYNOPSIS against the usage line (D9.6).
- Taste reads its program's input from a file given after the source,
  or from standard input without one (D9.1).
- Taste's symbol table is in the grammar's declarations, so it reports
  with `SemErr` (D9.1).

#### Phase D9.1: Taste

Done (2026-12-14). Port the C# Taste example (a small language and its compiler to a
stack machine) to Oberon as `examples/taste`, and make it part of
`make test`. `taste prog.TAS [input]` compiles `prog.TAS`, lists the
code, and runs it, its `read` statements reading `input`, or standard
input without one (C# reads a file `Taste.IN`). The symbol table is
in the grammar's declarations, those after IMPORT, which the parser
nests in `Parse`, where `SemErr` can be called (GLOBAL's are at module
level, where it cannot; in
C#, `SymbolTable` reports through the parser, which an Oberon module
could do only by importing the parser that imports it); the code
generator is a module of its own, `CodeGen`, given to the parser in a
FIELDS field, so the main module can list and run the code after
the parse.

Done: `examples/taste` has `Taste.ATG`, `CodeGen.Mod` and
`TasteMain.Mod`, and C#'s `Test.TAS` and `Taste.IN`; `make test` runs
it from a file and from standard input (`expected.txt`). Values are
LONGINTs, as C#'s are ints. Where it differs: CONST's operand has 4
bytes, not C#'s 2, so a number in the program can be any LONGINT
(above, "number too large"; C# keeps its low 16 bits, so `40000` is
-25536); the code after a CONST is 2 bytes further on, so the
listing's addresses are not C#'s, but the opcodes and the program's
output are, checked against C#'s Taste when this was done. The
interpreter stops with a message, status 1, on a
division by zero, a read with no number left (C#'s loops for ever),
and a full stack. `expected-errors.txt` checks the compiler's
messages (`bad.TAS`), these runtime errors and files that cannot be
read. `Taste.ATG` is one of `make test`'s good grammars; it has
C#'s LL1 warning for the dangling else.

#### Phase D9.2: Error tests

Done. Each of pococo's errors and warnings is in the expected output of
a test in `tests/`, and `tests/messages.txt` lists them: each line gives a
message, or enough of it to find, and the expected file that holds it.
`make test` checks that each file has its message, so that list is
where a new message goes, with its test, and what D9.4 documents.

Most messages were tested already, by the grammars of D3 to D8. D9.2
adds the rest:

- `semantic.ATG`: FIELDS given twice, a surrogate in a literal of a
  scanner that reads UTF-8, a pragma's string in a production, `(.`
  inside an action, and attributes on the grammar symbol;
- `noscanner.ATG`: an undeclared string in a production when a token
  without a structure means no scanner is generated;
- `nogram.ATG`: no production for the grammar's name;
- `sync.ATG`: a symbol Coco's parser does not expect at a SYNC point
  ("this symbol not expected in TokenDecl");
- `expected-cmdline.txt`: each option given without its value, an
  unknown option, two grammars, an unknown trace letter, and an output
  directory that does not exist ("cannot write", B4).

A pragma used by its name in a production is not reported as one: as
in C#, `FindSym` looks only at terminals and nonterminals, so the name
is taken for a nonterminal with no production. The generated parser's
`"syntax error"`, for an error number with no message, cannot happen
in Coco's own parser and has no test.

#### Phase D9.3: Documentation

Done (2026-12-14). README: the notation, the generated interface, the command line,
and how this version differs from C# Coco/R. The C#
user manual (UserManual.pdf on the home page) describes the notation;
the README gives the Oberon differences. AGENTS.md: the new modules
and the bootstrap. D9.4 and D9.5 replace the pointer to C#'s manual
with manuals of our own; the README then points to them.

The README is rearranged: the command line, with its messages and
exit status; the notation, as what differs from C#'s User Manual
(Oberon in the grammar, characters, strings and tokens, options and
trace switches, V2.2's notation, and the errors C# does not report);
the generated scanner and parser, with a main program; `Coco.Compile`;
a short list of the differences from C#, pointing to PLAN's "Decided"
entries for the reasons; and the examples. It no longer points to
V2.2's `Coco.Tool` for the notation, and no longer gives exit status
99, which B4 took away; neither does the man page. AGENTS.md already
had the modules and the bootstrap; it now notes B4's `CRF.Store` and
that README.md is where a change to the notation or the interface is
documented.

#### Phase D9.4: Reference Manual

Done (2026-12-14). A Reference Manual that documents this Coco/R completely, on its
own, without C#'s manual beside it:
- the grammar notation: every section and token, characters, strings
  and escapes, sets and ranges, tokens, pragmas, comments, IGNORE and
  IGNORECASE, productions, attributes and actions, ANY, SYNC, WEAK,
  resolvers, the options, and what V2.2 notation is still read and
  the warning it gives;
- every error and warning coco gives, what it means, and how to fix
  it (D9.2's tests cover each one);
- the command line: every option, the frame files and where they are
  looked for, the traces and what each shows;
- the generated scanner and parser: the modules, types and
  procedures they export, `Buffer`, `Scanner`, `Token`, `Errors`,
  `Parser`, Peek, how to use several at once, and the frames'
  `-->name` markers for writing frames of one's own;
- `Coco.Compile`, the library interface;
- the differences from Coco/R for C# and from V2.2, each with its
  reason (the "Decided" entries of D4 to D8).

`docs/reference-manual.md`, in Markdown, with numbered sections, a
Contents list linking to them, and cross references `§n.n`:
1 introduction, with C#'s User Manual and V2.2's `Coco.Tool` as
background reading; 2 the command line, the files, the frames and
where they are looked for, the traces, the exit status; 3 the
notation, section by section, the options, Unicode, V2.2's notation
and the grammar of grammars; 4 the generated scanner and 5 the
parser, each exported name, what an action can use and the reserved
names, a main program, several at once; 6 the frames and every
`-->name` marker; 7 `Coco.Compile`; 8 every message, grouped as
`tests/messages.txt` groups them (command line, grammar analysis,
scanner generator, notation, Coco's syntax errors), each with an
example, what it means and how to fix it; 9 the differences from C#
(and what is not carried over) and from V2.2. `make test` now checks
that each message text in `tests/messages.txt` is in the manual.
The README shrinks to an overview: building, a short "Using pococo"
pointing to the manual's sections, the examples, the layout and the
history; it still names C#'s User Manual and `Coco.Tool` as
background. AGENTS.md and the man page's SEE ALSO point to the
manual.

#### Phase D9.6: pococo: name, installing, man page

Done (2026-12-14). The program is renamed `pococo` (see D9's decisions); its
banner still says Coco/R. `make install` (`PREFIX ?= ~/.local`,
`DESTDIR` honoured) installs `bin/pococo`, `share/man/man1/pococo.1`
and the frames in `share/pococo/frames`. A frame not found in the
`-frames` directory or the grammar's is looked for in the installed
frames directory: `$POCOCO_FRAMES` if it is set, else
`$(PREFIX)/share/pococo/frames`, which make writes into the module
`PococoConfig` when it builds. `man/pococo.1`, in mdoc, documents the
command line, the options and pragmas, the trace letters, the frames
and the files Coco reads and writes, the messages and the exit
status. `make test` runs `mandoc -T lint` on it, checks that its
SYNOPSIS is the usage line, and finds a frame through
`POCOCO_FRAMES`.

Done: `make test` installs below `build/inst` with `DESTDIR`, runs the
installed pococo with `POCOCO_FRAMES` naming the installed frames, and
checks the message naming the directories searched when a frame is
in none (`expected-frames-installed.txt`). It runs without the
installed frames (`POCOCO_FRAMES` set but empty), so an installed
pococo cannot hide a missing frame.

#### Phase D9.5: User Manual

Done (2026-12-14). A User Manual that shows how to use this Coco/R, with examples
that build and run (and that `make test` checks, so they stay right):
writing a first grammar, a scanner alone, a calculator with
attributes and actions, a main module with its own `Errors`, error
recovery with SYNC and WEAK, resolving LL(1) conflicts, CONTEXT
tokens, a parser run from an action (include files), IGNORECASE, and
the Taste compiler of D9.1 as the larger example. It refers to the
Reference Manual for the details. This closes E5.

Done as `docs/user-manual.md`: twelve numbered chapters with a
Contents list, citing the Reference Manual as "RM §n.n", linked. Six
new examples, each with a grammar, a main module, inputs and the
output expected for them: `examples/first` (a first grammar),
`scanner` (the scanner alone, comments and a comment not closed),
`errors` (a main module with its own `Errors`, SemErr and Warning),
`recovery` (SYNC and WEAK), `resolvers` (IF resolvers using `la` and
`Peek`), `ignorecase`. The calc, context, include and Taste examples
have chapters of their own; Taste's shows its symbol table in the
declarations, CodeGen in a field, its productions and its errors.
`make test` builds and runs the new examples on their inputs and
compares the output with `expected-<input>.txt`, and
`tests/quotes.awk` checks that every code block the manual marks with
`<!-- file: path -->` is in that file, as whole lines, so the manual
cannot drift from the examples. README, the Reference Manual, the man
page and AGENTS.md point to it.

## Enhancements

### Enhancement E1: Install

Done with D9.6 (2026-12-14). A `make install` that puts the program
on PATH and the frame files (`frames/`) where it finds them without
`-frames`. D9.6 did this: `make install` and `make uninstall` put
`pococo`, its man page and the frames under `PREFIX` (default
`~/.local`; the frames in `$(PREFIX)/share/pococo/frames`), pococo
looks there (`PococoConfig.framesDir`) after `-frames` and the
grammar's directory, and `make test` checks that it finds them.

### Enhancement E2: Diagnostics on standard error

Done with D6.3 (2026-12-14). Everything went to `Oberon.Log`, which
is standard output. Now errors and warnings go to standard error, as
poc's do, and the progress line and the traces stay on standard
output: D3.4 did this for generated compilers, D6.3 for Coco.

### Enhancement E3: Line and column in generated compilers' errors

Done (D3.3, D3.4). A generated parser calls its error procedure with a position
only. A helper in CRF (`LineCol(t, pos, line, col)`, as in Coco.Mod)
would let a compiler report `file:line:col`, and `examples/calc` would
show it. D3.4 replaces this: tokens carry their line and column.

Tokens carry their line and column, the
generated `Errors` writes `file:line:col: message`, and
`examples/calc` shows it.

### Enhancement E4: Size model

Done (2026-12-14), with E4.1 and E4.2. Built with the default `-O2` (16-bit INTEGER, as on the Oberon
system). Check the limits that follow (CRS's `col` and line counts,
table sizes in CRT) and whether `-OC` builds and passes `make test`.
Decided (2026-12-14): stay with `-O2`; D3 onward uses LONGINT for
positions, line and column numbers, and anything else that can grow
past 32767.

Reopened (2026-12-14): pococo should build and pass its tests under
both `-O2` and `-OC`. Nothing in it needs 16-bit INTEGER; what fails
under `-OC` is pounicode's `Utf8.Rune`, which is `SYSTEM.INT32`. Under
`-O2` LONGINT is 32 bits, so a LONGINT character passes as a Rune;
under `-OC` LONGINT is 64 bits and that is a narrowing, which poc
refuses. (poc's `INTn` mix with the predeclared integers by width, so
no change to poc is needed. `SHORT` is no way across: `SHORT` of a
LONGINT is 16 bits under `-O2`. No predeclared type is 32 bits in
both models, so Rune stays `SYSTEM.INT32`.)

#### Phase E4.1: Characters as Utf8.Rune

Done (2026-12-14). Decided (2026-12-14): in a scanner that reads UTF-8, the
characters (`ch`, `valCh`, `Buffer.Read`, `Peek`, `Decode`,
`PeekDecode`) are `Utf8.Rune`; the frame takes the type from a frame
part, `Utf8.Rune` or LONGINT by the scanner's encoding, so a Latin-1
scanner needs no Utf8. A Rune widens to LONGINT by itself in both
models. pococo's own `Tab` and `DFA`, which keep code points as
LONGINT, convert with poc's predeclared `VAL(Utf8.Rune, x)` where one
goes to Utf8. Generated code stays as close to the report as now.

Done: the frame declares `Char* = -->chartype;` and uses `Char` for
`ch`, `Read` and `Peek`; DFA puts `Utf8.Rune` or `LONGINT` at the
marker and declares `valCh`, `Decode` and `PeekDecode` as `Char`;
`Tab.Escape`, DFA's `ToUtf8` and Coco.ATG's `Lower` convert with
`VAL(Utf8.Rune, x)`. The Reference Manual lists the marker and the
type. Two warnings' positions in Coco.ATG moved (`expected-good.txt`,
`expected-twice.txt`).

#### Phase E4.2: make test-oc

Done (2026-12-14). Decided (2026-12-14): a target `test-oc` builds pococo with
`-OC` in a build directory of its own and runs the tests there,
generated scanners and parsers and examples included, with the same
expected outputs; `make test` stays `-O2` only. AGENTS.md says to run
both before a commit.

Done: `make test-oc` copies the tree, without `.git` and the build
directories, to `build-oc/tree` and runs `make test` there with
`-OC` added to `POCFLAGS`; the expected outputs name `build/`, and in
the copy they still match. Every test passed once Taste's number
limit was `7FFFFFFFH`, what CONST's 4 bytes hold, and not
`MAX(LONGINT)`, which is 2^63-1 under `-OC`.

### Enhancement E5: Documentation of the grammar notation

Done (2026-12-14). `oberon-text/Coco.Tool` (`src/Coco.Tool` until D4.7) was the only guide in the repo and is written for
the Oberon system. Write a plain guide to the notation and to writing a
main module for a generated compiler, or find Coco.Report and point to
it.
D9.4 (Reference Manual) and D9.5 (User Manual) did this:
`docs/reference-manual.md` documents the notation, and
`docs/user-manual.md` shows how to write grammars and main modules.

### Enhancement E6: Byte position in error messages

Done. V2.2 reported an error by its byte position in the input, which
Coco turned into a line and column. Since D3.4 errors give line and
column only. Decided (2026-12-14): give the byte offset too, from 0,
for those used to V2.2's positions. `Errors.Error` and `Warning`,
`WritePos`, and the parser's `SynErr` and `SemErr` take a `pos` after
`col` (the token's `pos`, or the start of a comment left open), so an
extension of `Errors` gets it, and messages read
`file:line:col: (pos N) message`, which editors still parse as
`file:line:col:`. Coco's own `Errors` and the generated `Errors` both
write it; `target/calc` and the tests' expected outputs are updated.

### Enhancement E7: An Oberon-2 grammar, with -strict

Done. A scanner and parser for poc's Oberon-2, the language of
Peaseblossom's reference guide (`~/Repos/Oberon/Peaseblossom/doc/
reference-guide.md`), with a `-strict` mode that accepts only the
Oberon-2 report, as `poc -strict` does, giving poc's messages (`... is
not in the Oberon-2 report (-strict)`). Decided (2026-12-14): in
`examples/oberon2/`, built and tested by `make test`, with a chapter
in the User Manual. It keeps a symbol table (#3b), so `-strict`
catches both the extensions that are syntax (initializers, record and
array literals, declarations after procedures, external procedures
and variables, `_` and `$` in identifiers, hexadecimal constants of
16 digits taken as 64-bit patterns) and those found by name when the
program does not declare its own (HUGEINT, ASSERT, `VAL`, the
unsigned types, and `SYSTEM`'s names beyond Appendix C); those that
need types (array assignment, indexing a string constant, `ORD` of a
set, comparing `SYSTEM.PTR`) are listed as not checked.
Tested on poc's own sources, which poc compiles with `-strict`, and
on small inputs that use each extension.

Done (2026-12-14): `examples/oberon2/Oberon2.ATG` and
`Oberon2Main.Mod`, `oberon2 [-strict] file ...`; User Manual
chapter 12.

- One grammar, for poc's language; a field `strict` says whether an
  extension's action reports it. Each is reported where poc reports
  it, with its message, so the two can be compared line for line:
  a result type at the `:` before it, as poc does.
- Names: a table of the names the program declares that are also
  extensions, dropped at the end of the procedure that declares them,
  and the name `SYSTEM` is imported as (`S.ADDRESS` is named as
  written).
- Not checked, needing types or values: an integer constant too large
  for `LONGINT`, a set element above `MAX(SET)`, indexing a string
  constant or its `LEN`, assigning an array of another type, `ORD` of
  a `SET`, comparing `SYSTEM.PTR` with another pointer type, the
  address of an external procedure. Not copied from poc: its error for
  an export mark on a parameter, and for `{x := 1}` outside a literal.
  The END name that does not match is reported at the name, where poc
  reports it at the declaration.
- Compared with `poc -OC -strict -check`: the tests' inputs agree
  exactly; on Peaseblossom's rtl/llvm, 649 reports to poc's 624. The
  27 more are extensions found by name in InStr and OutStr, which poc
  does not reach, since it skips its later checks on a file whose
  parser reported an error (with the read-only parameters removed,
  InStr agrees exactly); the 2 fewer are set constants above
  `MAX(SET)`, not checked. rtl/voc agrees exactly; pococo's src/ shows
  the same as rtl/llvm.
- `make test` runs the inputs with and without `-strict` against
  `examples/oberon2/expected.txt`, and parses pococo's sources and
  poc's (`POCSRC`, default `../Peaseblossom/src`, skipped if absent),
  which must give no message, also under `-strict` for poc's.

### Enhancement E8: Another of C#'s Coco/R examples

Done. Port another example from Coco/R's home page, as Taste was in
D9.1. Decided (2026-12-14): first download the candidates (`C/C.atg`,
the C# grammars `CS/CSharp*.ATG`, `Doc/AST.zip` and others on the
page) into `/usr/local/sw/src/coco-r`, say what each is, and choose
then. They are in `/usr/local/sw/src/coco-r/examples`. Chosen
(2026-12-14): the AST example, `Doc/AST.zip`, which is Java: Taste
parsed into an abstract syntax tree, which is then printed (#1c); in
`examples/ast/`, built and tested by `make test`, with User Manual
chapter 13 (#2a); the tree in a module of its own, `AST.Mod`, with an
abstract `Node`, an extension for each construct and a type-bound
`Dump` (#3a); its output the Java's exactly, the Java's saved output
being the test's expected file (#4a). `C/C.atg` is E10.

Done (2026-12-14): `examples/ast/Taste.ATG`, `AST.Mod` and
`TasteMain.Mod`, `ast prog.TAS`; User Manual chapter 13 ("Where next"
is now 14).

- The Java was generated with Java Coco/R, built from
  `/usr/local/sw/src/coco-r/Java/src`, and run on `Test.TAS`; its
  output is `examples/ast/expected.txt`, which `ast` matches line for
  line, the space after `else` included.
- `AST.Mod` does not report errors, as `AST.java`'s `Proc` does
  through the parser: `Add` returns how many objects of the same name
  the procedure has already, `Find` returns `NIL`, and the grammar's
  `Declare` and `Find` report them with `SemErr` and give `_undef` for
  an undeclared name, as the Java does. `AST.Mod` has its own
  `String`, not importing the generated modules. The lists are linked
  through fields `next`.
- Where the Java stops with an exception, `ast` goes on: a number
  above 7FFFFFFFH is an error, as in Taste, and `Dump` prints nothing
  for a part a syntax error left out (`NIL`). `ast` ends with status 1
  when there are errors, 2 when the file cannot be read; with no file
  it prints `-- No source file specified`, as the Java does.
- `make test` checks `Test.TAS` against `expected.txt`, and `bad.TAS`
  (names declared twice and not declared: the Java's messages and
  tree), `syntax.TAS` (syntax errors and a number too large), a file
  that is not there and no argument against `expected-errors.txt`.
  Its grammar is in `GOOD`, with the LL(1) warning at `else`.

### Enhancement E9: pococo's output against C#'s

Done. Check what pococo decides against what Coco/R for C# decides
on the same grammars: its messages and LL(1) warnings, the `-trace`
output (FIRST and FOLLOW sets, the DFA's states), token numbers and
the parser's structure. Decided (2026-12-14), in two phases.

pococo decides as C# does. Apart from positions, every difference is
one PLAN.md already records, or one of these, which E9 decided:

- **A string declared twice** (`kw = "if". kw2 = "if".`) gives only
  "token string declared twice": `TokenDecl` no longer calls
  `MatchLiteral` for it, which also gave "tokens kw2 and kw cannot be
  distinguished" (D4.4). C# does not report that one, because its
  `SemErr` drops it as too close to the first.
- **One name per literal** stays (D5.1), and is now in the reference
  manual (§3.6, §8.3.2, §8.4.31, §9.1.2). C# keeps each spelling apart,
  so where `"\x0069f"` follows `if_ = "if"` it silently makes a second
  terminal for the same text, and its scanner has two `case "if":`
  labels, which do not compile (`tests/chars.ATG`).
- **A literal is shown as the grammar first spells it** in the traces
  and in Coco's messages, as in C#: `Tab.SymbolDesc` and
  `Tab.LiteralDesc` have `text`, which `Coco.ATG`'s `Spelling` makes
  from the token (a character in double quotes, lowered under
  `IGNORECASE`). The generated modules still use `name`, the escaped
  form.
- **"empty token not allowed"** is reported at every `""`, also in a
  production when `TOKENS` declared `empty = ""` (`Coco.ATG`'s
  `Literal` checks it); C# reports it only at the declaration. Kept.

The comparison scripts are in `tools/` (`tools/README.md`), and need
`dotnet` and C# Coco/R built from its sources.

#### Phase E9.1: Coco/R's test suite

Done. `Doc/TestSuite.zip`'s 23 grammars, translated to pococo's
notation (`/* */` and `//` comments made `(* *)`, and in `TestSem` a
`using` line and a `'` in an action dropped), are in `tests/testsuite`,
with pococo's messages and traces as the expected output that `make
test` checks (`tests/testsuite/README.md`). Against C# 2014's output
the messages differ only in `TestTokens1`, where pococo takes
`B2 = '\u0007'` and `C2 = "\b"` as the literals B1 and C1 and reports
"token string declared twice". Against the zip's expected output, from
C# 2007, also `TestReached`, where 2007 counted "B cannot be reached"
as an error and 2014 and pococo give a warning. The traces differ
only in what D4.3 and D8 record: the lines of `SYNC`, `ANY`, `[` and
`{` nodes, the order of the literals and the cross reference, escapes,
1114111 for 65535, and semantic-action offsets, which the suite's CR
LF line ends shift.

#### Phase E9.2: Our own grammars

Done. C# Coco/R (the 2014 sources, banner "Apr 19, 2011"), built with
`dotnet`, and pococo ran on every grammar in `tests/`, `examples/` and
`src/` (`tools/compare-cs.sh`). The examples and `Coco.ATG` give the
same messages and traces. In `tests/` the differences are pococo's
own:

- its messages for what C# does not check: section order (D5.2b),
  options and trace switches (D5.4), `$input` (D8.1), `GLOBAL` and
  `FIELDS` given twice and reserved names (D3.5), surrogates and
  characters above U+FFFF (D8), text after `END X.`;
- its messages for strings, actions, attributes, resolvers and
  comments that do not end (D5.3, D6.1), where C# reports the
  syntax error that follows;
- C#'s recovery, where `CHR` (which C# lacks) and a character above
  U+FFFF stop it from reading part of a grammar;
- the literal display, the duplicate string, and C#'s second `if`
  terminal, above;
- in `tests/latin1.ATG`'s traces, the columns after a name with `é`:
  the traces hold names in UTF-8, and pococo padded them by bytes,
  where C# pads by characters. B5 fixed it.

"Tokens X and Y cannot be distinguished" comes twice for each pair in
`tests/errors.ATG` from C# as from pococo (D4.4).

Repeated after E18-E21 (2026-12-15): on the repository's grammars,
C#'s comparison with the new build gives the same messages and traces
as its comparison with v1.0, so E18-E21 changed nothing C# can see.
On 200 random grammars with nested alternatives, options, iterations,
`ANY`, `SYNC` and `WEAK` (69 with LL(1) warnings, 3 with errors), the
messages and traces match C#'s exactly.

### Enhancement E10: A C grammar

Done. Port Coco/R's C grammar, `C/C.atg` (in
`/usr/local/sw/src/coco-r/examples`), as an example. Its resolvers
tell a declaration from an expression by whether a name is a type,
but it has no actions that record the names `typedef` declares, so
they cannot work as they stand: add those actions, with a table of
the type names in scope. Decided (2026-12-14), when E8 chose the AST
example.

Decided (2026-12-15):

- **C.atg's bugs are fixed**, not kept. C# Coco/R's parser from
  C.atg, built with its `SymTab.cs`, reports "ident expected" at the
  first parameter of `int main(void)` and `int f(int a)`, and loops
  for ever on most inputs, among them every syntax error tried. The
  fixes (all but the last are listed at the top of `examples/c/C.ATG`):
  - `IsType0` took a prototype's parameters for an old style
    identifier list unless the first was a `typedef` name;
    `IsIdentList` asks whether the first is an identifier that is not
    a type's.
  - `DeclSpecifierList`'s and `SpecifierQualifierList`'s loops,
    which have only a resolver, went on while `!IsDeclarator()`, TRUE
    at `,`, `)`, `{` and any other token that cannot start a
    declarator, so the body took nothing and reported errors for
    ever. `IsSpecifier` is TRUE only at a specifier.
  - `Continued` was TRUE at any token but a `,` before `}`, so an
    initializer list looped at its `}`; it now needs the `,`.
  - `IsAbstractDecl` took a parameter's name for an abstract
    declarator when it was a type's; a name is abstract only as a
    type's name right after `(` (`int f(int (T))`).
  - `float` was missing from the sets of type keywords.
  - The resolvers call `ResetPeek` before they peek.
- **After a type specifier a name is the declarator**, even a type's
  (`int T;`), as C has it.
- **C's scopes**: blocks, a `for`'s, and parameter lists open
  scopes; a function's body sees its parameters, old style ones too;
  ordinary names and enumerators are entered, `typedef`'s as types';
  struct and union members and tags are not.
- **`c [-d] file ...`** reports errors and a status (1 for errors, 2
  for a file it cannot read or a bad command); `-d` prints each name
  declared, `line:col type|name X`, indented two spaces a scope.
- **Tests**: hand-written C 89 files in `examples/c`. `types.c`'s
  names (`expected.txt`) and four files with a syntax error each, an
  unreadable file and the usage message (`expected-errors.txt`); `make
  test` and `make test-oc` check both.
- **Error recovery stays C.atg's**: no `SYNC` or `WEAK`, so the
  first error ends the parse. Every error input must end: `types.c`
  with each of its 336 tokens deleted, and cut after each, gave 672
  inputs, and the parser ended on each within 5 seconds, with status
  0 or 1.
- **Documentation**: User Manual chapter 14 ("Where next" is now 15)
  and an entry in `README.md`.

pococo gives `C.ATG` the one LL(1) warning C# gives `C.atg` (the
dangling `else`).

### Enhancement E11: Indent by two spaces

Done. The hand-written modules and the frames indented with one tab
for each level, as the V2.2 sources they came from did, and the
grammars, the examples and the productions ParserGen writes with two
spaces. Decided (2026-12-15): two spaces everywhere. Every tab in
`src/*.Mod` (but `CocoS.Mod` and `CocoP.Mod`, which are generated),
`frames/*.FRM`, `target/calc/*.Mod` and `tests/*.Mod` is now two
spaces: the indentation, the tabs in the strings DFA and ParserGen
write as code, and those after a frame's `-->` markers. ParserGen's
error table and the symbol constants Tab writes are indented
with two spaces, not `9X`. So the modules
pococo generates indent with two spaces too, and `CocoS.Mod` and
`CocoP.Mod` were generated again. `GNUmakefile`, `oberon-text/`,
`tests/testsuite/` and the Taste programs keep their tabs.

### Enhancement E12: A Buffer that reads a stream

Done. A generated compiler could read only a whole file (`OpenFile`)
or a string (`OpenString`): D3 left reading from a stream for later,
and poc's `Files` works from a file's length, so `OpenFile` reads
nothing from a pipe. Decided (2026-12-15):

- **A `Source` in the scanner frame**: `Source` has a method
  `Read(VAR buf, beg, max): LONGINT` to extend, which gives up to
  `max` bytes and returns 0 at the end; `OpenSource(src)` makes a
  buffer that calls it when the scanner needs more. `OpenInput()` is
  one for standard input, read through poc's `In` a line at a time,
  so every scanner imports `In`.
- **The buffer keeps all it has read**, growing as it fills, as C#'s
  does for a stream it cannot seek: `Pos`, `SetPos` and `GetString`
  work as on a file, and `SetPos` and `GetString` past what has been
  read read on.
- **No waiting on a terminal**: `Read` and `Peek` call the source only
  when the buffer has no next byte; a code-point scanner's `Decode`
  reads only as far as the sequence its lead byte starts, and `Start`
  reads a byte order mark's other two bytes only after a first
  `0EFX`. A CR at the end of a part still makes `Peek` read the next
  byte, but `OpenInput` ends a part only at a LF.
- **`calcmain` reads standard input** when given no file. `make test`
  runs `in`, `in-crlf`, `in-cr`, `in-nul`, `open`, `bad` and `big`
  through a pipe (the messages without a file name), and 100 copies
  of `in.txt`, past the buffer's first 1024 bytes;
  `tests/interactive.sh` checks that it prints the first line's value
  before the second line is written. `UniTest` reads `uni.txt`, and
  the same with CR LF, through a `Source` that gives 1, 2, 3 or 5
  bytes at a time, and from standard input, and must give what
  `OpenFile` gives; `DetTest` does the same with a byte order mark
  split between reads.
- **pococo does not read its grammar from standard input**: it needs
  the grammar's directory for the frames and its output, and a file
  name for its messages.
- **Documentation**: User Manual §4.5 and Reference Manual §4.1, §4.2,
  §4.3 and the frame markers' table.

A scanner frame now needs a third `-->open`, in `OpenSource`; with an
older frame pococo reports "incomplete or corrupt frame file ...:
-->open not found" and writes nothing. `CocoS.Mod` was generated
again from the new frame.

### Enhancement E13: A Java grammar

Done. Coco/R's `Java/Java.ATG` (Java 1.4), ported as `examples/java`,
after the C grammar (E10): its 11 resolvers only peek at the tokens
ahead, with no table of names, and its actions check modifiers and
expression statements. Chosen over the C# grammars: `CSharp.ATG` has
34 resolvers and handles `#if` and `#define` itself, and `CSharp2.ATG`
and `CSharp3.atg` need patched frames. Decided (2026-12-15):

- **The defects in Java.ATG are fixed**, and listed at the top of
  `Java.ATG`, found by building it with Coco/R for Java and running it
  on small programs:
  - after `instanceof` Type no operator could follow, so `o instanceof
    A && c` was a syntax error;
  - a cast, a selector (`.x`, `.super(...)`, `.new`) and an index did
    not set the expression's kind, so `(A) m();`, `a().b;`, `new
    A().x;` and `m()[0];` were taken for statements and `a.new B();`
    was not; "not a statement" no longer gives the kind's number.
- **`assert` is added**, and a member's modifiers are one list
  (`{Modifier} (Block | MemberDecl)`, no LL(1) conflict), where
  Java.ATG read a leading `static` by itself: `static static int x;`
  is a repeated modifier, not a syntax error, and `final { }` an
  initializer with a modifier it may not have.
- **`javaparse [-d] file ...`**: with `-d`, each class, interface,
  field, method, constructor, initializer and anonymous class, with
  its modifiers, indented by class and body nesting. Errors to
  standard error; status 1 for errors, 2 for a file that cannot be
  read or a bad command line.
- **Its tests**: `-d` on `Shapes.java`, and the errors of
  `badmods.java`, `badstats.java` and `badsyntax.java`. Java.ATG with
  the same fixes, built with Coco/R for Java, gave the same messages
  (1,898 of them, quotes aside) as `javaparse` for each of 1,210
  inputs, `Shapes.java`'s first version and `badmods.java`'s each with
  one token deleted or doubled.
- **Documentation**: User Manual chapter 15, "Resolvers that only
  peek: Java"; "Where next" became chapter 16.

The start symbol is `Java`, not `CompilationUnit`, so the modules are
`JavaS` and `JavaP`. Semantic errors are reported at `la`, as
Java.ATG's are. Not changed: an interface's methods are checked
against the modifiers an interface may have, as in Java.ATG, so
`private void f();` in an interface is not reported.

### Enhancement E14: Error recovery for the C grammar

Done. `examples/c` had no `SYNC` or `WEAK`: its parser went on after
an error only while `Expect`'s reports kept it in step, and stopped at
a token no declaration can start, as in `int k = 3 3;`. Decided
(2026-12-15):

- **Two `SYNC`s**: after each external declaration, `ExternalDecl SYNC
  {(ExternalDecl | StrayBlock) SYNC}`, and after each declaration or
  statement in a block, `{(IF(IsDecl()) Decl | Stat) SYNC}`. A `SYNC`
  at the start of an iteration's body never skips, as the body is
  entered only at a token that starts it.
- **`StrayBlock`**: a block where a declaration should be is parsed as
  a block, with "block outside a function" (reported at `la` by a new
  `Error`). Its `{` is in the top-level sync set; without it, an error
  in a function's declarator that lost the body's `{` gave an error at
  each name in the body.
- **No `WEAK`**: measured, `WEAK ";"` gained nothing, as the sync sets
  in a block take in nearly every token, and `WEAK ","` reported a
  comma missing where a `;` or `)` was.
- **Measured** with a scratch script, on a 70-line C file and
  `types.c`: 2,120 inputs with one token deleted, doubled or replaced,
  and 263 with two errors in different declarations, each reported
  alone. The second error was found in 263 of the 263 (159 before);
  the single errors gave 3,468 messages (2,167 before, when the parse
  often stopped at the first). SYNC alone gave 4,785, SYNC and `WEAK
  ";"` 4,338. No input made the parser loop or trap.
- **Tests**: `examples/c/recover.c`, with ten errors, each reported.
  The `bad*.c` files and `types.c` give what they gave.
- **Documentation**: User Manual §14.5, "Error recovery", linked from
  chapter 6.

### Enhancement E15: Error recovery for the Java and Oberon-2 grammars

Done. As `examples/c` did before E14, `examples/java` and
`examples/oberon2` had no `SYNC` or `WEAK`, and stopped at the first
token the parser could not fit: Java at the `2` of `int c = 1 2;`,
Oberon-2 at an error in its `IMPORT` list, or at `j := 3 4;`.
Decided (2026-12-15), measured as E14 was:

- **Oberon-2**: a `SYNC` after each declaration in a `CONST`, `TYPE`
  or `VAR` section, after each section or procedure, and after each
  statement, `Statement SYNC { ";" Statement SYNC }`; and, not in an
  iteration, before a module's or a procedure's `DeclSeq`, so that an
  error in the `IMPORT` list or a procedure's heading does not lose
  what follows. That last gained the most after the statements: the
  second of two errors was found in 290 of 328 pairs (122 before; 241
  without the two). Messages from 2,784 single errors: 3,750 (2,776
  before). Most pairs still missed have an `END` too many or too few.
- **Java**: a `SYNC` after each top-level declaration, each member of
  a class or interface, and each block statement. With those alone
  the messages tripled (9,910 against 3,244), as after an error in a
  class's heading or an early `}` the members were at the top level,
  each an error. So `TypeDeclaration` now parses a member there as in
  a class, and `Stray` reports the first of them, until the next class
  or interface; a `}` there is reported. A top-level class's modifiers
  are now `Modifier`s, so `native class` is a modifier error, not a
  syntax error. Second error found in 225 of 231 pairs (140 before);
  6,501 messages.
- **No `WEAK`**: as in E14, `WEAK ";"` between Oberon-2 statements
  changed nothing: with the `;` missing, the `SYNC` after the
  statement comes first, and skips to the next `;`.
- **Measured** with a scratch script, on `Plain.Mod`, `Own.Mod` and a
  70-line module, and on `Shapes.java` and a 70-line Java file. No
  input made either parser loop or trap. The existing outputs, and the
  parse of pococo's and poc's sources, are unchanged.
- **Tests**: `examples/java/recover.java` (twelve errors) and
  `examples/oberon2/Recover.Mod` (thirteen), each error reported.
- **Documentation**: User Manual §12.6 and §15.5.

### Enhancement E16: Robustness: pococo on damaged and outsized grammars

Done. pococo was run, with a time and memory limit, on grammars no
test had given it (2026-12-15), with scratch scripts:

- **Damaged grammars**: each of the repo's 78 grammars (`src`,
  `oberon-text`, `examples`, `tests`, `tests/testsuite`) with a token
  deleted, doubled, replaced, swapped or inserted, a byte inserted, or
  the text cut short: 31,200 grammars with one change, and 19,500 with
  two to eight. None trapped, hung, or ended without a message and
  status 0 or 1.
- **Against Coco/R for C#**: 3,450 damaged copies of the test suite's
  grammars, given to both. Where only one found an error, it was one
  of the known differences: a section given twice (pococo warns, C#
  stops), text before `COMPILER` (C# skips it), `'ab'` (pococo reads
  `"ab"`, with a warning, RM §8.4.4) and a character above 255 under
  byte input (RM §8.4.5). No missing message was found.
- **Outsized grammars**: 47 grammars at or past a size: identifiers,
  strings and actions of 100,000 characters, 5,000 to 33,000 tokens,
  productions, classes, alternatives or nested brackets, 2,000,000
  lines, 20,000 nested comments, an unclosed one, and binary input.
  Two trapped, and a count past 32767 of any kind trapped: B7.
- **Not changed**: a range such as `CHR(200) .. CHR(10)` is an empty
  set, without a message, as in C#. 33,000 tokens take 49 seconds, and
  33,000 productions 19 (E17 looks at speed).

### Enhancement E17: Speed of pococo and of the parsers it generates

Done. The generated parsers were timed on large inputs, and pococo on
the outsized grammars of E16, both profiled with `perf` (2026-12-15):

- **The parsers**: the examples' C parser on `types.c` 4,000 times
  over (6.3 MB), the Java parser on `Shapes.java` 3,000 times over
  (6.5 MB), and the Oberon-2 parser on pococo's and poc's sources (30
  modules, 1.2 MB), the best of three runs. Java and Oberon-2 read 50
  to 55 MB/s under `-O2` and 37 to 68 under `-OC`; the scanner and
  parser frames have no hot spot. C read 1.3 MB/s: 96% of its time
  was in `IsTypeName`, which searched the outermost scope's list of
  76,000 names. Each scope is now a hash table of 128 chains, and C
  reads 34 MB/s (User Manual §14.1).
- **pococo**: `Tab.FindSym`, `FindLiteral` and `NewLiteral` searched
  lists of all the symbols and literals, and `DFA.DeleteRedundantStates`
  compared each final state with every later one. The symbols and
  literals are now also in hash tables of 4,096 chains, and the final
  states are merged in one pass with one, which leaves the generated
  code the same. 33,000 tokens took 49 seconds and take 7.7.
- **Not changed**: `AllNtToTerm` and `CompFollowSets` repeat over all
  the nonterminals, as C#'s do, so 33,000 productions take 12 seconds
  and 33,000 with two alternatives each 20. The repo's grammars each
  take under 10 milliseconds. (E19 later made both linear.)

Repeated with call graphs (2026-12-15): the Java parser reads 6.7 MB
in 0.12 seconds and the C parser 6.3 MB in 0.20, as before, but
allocation and collection take 58% and 66% of their time, mostly in
poc's `TakeFromFreeList`. Each token costs two allocations, its
`Token` and its `val` (`Scanner.FRM`). An experiment that shared one
`val` among all tokens was at most 20% faster, and breaks semantic
actions that keep `t.val`; sharing it only for keywords and operators
would gain perhaps half that and still change what `t.val` is. Not
changed: parsing at 35 to 55 MB/s is seldom the bottleneck, and the
rest is poc's allocator.

### Enhancement E18: poc's messages about the grammar's code: -lines and -map

Done. C#'s `-lines` writes `#line` directives, which Oberon does not
have, so poc's messages about an action named the parser's line (RM
§9.1.5 said it was not carried over).

- **`-lines`**: `ParserGen.CopySourcePart` writes
  `(*@grammar:line:col*)` before each piece of the grammar's code it
  copies and `(*@*)` after it, with the grammar's name as pococo was
  given it. `Tab.lines` holds the option, and `Coco.CompileLines` takes
  it, with `Coco.Compile` as it was. Without it the parser is as
  before. Every grammar in the repo, Coco.ATG too, compiles with it.
- **`pococo -map`**: the new module `CocoMap` reads messages on
  standard input and writes each whose `file:line:col:` is in a
  marked piece with the place in the grammar: the column counted from
  the grammar's on the piece's first line, and on the lines after with
  the grammar line's leading blanks for the parser's indent. Other
  messages are written as they came. `-map` with anything else is the
  usage error `-map takes nothing else`.
- **Docs and test**: RM §2.7, §7 and §8.1.10, the man page, and User
  Manual §4.6; `make test` compiles a copy of Calc.ATG with three
  mistakes in its actions and checks the mapped messages
  (`tests/expected-lines.txt`), and that without `-lines` they come
  through unchanged.

### Enhancement E19: Linear-time follow sets and derivability

Done. E17 left `AllNtToTerm` and `CompFollowSets` repeating over all
the nonterminals until nothing changed, as C#'s do; on large grammars
that is quadratic or worse. Both now run in time linear in the
grammar, and their results, traces and messages are unchanged.

- **`CompFollowSets`**: `CompFollow` records each "the follow set of
  A includes that of B" as an edge B → A of a graph on the
  nonterminals (`NtGraph`), instead of in each symbol's `nts` set
  for `Complete` to close by repeated passes. `CloseFollow` finds the
  graph's strongly connected components with an iterative Tarjan
  search; every member of a component gets the union of the
  component's follow sets and those of the components it reaches.
  The `nts` sets are cleared at the end, as C# leaves them.
- **`AllNtToTerm`**: a worklist. `AddUses` records which nonterminals
  each nonterminal's productions use; when a nonterminal is found to
  derive a terminal string, only the unmarked ones that use it are
  tried again. The error messages come out in the same order.
- **Checks**: the old and new builds' traces (`-trace FS`, which
  shows the follow sets) and generated modules are identical for the
  49 grammars in the repo and for 600 generated grammars, random
  ones and ones where some nonterminals derive nothing (121 of them
  with "cannot be derived" errors), and for large chains, cycles and
  two-alternative grammars.
- **Timings**: two alternatives per production, 4,000 productions:
  38 seconds before, 0.18 after; 33,000: 12 seconds, about 90% of
  it in poc's garbage collector. A chain of 8,000 productions: 0.52
  seconds before, 0.26 after.
- **Not changed**: `MakeAlternative` walks to the end of the
  alternatives already built for each one it adds, as C#'s does, so
  one production of n alternatives takes time in n²: 2,000 take 30
  seconds. The repo's grammars are unaffected. (E20 later fixed it.)

### Enhancement E20: Productions with many alternatives

Done. E19 left a production of n alternatives (`A = B | C | ...`)
taking time in n²: 2,000 alternatives took 28 seconds. Two places
caused it, and both are linear now; the results, traces and messages
are unchanged.

- **`MakeAlternative`** walked down the alternatives built so far, and
  along the graph's list of open ends, for each one it added, as C#'s
  does. The graph now remembers where each walk stopped (`lastAlt`,
  `lastEnd`), and the next one resumes there while the graph's ends
  are still the same nodes. `Finish` forgets `lastEnd`, since it cuts
  that list.
- **`First0`** recursed on each alternative's alt node and asked
  `DelNode` of each, and `DelNode` of an alt node looks at every
  alternative below it. The new `FirstAlts` computes `DelNode` of all
  the alt nodes in one pass from the bottom, then visits the same
  nodes First0 did, so the first set is the same.
- **Checks**: the old and new builds' traces (`-trace AFGSX`) and
  generated modules are identical for the 49 grammars in the repo, for
  400 random grammars with nested and empty alternatives, options and
  iterations (365 generating a parser, 333 with LL(1) warnings), and
  for productions of 500 and 1,000 alternatives.
- **Timings**: 1,000 alternatives, 3.3 seconds before and 0.22 after;
  2,000, 28 seconds before and 1.5 after.
- **Not changed**: what remains at 2,000 is in the follow sets, which
  E21 fixed. (This note first blamed the scanner, from a profile
  without call graphs; E21 found the same 2,000 alternatives written
  as tokens take 0.08 seconds.)

### Enhancement E21: First sets computed once per node

Done. After E20, a production of 2,000 alternatives that are
nonterminals (`A = { B1 | B2 | ... }` with each `Bi = ti .`) still
took 1.3 seconds and 4,000 took 8.6. `CompFollow` asks for the first
set of what follows each nonterminal, and here all 2,000 nonterminals
are followed by the same iteration node, whose first set takes in all
2,000 alternatives, so it was computed 2,000 times.

- **The cache**: once `CompSymbolSets` has computed the deletable
  symbols, the first sets and the ANY sets, nothing `First` depends
  on changes, so `First` keeps its result for each node (`firstOf`)
  and returns a copy, since its callers change the sets they get.
  This serves the follow and SYNC sets, the LL(1) checks and the
  parser generator.
- **Checks**: the old and new builds' traces (`-trace AFGIJSX`, which
  shows every call of `First` and its result) and generated modules
  are identical for the 49 grammars in the repo, 400 random grammars
  with nested and empty alternatives, options, iterations, ANY and
  SYNC (376 generating a parser), and the 2,000 alternatives above.
- **Timings**: 2,000 alternatives, 1.34 seconds before and 0.12 after;
  4,000, 8.6 seconds before and 0.33 after. 4,000 tokens with no
  productions to speak of take under half a second in either build.

### Enhancement E22: Consistent names in the docs

Done. The project is poCoco/R, its command is `pococo`, and its
directory, repository and tarballs are `pococo-r`. The README, both
manuals, the man page, `tools/README.md` and `AGENTS.md` now say so
consistently: poCoco/R in prose about the project or the tool as a
whole, `pococo` in code font for the command where it is typed, run
or installed. Identifiers (`POCOCO_FRAMES`, `PococoConfig`) and quoted
messages (`pococo: unknown option`) keep their spelling. `AGENTS.md`
has the rule under "Names". The program's banner and the comments in
the sources are unchanged, and so is this plan, which is a record.

### Enhancement E23: Release tags vX.Y.Z

Done. Releases are tagged `vX.Y.Z`, as poc's are, so a version says
whether it only fixes (Z) or adds features (Y); the next is v1.1.0,
since E18 added `-lines` and `-map`. `AGENTS.md` gives the rule under
"Releases": a signed tag with the message "poCoco/R X.Y.Z", and a
GitHub release of that title with `pococo-r-X.Y.Z.tar.gz` and its
`.asc`. The tag `v1.0` stays as it is, since it is signed and its
tarball and signature are named for 1.0; its GitHub release, titled
"pococo 1.0", was retitled "poCoco/R 1.0" (E22) (2026-12-15).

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

### Bug B3: A CONTEXT token's length includes its context

Fixed. For `number = digit {digit} CONTEXT("..")`, the scanner backed up
to the end of the number but left `len` (`nextLen`) counting the
`..`, so `GetName` on `1..2` gave `1..`. The original V2.2 does the
same. As C# subtracts the appendix (`tlen -= apx`), CRA's code for a
final context state now emits `DEC(nextLen, apx)`. Found while testing
D3.2; `examples/context` tests it.

### Bug B4: pococo stops when it cannot write a module

Fixed. With `-o` naming a directory that does not exist, pococo
stopped with status 99 and poc's runtime message "-- file not
created", instead of reporting "cannot write" for each module as
Tab's `WriteOutputs` and `WriteTrace` mean to. poc's `Files.New` makes
nothing on disk, and returns a file even when none can be made; the
runtime halts when the file is first written to. `CRF.Store` now makes
the file first with `Platform.New`, and gives `ok = FALSE` if it
cannot. Found by D9.2; `expected-cmdline.txt` tests it.

### Bug B5: Traces pad names by bytes

Fixed. The traces hold names in UTF-8, and Tab's `WriteName`,
`WriteLeft` and `PrintSet` counted their bytes, so a name with a
character above `7FX`, as `"été"`, took fewer columns than it should,
and the columns after it did not line up; `WriteName` could also cut
a name in the middle of a character. They now count characters, as
C# does, through Tab's `Width`, and `WriteName` cuts after a whole
character. Found by E9.2 (`tests/latin1.ATG`); `tests/widths.ATG`
tests it.


### Bug B6: The recovery example's SYNC never skips

Fixed. `examples/recovery/Prog.ATG` had `{ SYNC Stat } "end"`, and
User Manual chapter 6 said the `SYNC` skipped to `print` after
`invalid Term`. But a `SYNC` at the start of an iteration's body never
skips: its set is what can start the body (and `EOF`), and the parser
enters the body only at such a token. Built without the `SYNC`, the
example gave the same output; its `WEAK ";"` did all the recovering.
The `SYNC` is now at the end of the body, `{ Stat SYNC }`, where it
skips to a statement's start, `end` or `EOF`; the output is the same,
and without the `WEAK`s it is the same too. Chapter 6 says what each
does, and it and RM §3.14 say where to put a `SYNC` in an iteration.
Found by E14.

### Bug B7: More than 32767 nodes, states or symbols trap under -O2

Fixed. Built under `-O2`, where `INTEGER` has 16 bits, pococo kept
the numbers and counts of symbols, graph nodes, character classes and
DFA states, and the parser generator's error numbers and condition
sets, in `INTEGER`s. A grammar with more than 32767 of any of them
trapped: "index out of range", or, for a token string of 32767
characters, "Too many, or zero or negative number of, elements in
dynamic array". Under `-OC` all of them were fine. They are now
`LONGINT`s, with the loops over them and the cross reference's count
of lines. `make test` generates a grammar with a 33,000-character
token and 33,000 nodes. RM §9.2 now says the generated scanner and
parser still keep token kinds, states and error numbers in
`INTEGER`s, so a grammar past 32767 of them needs `-OC` for its
parser. Found by E16.
