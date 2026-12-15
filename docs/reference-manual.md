# poCoco/R Reference Manual

poCoco/R is Coco/R, the compiler generator by Hanspeter Mössenböck, in
Oberon-2, built with poc, the Peaseblossom Oberon-2 compiler, and
generating Oberon-2 for poc. This manual documents it completely: the
command line, the grammar notation, the scanner and parser it
generates, the frames they are made from, its use as a library, every
message it gives, and how it differs from Coco/R for C# and from
Coco/R V2.2. The [User Manual](user-manual.md) shows how to use it,
by examples.

## Contents

- [1. Introduction](#1-introduction)
  - [1.1 What poCoco/R does](#11-what-pococor-does)
  - [1.2 Conventions](#12-conventions)
  - [1.3 Background and historical reading](#13-background-and-historical-reading)
- [2. Running `pococo`](#2-running-pococo)
  - [2.1 Synopsis](#21-synopsis)
  - [2.2 Options](#22-options)
  - [2.3 Files read and written](#23-files-read-and-written)
  - [2.4 Frame files](#24-frame-files)
  - [2.5 Traces](#25-traces)
  - [2.6 Messages and exit status](#26-messages-and-exit-status)
  - [2.7 The compiler's messages about the grammar's code: -lines and -map](#27-the-compilers-messages-about-the-grammars-code--lines-and--map)
- [3. The grammar notation](#3-the-grammar-notation)
  - [3.1 Lexical elements](#31-lexical-elements)
  - [3.2 The structure of a grammar](#32-the-structure-of-a-grammar)
  - [3.3 The parser's Oberon: IMPORT, declarations, GLOBAL, FIELDS](#33-the-parsers-oberon-import-declarations-global-fields)
  - [3.4 IGNORECASE](#34-ignorecase)
  - [3.5 CHARACTERS: character sets](#35-characters-character-sets)
  - [3.6 TOKENS](#36-tokens)
  - [3.7 PRAGMAS](#37-pragmas)
  - [3.8 COMMENTS](#38-comments)
  - [3.9 IGNORE](#39-ignore)
  - [3.10 PRODUCTIONS](#310-productions)
  - [3.11 Attributes](#311-attributes)
  - [3.12 Semantic actions](#312-semantic-actions)
  - [3.13 ANY](#313-any)
  - [3.14 Error recovery: SYNC and WEAK](#314-error-recovery-sync-and-weak)
  - [3.15 Resolvers](#315-resolvers)
  - [3.16 LL(1) and the grammar checks](#316-ll1-and-the-grammar-checks)
  - [3.17 Options and trace switches](#317-options-and-trace-switches)
  - [3.18 Unicode: what the grammar and the scanner read](#318-unicode-what-the-grammar-and-the-scanner-read)
  - [3.19 V2.2's notation](#319-v22s-notation)
  - [3.20 The grammar of grammars](#320-the-grammar-of-grammars)
- [4. The generated scanner](#4-the-generated-scanner)
  - [4.1 The module](#41-the-module)
  - [4.2 Constants and types](#42-constants-and-types)
  - [4.3 Procedures](#43-procedures)
  - [4.4 Line ends, longest match, comments](#44-line-ends-longest-match-comments)
  - [4.5 Scanners that read code points](#45-scanners-that-read-code-points)
- [5. The generated parser](#5-the-generated-parser)
  - [5.1 The module](#51-the-module)
  - [5.2 Constants, types and procedures](#52-constants-types-and-procedures)
  - [5.3 Inside Parse: what actions can use](#53-inside-parse-what-actions-can-use)
  - [5.4 Syntax errors](#54-syntax-errors)
  - [5.5 A main program](#55-a-main-program)
  - [5.6 Several scanners and parsers at once](#56-several-scanners-and-parsers-at-once)
- [6. Frames](#6-frames)
  - [6.1 Frame files](#61-frame-files)
  - [6.2 Scanner.FRM's markers](#62-scannerfrms-markers)
  - [6.3 Parser.FRM's markers](#63-parserfrms-markers)
- [7. poCoco/R as a library: Coco.Compile](#7-pococor-as-a-library-cococompile)
- [8. Messages](#8-messages)
  - [8.1 The command line](#81-the-command-line)
  - [8.2 The grammar analysis](#82-the-grammar-analysis)
  - [8.3 The scanner generator](#83-the-scanner-generator)
  - [8.4 The notation and declarations](#84-the-notation-and-declarations)
  - [8.5 Coco's own parser's syntax errors](#85-cocos-own-parsers-syntax-errors)
- [9. Differences](#9-differences)
  - [9.1 From Coco/R for C#](#91-from-cocor-for-c)
  - [9.2 From Coco/R V2.2](#92-from-cocor-v22)

## 1. Introduction

### 1.1 What poCoco/R does

poCoco/R reads an attributed grammar, a file conventionally named
`X.ATG`, that describes a language: its characters, its tokens, and
its syntax as productions in extended BNF, with Oberon code
(attributes and semantic actions) that says what to do with what is
recognized. From it poCoco/R generates two Oberon-2 modules:

- the scanner, `XS` in `XS.Mod`, which reads the input and splits it
  into tokens, using a deterministic finite automaton;
- the parser, `XP` in `XP.Mod`, a recursive descent parser, which
  reads the tokens, checks that they follow the syntax, runs the
  actions, and reports errors and recovers from them.

`X` is the name after `COMPILER` in the grammar; `$module` and
`-module` choose other names (§2.2). The grammar must be LL(1), or be
made so with resolvers (§3.15); poCoco/R checks it and reports what is
wrong (§8).

### 1.2 Conventions

- In the notation's own syntax (§3.20), `{x}` means zero or more `x`,
  `[x]` an optional `x`, `|` separates alternatives, and literals are
  quoted.
- A message is shown as poCoco/R writes it. `file:line:col: (pos N)` is
  its position: the line and column from 1, and `N`, the byte offset
  in the file, from 0.
- "C#" means Coco/R for C#, the version poCoco/R follows; "V2.2" means
  Coco/R V2.2, the ETH Oberon version poCoco/R began as.
- PLAN.md, in the sources, records every decision and its reason; its
  IDs (D4.3, E6, ...) are cited where they help.

### 1.3 Background and historical reading

- Coco/R for C#'s User Manual, `UserManual.pdf`, on Coco/R's home page
  <https://ssw.jku.at/Research/Projects/Coco/>, describes the notation
  poCoco/R follows, for C#. Its theory of LL(1) grammars, error recovery
  and resolvers holds here too; §9 says what differs.
- `oberon-text/Coco.Tool`, in the sources, in Oberon V4 Text format,
  is V2.2's guide to its notation, written for the Oberon system.

## 2. Running `pococo`

### 2.1 Synopsis

```
pococo [-x] [-s] [-trace letters] [-frames dir] [-o dir] [-module prefix]
       [-input bytes|utf8|detect] [-encoding latin1|utf8] [-lines] grammar.ATG
pococo -map
```

poCoco/R reads one grammar, checks it, and, if it has no errors, writes
the scanner and the parser. It writes the banner

```
Coco/R - Compiler-Compiler (Oberon, after the C# version)
```

and the progress line, the grammar's name followed by what was done,
to standard output:

```
Calc.ATG checking +parser +scanner generated
```

Errors and warnings go to standard error (§2.6), and so does the last
line, `N errors detected`, or `1 error detected`.

`pococo -map`, with no grammar, maps a compiler's messages about the
code `-lines` marked to the grammar (§2.7).

### 2.2 Options

- `-o dir` writes the generated modules, and the trace file, to `dir`.
  Default: the grammar's directory.
- `-frames dir` looks for the frame files in `dir` first (§2.4).
- `-module prefix` names the generated modules `prefixScanner` and
  `prefixParser`, in `prefixScanner.Mod` and `prefixParser.Mod`, in
  place of `XS` and `XP`. It overrides the grammar's `$module`
  (§3.17.2), with the warning `-module overrides $module`. The prefix
  must be an Oberon identifier.
- `-input bytes|utf8|detect` says what the generated scanner reads
  (§3.18). It overrides the grammar's `$input`, with the warning
  `-input overrides $input`.
- `-encoding latin1|utf8` says how poCoco/R reads the grammar. Without
  it, a grammar that starts with a UTF-8 byte order mark is read as
  UTF-8, and any other as Latin-1, as C#'s Coco reads one.
- `-trace letters` switches on traces (§2.5). The letters are `A`,
  `F`, `G`, `I`, `J`, `P`, `S`, `X` and the digits `0` to `9`, in
  either case; any other is an error.
- `-x` is `-trace X`, the cross reference, and `-s` is `-trace F`, the
  first and follow sets. Such letters may be combined in one argument:
  `-xs`.
- `-lines` marks the grammar's code that poCoco/R copies into the
  parser with where it came from in the grammar, for `-map` (§2.7).
- `-map`, given nothing else, reads a compiler's messages on standard
  input and writes them to standard output, mapped to the grammar
  (§2.7).
- `-h`, `-help` and `--help` write the usage lines to standard output.

A command-line error writes `pococo:`, the error, and the usage lines
to standard error, and exits with status 2 (§8.1).

### 2.3 Files read and written

- The grammar, `X.ATG` (any name will do).
- The frames, `Scanner.FRM` and `Parser.FRM`, and `Copyright.frame` if
  there is one (§2.4, §6).
- The scanner `XS.Mod` and the parser `XP.Mod` (or `prefixScanner.Mod`
  and `prefixParser.Mod`), in the output directory. A module already
  there is first renamed to `XS.Mod.old` (`XP.Mod.old`), replacing an
  older `.old`. poCoco/R writes the modules only at the end, and only if
  there were no errors, so a failed run leaves the old ones as they
  were.
- A grammar whose tokens have no structure (a `TOKENS` entry with no
  `=`, §3.6) gets no scanner: poCoco/R writes only the parser, and the
  scanner module, with the interface of §4, is the user's to write.
- The trace file (§2.5).

### 2.4 Frame files

The generated modules are copied from the frames, `Scanner.FRM` and
`Parser.FRM`, with the grammar's parts put in at the frames' markers
(§6). poCoco/R comes with them, in `frames/` in the sources, and `make
install` installs them in `share/pococo/frames` under its `PREFIX`.

Each frame file is looked for on its own, in this order, and the first
found is used:

1. the `-frames` directory, if given;
2. the grammar's directory;
3. the installed frames: the directory `$POCOCO_FRAMES` names, if that
   is set (set but empty: none), else the one poCoco/R was built with.

A frame found in none of them is an error, which names every directory
looked in (§8.2.10).

`Copyright.frame`, looked for the same way, is optional. If found, it
is copied, whole, to the top of both modules: a comment naming the
generated code's license, say.

### 2.5 Traces

Traces show what poCoco/R computed from the grammar. They are switched
on with `-trace`, `-x` or `-s`, or in the grammar with a `$` pragma
(§3.17.4), and written to a trace file in the output directory, named
after the grammar, `XTrace.txt`, or `prefixTrace.txt` with `-module`
(or `trace.txt` if the grammar breaks off before its name). poCoco/R
then says `trace output is in path` on standard output. A run with no
traces writes no trace file, and leaves one from an earlier run alone.

| Letter | Digit | Shows |
|--------|-------|-------|
| `A` | 0 | the automaton: the scanner's states and their transitions |
| `F` | 1 | the first and follow sets of each nonterminal |
| `G` | 2 | the syntax graph: every node of the productions |
| `I` | 3 | the computation of the first sets, step by step |
| `J` | 4 | the sets of the `ANY`s and `SYNC`s |
|     | 5 | (V2.2's) leaves the productions' forward declarations out of the parser |
| `S` | 6 | the symbol table: terminals, pragmas, nonterminals and their numbers |
| `X` | 7 | the cross reference: where each symbol is declared and used |
| `P` | 8 | statistics: the numbers of symbols, nodes, sets and states |

The traces are written in this order: the syntax graph, after the
grammar is read; the first-set computation, the first and follow sets
and the ANY and SYNC sets, while the sets are computed; the cross
reference; the automaton, after the scanner is written; the
statistics; and the symbol table last.

### 2.6 Messages and exit status

An error or warning in the grammar is written to standard error as

```
file:line:col: (pos N) message
file:line:col: (pos N) warning: message
```

where `N` is the byte offset in the file, from 0. A message with no
position, such as `cannot read X`, is written alone. Warnings do not
count as errors and do not stop the modules being written. §8 lists
every message.

The exit status is

- 0: the modules were written (there may have been warnings);
- 1: the grammar had errors, a frame file is missing or incomplete, or
  a module could not be written; no module was written;
- 2: the command line was wrong.

### 2.7 The compiler's messages about the grammar's code: -lines and -map

The parser holds the grammar's Oberon: its `IMPORT` list,
declarations, `GLOBAL` and `FIELDS` sections, attributes, actions and
resolvers. poc's messages about that code name the parser's lines.
`-lines` marks each piece of it with the place in the grammar it came
from, in comments: `(*@grammar:line:col*)` before it, with the
grammar's name as poCoco/R was given it, and `(*@*)` after it, as in

```oberon
      (*@Calc.ATG:21:30*)Out.Int(v, 0); Out.Ln; INC(p.results) (*@*);
```

`pococo -map` reads messages that start `file:line:col:`, as poc's do,
and writes each whose place is inside such a piece with the place in
the grammar in its stead. On the piece's first line, the column counts
from the grammar's; on the lines after, the blanks that start the line
in the grammar stand in for the parser's indent. Any other message is
written as it came. It opens the files as the messages and comments
name them, so it is run in the directory where poc and `pococo` were.
For the calculator of `examples/calc` with three mistakes in its
actions,

```
pococo -lines Calc.ATG
poc -o calcmain CalcMain.Mod 2>&1 | pococo -map
```

gives

<!-- file: tests/expected-lines.txt -->
```
Calc.ATG:21:58: error: undeclared field or type-bound procedure: resultz
Calc.ATG:30:37: error: undeclared identifier: maxNumbr
Calc.ATG:30:83: error: undeclared identifier: w
3 error(s) in imported module CalcP
```

where poc alone gives `CalcP.Mod:164:54:`, `CalcP.Mod:204:14:` and
`CalcP.Mod:204:60:`. The comments shift the code after them on their
line to the right, so poc's own columns there differ from those of a
parser made without `-lines`, which is as it was.

## 3. The grammar notation

### 3.1 Lexical elements

A grammar is a sequence of these:

- **Identifiers**: a letter, then letters and digits, where `_` is a
  letter: `ident`, `Expr`, `white_space`. Case matters. Identifiers
  name character sets, tokens, pragmas and nonterminals; since a
  token's name becomes `nameSym` and a nonterminal's a procedure
  (§5), they must also make Oberon names that clash with nothing.
- **Numbers**: decimal digits, used in `CHR(n)`.
- **Strings**: `"..."`, a string of characters, on one line.
- **Characters**: `'x'`, one character.
- **Keywords**: `ANY CASE CHARACTERS CHR COMMENTS COMPILER CONTEXT END
  FIELDS FROM GLOBAL IF IGNORE IGNORECASE IMPORT NESTED PRAGMAS
  PRODUCTIONS SYNC TO TOKENS WEAK`, which cannot be identifiers.
- **Comments**: `(* ... *)`, which nest, as in Oberon.
- **Pragmas**: `$` options and trace switches (§3.17).
- Blanks, tabs and line ends separate the others. A line may end in
  LF, CR LF or CR.

Strings and characters take these escapes:

| Escape | Character |
|--------|-----------|
| `\\` | backslash |
| `\'` | quote `'` |
| `\"` | double quote `"` |
| `\r` | carriage return, U+000D |
| `\n` | line feed, U+000A |
| `\t` | tab, U+0009 |
| `\0` | U+0000 |
| `\a` | alert, U+0007 |
| `\b` | backspace, U+0008 |
| `\f` | form feed, U+000C |
| `\v` | vertical tab, U+000B |
| `\uXXXX`, `\xXXXX` | the character U+XXXX: exactly four hex digits |

A character may also be written `CHR(n)`, `n` in decimal: `CHR(9)` is
a tab. That is the only way to write a character above U+FFFF other
than writing it as itself in a UTF-8 grammar. Characters go up to
U+10FFFF; a surrogate, U+D800 to U+DFFF, is not a character.

### 3.2 The structure of a grammar

```
COMPILER X
  [IMPORT ... ;]           the parser's imports
  declarations             Oberon, copied into Parse
  [GLOBAL ...]             Oberon, copied to the parser's module level
  [FIELDS ...]             fields of the Parser record
  [IGNORECASE]
  CHARACTERS ...           the scanner's sections, in this order
  TOKENS ...
  PRAGMAS ...
  COMMENTS ...
  IGNORE ...
PRODUCTIONS
  X = ... .
  ...
END X.
```

`X`, the grammar's name, is also its start symbol: a production must
define it, and the name after `END` must be the same. Nothing but
blanks and comments may follow `END X.`

### 3.3 The parser's Oberon: IMPORT, declarations, GLOBAL, FIELDS

The text between `COMPILER X` and the scanner's sections is Oberon:

- **`IMPORT` list `;`**: modules the parser imports. They are added
  after the scanner module in the parser's `IMPORT`: `IMPORT Out;`
  gives `IMPORT XS, Out;`.
- **Declarations**: constants, types, variables and procedures, which
  are copied into the parser's `Parse` procedure, after its own error
  procedures and before the productions. They are local to one parse:
  each call of `Parse` has its own variables. The actions, the
  resolvers and the pragmas' actions can use them, and they can use
  what the actions use (§5.3).
- **`GLOBAL`**: declarations copied to the parser module's level,
  before the `Parser` type: what must be at module level, such as
  exported types and procedures, or types the `FIELDS` use.
- **`FIELDS`**: fields added to the `Parser` record. They hold what a
  program that runs the parser reads afterwards, its results; an
  action sets them through `p`, the parser.

```
COMPILER Calc
IMPORT Out;
GLOBAL
  CONST maxNumber = 1000000;
FIELDS
  results*: LONGINT;  (* the values printed *)
```

`GLOBAL` and `FIELDS` may come in either order, each at most once.
None of these is checked by poCoco/R: the Oberon compiler checks them in
the generated parser.

### 3.4 IGNORECASE

`IGNORECASE`, after `GLOBAL` and `FIELDS` and before the scanner's
sections, makes the generated scanner ignore case: in tokens, in
literals and in character sets. The scanner lowers each character
before it matches it, but a token's `val` is the text as written. A
scanner that reads bytes lowers `A` to `Z`; one that reads code points
(§3.18) lowers every letter pounicode's `Unicode.ToLower` lowers.

### 3.5 CHARACTERS: character sets

```
CHARACTERS
  letter = 'A' .. 'Z' + 'a' .. 'z' + '_'.
  digit  = "0123456789".
  cr     = '\r'.
  lf     = CHR(10).
  noQuote = ANY - '"' - '\n'.
```

Each declaration names a set of characters, `name = Set .`, built
from these, joined with `+` (union) and `-` (difference), left to
right:

- the name of a set declared before;
- a string, the set of its characters: `"0123456789"`;
- a character, `'x'` or `CHR(n)`, or a range `'a' .. 'z'`, from one
  character to another;
- `ANY`, every character (U+0000 to U+10FFFF).

A set must not be empty. Sets are used only in `TOKENS`, `PRAGMAS`,
`COMMENTS` and `IGNORE`, never in productions.

### 3.6 TOKENS

```
TOKENS
  ident  = letter {letter | digit}.
  number = digit {digit} | "0x" hexDigit {hexDigit}.
  while  = "while".
  float  = digit {digit} "." digit {digit}.
  int    = digit {digit} CONTEXT (".." ).
```

A token declaration is `name = TokenExpr .`, where the token
expression is a regular expression over:

- character set names (§3.5), each meaning one character of the set;
- strings and characters, meaning themselves;
- `( ... )` grouping, `[ ... ]` an option, `{ ... }` zero or more
  times, and `|` alternatives.

`CONTEXT ( TokenExpr )` at the end of an alternative makes the token
match only when that text follows it, which is not part of the token:
the scanner reads ahead, then goes back.

- A token declared as a single string, `while = "while".`, is a
  **literal** with a name. A literal may instead be written in a
  production, unnamed: `"while"`. Each string is one token, however
  it is written and wherever: a literal declared with a name may be
  used by name or as its string, and `"a"`, `'a'` and `"\x0061"` are
  one token. The traces and messages show a literal as the grammar
  first spells it.
- A literal that matches another token's structure, as `"while"`
  matches `ident`, is recognized as that token and then checked
  against the literals, as keywords are.
- A token is the longest text that matches: the scanner reads as far
  as some token can go, then goes back to the end of the longest one
  it saw.
- `name` alone, with no `=`, declares a token that the user's own
  scanner recognizes: poCoco/R then generates no scanner, and every
  literal a production uses must be declared (§2.3).
- A token must not be able to be empty, and two tokens must not match
  the same text (§8.3).

### 3.7 PRAGMAS

```
PRAGMAS
  option = "$" letter {letter}.  (. HandleOption(la.val^) .)
```

A pragma is a token declared like any other, with an optional action,
that may occur anywhere in the input: the parser does not see it, but
runs its action when the scanner finds it. In the action, `la` is the
pragma's token. Pragmas cannot be used in productions. Their kinds are
above `maxT` (§4.2).

### 3.8 COMMENTS

```
COMMENTS FROM "(*" TO "*)" NESTED
COMMENTS FROM "--" TO '\n'
```

A comment starts with the `FROM` text and ends with the `TO` text; with
`NESTED`, comments inside it must be closed too. Each delimiter is one
or two characters, a string or character or a character set holding
one character, with no structure. Several kinds of comment may be
declared. The scanner skips comments, counting their lines, and
reports `comment not closed` at the start of one the end of the input
cuts off.

### 3.9 IGNORE

```
IGNORE '\t' + '\r' + '\n'
```

`IGNORE Set` names characters the scanner skips between tokens, besides
the blank, which it always skips. A line in the input may end in LF,
CR LF or CR. The scanner gives a lone CR as LF, and CR LF as CR then
LF, so a grammar that ignores line ends ignores both: `'\r' + '\n'`; a
grammar with a token for a line end declares it as `'\n'` and ignores
`'\r'`.

### 3.10 PRODUCTIONS

```
PRODUCTIONS
  Expr <VAR v: LONGINT>   (. VAR w: LONGINT; .)
  = Term <v> { "+" Term <w> (. v := v + w .) }.
```

A production is

```
name [Attributes] [SemAction] = Expression .
```

The action before `=` holds the declarations local to the production,
such as `VAR w: LONGINT;`. An expression is built from:

- a token, by its name or its string: `ident`, `"while"`. A string no
  token declares becomes a new literal token;
- a nonterminal, by its name, with attributes if it has them;
- `( ... )` grouping, `[ ... ]` an option, `{ ... }` zero or more
  times, and `|` alternatives;
- an empty alternative, as in `( "a" | )`;
- semantic actions, `(. ... .)` (§3.12);
- `ANY` (§3.13), `SYNC` and `WEAK` (§3.14);
- resolvers, `IF ( ... )` (§3.15).

Each nonterminal has one production, which becomes a procedure of the
parser (§5.3). The productions may come in any order; poCoco/R declares
the procedures forward so they can call each other.

### 3.11 Attributes

Attributes pass values to and from a nonterminal. In the production
they are its formal parameters, written as an Oberon parameter list;
where it is used, its actual parameters:

```
Expr <VAR v: LONGINT> = ... .         (* declaration *)
... Expr <x> ...                       (* use *)
Ident <VAR name: ARRAY OF CHAR> = ... .
```

An output attribute is a `VAR` parameter. A nonterminal declared with
attributes must be used with them, and one declared without them
without. Attributes are written `<...>`, or `<. ... .>` when they hold
a `>`: `Show <. n, n > 9 .>`. A token cannot have attributes; its text
is in `t.val^` after it is recognized (§5.3).

### 3.12 Semantic actions

`(. ... .)` holds Oberon statements, which the parser runs when it
gets there in the production. Actions may stand anywhere in an
expression. They can use the grammar's declarations, the attributes,
the production's local declarations, and what §5.3 lists, `t`, `la`,
`p`, `SemErr` and `Warning`.

Actions, attributes and resolvers are read with the grammar's own
tokens, so strings in them follow the grammar's rules: a backslash
escapes, and `"\"` does not end. Write a backslash as `5CX` in Oberon.
An action not closed, or one with a string cut off by the end of the
line, is reported (§8.4).

### 3.13 ANY

`ANY` in a production stands for any token that cannot come there
otherwise: any token but those that start the other alternatives or
what follows. In

```
Skip = "(" { ANY } ")".
```

`ANY` is any token but `")"`. An `ANY` that can match no token at all
is reported (§8.2.4).

### 3.14 Error recovery: SYNC and WEAK

On a syntax error, the parser reports it and then must get back in
step with the input. poCoco/R's parsers do this as C#'s do:

- **`SYNC`** marks a synchronization point, a place where the parser,
  if the next token cannot come there, reports an error and skips
  tokens until one that can come there or after it, or `EOF`. Put
  them where the language has tokens that are seldom missing and
  easily found again: between statements, or declarations. In an
  iteration, put it at the end of the body, `{ Stat SYNC }`: at the
  start, `{ SYNC Stat }`, it never skips, as the parser enters the
  body only at a token that can start it.
- **`WEAK`** before a token marks it as one that is often missing or
  wrong, such as a separator: `WEAK ";"`. If it is not there, the
  parser reports it and skips tokens until one that can follow it; in
  an iteration, `{ WEAK "," X }`, it goes on with the next `X` if one
  of `X`'s start tokens comes. Only tokens may be weak.

After an error, the next one is reported only when at least two tokens
have been recognized since (`minErrDist`), so one mistake does not
give a burst of messages.

### 3.15 Resolvers

A grammar that is not LL(1), where the next token does not decide
between alternatives, can be parsed with resolvers. `IF ( condition )`
at the start of an alternative, or of the body of an option or an
iteration, makes the parser evaluate the condition, an Oberon
expression, and take that alternative if it is TRUE:

```
Stat = IF (IsAssignment()) ident ":=" Expr
     | ident "(" Args ")".
```

The condition may call procedures from the grammar's declarations and
use `la`, `t` and `scanner`; `scanner.Peek()` returns the tokens after
`la`, one at a time, and `scanner.ResetPeek` starts again after `la`:

```
PROCEDURE IsAssignment(): BOOLEAN;
  VAR x: XS.Token;
BEGIN
  scanner.ResetPeek; x := scanner.Peek();
  RETURN x.val^ = ":="
END IsAssignment;
```

Parentheses in the condition nest, and strings in it may hold `)`.
poCoco/R warns of a resolver where there is no conflict, one placed
after the alternative it competes with, and one not at the start of
an alternative (§8.2.5).

### 3.16 LL(1) and the grammar checks

poCoco/R's parser decides each step by the next token alone, so at every
choice, between alternatives, or whether to enter an option or
iteration, the tokens that can start each way must differ. poCoco/R
checks this and the rest of the grammar after reading it:

- every nonterminal has a production, and the start symbol reaches it;
- every nonterminal can derive a sequence of tokens, and none derives
  itself alone (a circular production);
- the LL(1) condition, with a warning at each conflict: the parser
  then always takes the first way;
- the resolvers' placement;
- the tokens: no token can be empty, and no two match the same text.

Unreachable nonterminals, LL(1) conflicts, deletable nonterminals and
misplaced resolvers are warnings; the rest are errors. §8.2 and §8.3
give each message.

### 3.17 Options and trace switches

Pococo's own pragmas, which may stand anywhere in a grammar.

#### 3.17.1 $checkEOF

`$checkEOF=false` leaves out the generated parser's check that the
input ends after the start symbol. By default (`$checkEOF=true`) it
reports `EOF expected` for text after it.

#### 3.17.2 $module

`$module=prefix` names the generated modules `prefixScanner` and
`prefixParser`, as `-module` does, and `-module` overrides it. The
prefix must be an identifier, or empty, for the default names `XS`
and `XP`.

#### 3.17.3 $input

`$input=bytes|utf8|detect` says what the generated scanner reads
(§3.18); `-input` overrides it. It must come before `CHARACTERS`,
`TOKENS`, `PRAGMAS`, `COMMENTS` and `IGNORE`, since they are read with
it.

#### 3.17.4 Trace switches

`$` followed by trace letters and digits switches on traces, as
`-trace` does (§2.5): `$FX`, or V2.2's `$01`.

An option's value is letters, digits, `-`, `.` and `:`, with no
blanks: `$checkEOF = false` is read as the trace switches `$checkEOF`
followed by `= false`, and gives a warning for its first letter that
is no trace switch. An unknown option, or a value an option does not
take, gives a warning too (§8.4).

### 3.18 Unicode: what the grammar and the scanner read

poCoco/R itself reads a grammar as Latin-1 bytes, or as UTF-8 if it
starts with a byte order mark or `-encoding utf8` is given. Character
sets hold characters up to U+10FFFF either way.

What the generated scanner reads is chosen with `$input` or `-input`:

- `bytes`, the default: each byte is a character, `0X` to `0FFX`
  (Latin-1). Its tokens and literals may use only characters up to
  U+00FF.
- `utf8`: the input is UTF-8, each character a code point up to
  U+10FFFF, and a byte order mark at the start is skipped.
- `detect`: UTF-8 if the input starts with a byte order mark, bytes
  if not, as C#'s scanner does.

A scanner that reads code points imports pounicode's `Utf8` (and
`Unicode` for `IGNORECASE`), so a program using it is compiled with
`poc -library-path ~/.local/lib/poc` or wherever pounicode is. §4.5
gives its interface.

### 3.19 V2.2's notation

poCoco/R still reads grammars written for Coco/R V2.2:

- `CHR(n)` is a character, and may begin or end a range: `CHR(0) ..
  CHR(31)`.
- `'abc'`, a character of more than one character, is the string
  `"abc"`, with the warning `use "..." for a string`.
- `IGNORE CASE` is `IGNORECASE`, with the warning `use IGNORECASE`. It
  must come before the scanner's other sections.
- The scanner's sections may come in any order, and more than once;
  one out of the order of §3.2 gives the warning `X should come before
  Y`, and a second `CHARACTERS`, `TOKENS` or `PRAGMAS` the warning `X
  should be given once`.

V2.2's comments, actions and attributes are those of §3; the generated
modules are not V2.2's (§9.2).

### 3.20 The grammar of grammars

poCoco/R's notation, in itself; `src/Coco.ATG` is its full form.

```
Coco        = "COMPILER" ident
              { "IMPORT" {ANY} ";" | ANY }
              { "GLOBAL" {ANY} | "FIELDS" {ANY} }
              [ "IGNORECASE" ]
              { Declaration }
              "PRODUCTIONS"
              { ident [AttrDecl] [SemText] "=" Expression "." }
              "END" ident ".".
Declaration = "CHARACTERS" { SetDecl }
            | "TOKENS" { TokenDecl }
            | "PRAGMAS" { TokenDecl }
            | "COMMENTS" "FROM" TokenExpr "TO" TokenExpr [ "NESTED" ]
            | "IGNORE" ( "CASE" | Set ).
SetDecl     = ident "=" Set ".".
Set         = SimSet { ("+" | "-") SimSet }.
SimSet      = ident | string | Char [ ".." Char ] | "ANY".
Char        = char | "CHR" "(" number ")".
TokenDecl   = Sym [ "=" TokenExpr "." ] [ SemText ].
TokenExpr   = TokenTerm { "|" TokenTerm }.
TokenTerm   = TokenFactor { TokenFactor } [ "CONTEXT" "(" TokenExpr ")" ].
TokenFactor = Sym | "(" TokenExpr ")" | "[" TokenExpr "]" | "{" TokenExpr "}".
Sym         = ident | string | char.
Expression  = Term { "|" Term }.
Term        = [ Resolver ] Factor { Factor } | .
Factor      = [ "WEAK" ] Sym [ Attribs ]
            | "(" Expression ")" | "[" Expression "]" | "{" Expression "}"
            | SemText | "ANY" | "SYNC".
AttrDecl    = "<" {ANY} ">" | "<." {ANY} ".>".
Attribs     = "<" {ANY} ">" | "<." {ANY} ".>".
Resolver    = "IF" "(" {ANY} ")".
SemText     = "(." {ANY} ".)".
```

Its tokens:

```
ident  = letter { letter | digit }.       letter includes "_"
number = digit { digit }.
string = '"' { character | escape } '"'.  on one line
char   = "'" { character | escape } "'".
```

with the pragmas `$` {letter | digit} (trace switches) and `$`
letter {letter} `=` value (options), comments `(* *)`, nested, and
tabs and line ends ignored.

## 4. The generated scanner

### 4.1 The module

For a grammar `X`, the scanner is the module `XS` (or
`prefixScanner`), in `XS.Mod`. It imports `Files`, `Err` and `In`
(and pounicode's modules, §4.5), and needs no module of poCoco/R's.

### 4.2 Constants and types

```oberon
CONST
  EOF* = -1;        (* what Buffer.Read returns at the end *)
  EOFSym* = 0;      (* the token kind of the end of the input *)
  identSym* = 1;    (* one for each named token and pragma *)
  ...
  maxT* = ...;      (* the highest token kind *)

TYPE
  String* = POINTER TO ARRAY OF CHAR;
  Char* = Utf8.Rune;  (* a character read, or EOF; LONGINT in a byte scanner *)

  Token* = POINTER TO TokenDesc;
  TokenDesc* = RECORD
    kind*: INTEGER;   (* token kind *)
    pos*: LONGINT;    (* byte offset of its start in the input, from 0 *)
    col*: LONGINT;    (* column, from 1 *)
    line*: LONGINT;   (* line, from 1 *)
    val*: String;     (* its text, ending in 0X *)
    next*: Token      (* the tokens Peek has read *)
  END;

  Buffer* = POINTER TO BufferDesc;    (* the input, or what has been read of it *)

  Source* = POINTER TO SourceDesc;    (* where OpenSource reads; extend it *)
  SourceDesc* = RECORD END;

  Errors* = POINTER TO ErrorsDesc;
  ErrorsDesc* = RECORD
    count*: LONGINT;    (* errors reported; warnings are not counted *)
    fileName*: String   (* NIL, or the name to begin each message *)
  END;

  Scanner* = POINTER TO ScannerDesc;
  ScannerDesc* = RECORD
    buffer*: Buffer;
    errors*: Errors   (* where it reports a comment left open *)
  END;
```

**Token kinds.** `EOF` is kind 0. The tokens are numbered from 1 in
the order they are declared, and then the literals in the order they
are first used; `maxT` is the kind the scanner gives text that is no
token. Pragmas have kinds above `maxT`. Each token and pragma declared
with a name gets a constant, the name followed by `Sym`: `identSym`,
`optionSym`. Literals written only as strings get none. The parser
module declares the same constants (§5.2).

### 4.3 Procedures

```oberon
PROCEDURE NewString*(s: ARRAY OF CHAR): String;
PROCEDURE OpenFile*(name: ARRAY OF CHAR): Buffer;   (* NIL if it cannot be read *)
PROCEDURE OpenString*(s: ARRAY OF CHAR): Buffer;    (* s up to its 0X *)
PROCEDURE OpenSource*(src: Source): Buffer;         (* read from src as needed *)
PROCEDURE OpenInput*(): Buffer;                     (* standard input, a line at a time *)
PROCEDURE NewErrors*(): Errors;
PROCEDURE NewScanner*(b: Buffer): Scanner;          (* with a new Errors *)

PROCEDURE (b: Buffer) Read*(): Char;      (* the next character, or EOF *)
PROCEDURE (b: Buffer) Peek*(): Char;      (* the next character, not read *)
PROCEDURE (b: Buffer) Pos*(): LONGINT;       (* byte position of the next one *)
PROCEDURE (b: Buffer) SetPos*(pos: LONGINT);
PROCEDURE (b: Buffer) GetString*(beg, end: LONGINT): String;  (* bytes beg to end-1 *)

PROCEDURE (src: Source) Read*(VAR buf: ARRAY OF CHAR; beg, max: LONGINT): LONGINT;

PROCEDURE (e: Errors) WritePos*(line, col, pos: LONGINT);
PROCEDURE (e: Errors) Error*(line, col, pos: LONGINT; msg: ARRAY OF CHAR);
PROCEDURE (e: Errors) Warning*(line, col, pos: LONGINT; msg: ARRAY OF CHAR);

PROCEDURE (s: Scanner) Scan*(): Token;
PROCEDURE (s: Scanner) Peek*(): Token;
PROCEDURE (s: Scanner) ResetPeek*;
```

- `OpenFile` reads the whole file into memory. Any byte may be in it,
  `0X` included. It cannot read a pipe, whose length is not known.
- `OpenSource` reads `src` only when the scanner needs more, and keeps
  all it has read, so `Pos`, `SetPos` and `GetString` work as they do
  on a file. `src.Read(buf, beg, max)` puts up to `max` bytes into
  `buf[beg]` onwards and returns how many, 0 at the end of the input;
  it may give fewer, and should return once it has some, so that
  typed input is scanned as it comes. `Source`'s own `Read` returns
  0. The buffer stops reading where a character, or a CR LF, needs
  no more bytes, and reads a byte order mark's other two bytes only
  if the first byte may start one.
- `OpenInput` reads standard input through `In`, giving `Read` a line
  at a time. The parser reads a token ahead, so at a terminal an
  action runs once the token after it has been typed.
- `Scan` returns the next token, pragmas included; it is the parser
  that skips them. At the end it returns tokens of kind `EOFSym`.
- `Peek` returns the token after the last one it returned, or after
  the last one `Scan` returned if `ResetPeek` was called since or
  `Peek` was never called; it skips pragmas. `Scan` then returns the
  tokens `Peek` read, in order. The parser has always scanned one
  token ahead, `la`, so in a resolver the first `Peek` gives the token
  after `la`.
- `Errors.Error` writes `file:line:col: (pos N) msg` to standard error
  and counts it; `Warning` writes `... warning: msg` and does not
  count it. `WritePos` writes the position part, leaving out the file
  if `fileName` is NIL and the position if `line` is 0. To report
  another way, extend `Errors` and override `Error` and `Warning`.

### 4.4 Line ends, longest match, comments

- Line ends: a lone CR is given as LF; CR LF as CR then LF. `line`
  and `col` count lines however they end.
- The scanner takes the longest text that is a token. It reads on as
  long as some token could still match, and then goes back to the end
  of the longest token it passed, as C#'s scanner does.
- Characters in `IGNORE` and blanks between tokens are skipped, and
  so are comments, whose line ends are counted.
- A comment the end of the input cuts off is reported at its start,
  `comment not closed`, through `errors`.

### 4.5 Scanners that read code points

With `$input=utf8` or `detect`, the scanner reads code points:

- `Buffer.Read` and `Buffer.Peek` return code points, up to U+10FFFF,
  as `Char`, which is `Utf8.Rune`, 32 bits under both of poc's size
  models; in a scanner that reads bytes, `Char` is `LONGINT`.
  `Buffer` has a read-only field `utf8`, which says whether it is read
  as UTF-8 or as Latin-1 bytes, and `SetUtf8*(on: BOOLEAN)` changes
  it. `OpenFile` sets it, past a byte order mark if there is one;
  with `detect`, by whether there is one.
- A byte sequence that is not UTF-8 reads as U+FFFD, one character for
  each of its maximal parts, as Unicode recommends.
- A token's `val` is always UTF-8; its `pos` is the byte offset, and
  its `col` counts characters.
- The module imports pounicode's `Utf8`, and `Unicode` too with
  `IGNORECASE`.

## 5. The generated parser

### 5.1 The module

For a grammar `X`, the parser is the module `XP` (or `prefixParser`),
in `XP.Mod`. It imports the scanner module and the grammar's `IMPORT`
list (§3.3).

### 5.2 Constants, types and procedures

```oberon
CONST
  EOFSym* = 0; identSym* = 1; ...   (* as in the scanner, §4.2 *)
  maxT* = ...;

TYPE
  Errors* = POINTER TO ErrorsDesc;
  ErrorsDesc* = RECORD (XS.ErrorsDesc) END;
  (* the grammar's GLOBAL *)
  Parser* = POINTER TO ParserDesc;
  ParserDesc* = RECORD
    scanner*: XS.Scanner;
    errors*: Errors
    (* the grammar's FIELDS *)
  END;

PROCEDURE (e: Errors) SemErr*(line, col, pos: LONGINT; msg: ARRAY OF CHAR);
PROCEDURE (e: Errors) SynErr*(line, col, pos: LONGINT; n: INTEGER);
PROCEDURE NewErrors*(): Errors;
PROCEDURE NewParser*(s: XS.Scanner): Parser;
PROCEDURE (p: Parser) Parse*;
```

- `NewParser` makes a parser reading from `s`, with a new `Errors`,
  which the scanner is given too, so `p.errors.count` counts the
  scanner's errors and the parser's.
- `Parse` parses the input, from the start symbol. Afterwards
  `p.errors.count` is the number of errors, and the `FIELDS` hold
  what the actions put there.
- `Errors.SynErr` reports syntax error `n` with the message poCoco/R
  made for it; `SemErr` reports a semantic error. Both call `Error`,
  so an extension of `Errors` that overrides `Error` and `Warning`
  sees every message. Give the parser one by setting `p.errors` and
  `p.scanner.errors` before `Parse`.

### 5.3 Inside Parse: what actions can use

The productions become procedures nested inside `Parse`, so they and
the actions in them share `Parse`'s locals:

- `t`: the token last recognized; `t.val^` is its text;
- `la`: the lookahead token, the next one;
- `p`: the parser, whose `FIELDS` an action may set;
- `scanner`: the scanner, for `Peek` and `ResetPeek`;
- `SemErr(msg)`, an error at `t`, and `Warning(msg)`, a warning at
  `t`;
- the grammar's declarations (§3.3).

`Parse` also declares `errDist`, `SynErr`, `Get`, `Expect`, `StartOf`,
`ExpectWeak` and `WeakSeparator`, and the module `symSet`, `setSize`,
`minErrDist`, `maxP` and `nrSets`. A production must not be named
after one of `p`, `t`, `la`, `errDist`, `scanner`, `SynErr`, `SemErr`,
`Warning`, `Get`, `Expect`, `StartOf`, `ExpectWeak`, `WeakSeparator`,
`Parse`, `symSet`, `setSize`, `maxT` or `minErrDist` (§8.4); the
grammar's declarations must avoid them too.

A production with alternatives becomes an `IF` chain, or a `CASE`
when it has more than five alternatives whose start tokens do not
overlap. After the start symbol, `Parse` checks for `EOF` unless
`$checkEOF=false`.

### 5.4 Syntax errors

Each syntax error has a message poCoco/R makes from the grammar, in one
of three forms:

- `X expected`: the token `X` was expected; a literal is shown in
  single quotes, `';' expected`;
- `invalid X`: no alternative of `X` can start with this token;
- `this symbol not expected in X`: a `SYNC` point in `X` found a
  token that cannot come there.

The parser reports each at `la`. §3.14 says how it recovers.

### 5.5 A main program

```oberon
MODULE CalcMain;
IMPORT Args, Out, CalcS, CalcP;
VAR name: ARRAY 256 OF CHAR; buffer: CalcS.Buffer; parser: CalcP.Parser;
BEGIN
  Args.Get(1, name);
  buffer := CalcS.OpenFile(name);
  IF buffer = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln
  ELSE
    parser := CalcP.NewParser(CalcS.NewScanner(buffer));
    parser.errors.fileName := CalcS.NewString(name);
    parser.Parse;
    IF parser.errors.count = 0 THEN (* use parser.results, a FIELD *) END
  END
END CalcMain.
```

### 5.6 Several scanners and parsers at once

Every scanner and parser keeps its state in its own record, so a
program can have any number at once, and `Parse` can be called again
and in other parsers' actions. An action may make a parser of its own
with `NewParser` and run it to the end before going on, to parse an
included file, say (`examples/include/`). Different grammars' modules differ in name, and
`$module` or `-module` keeps two grammars with one name apart.

## 6. Frames

### 6.1 Frame files

`Scanner.FRM` and `Parser.FRM` are the text of the generated modules,
with markers, `-->name`, where poCoco/R puts the grammar's parts.
poCoco/R copies a frame from the line after its `-->begin` marker; the
text before it, such as the frame's own license, is not copied. If a
`Copyright.frame` is found (§2.4), it is copied first. A frame of
one's own, in the `-frames` directory or beside the grammar, takes the
place of the installed one: it must have every marker, in the order
below, or poCoco/R reports `incomplete or corrupt frame file` (§8.2.9).
A marker's text runs to the next marker; a marker may stand at the
start of a line or after text on it, and what poCoco/R writes there
replaces it.

### 6.2 Scanner.FRM's markers

| Marker | What poCoco/R writes there |
|--------|--------------------------|
| `-->begin` | nothing: the frame is copied from the next line |
| `-->modulename` | the scanner module's name |
| `-->imports` | `, Utf8` (and `, Unicode`) for a code-point scanner |
| `-->declarations` | the token constants, `maxT` and `noKind` |
| `-->chartype` | the type of a character: `Utf8.Rune`, or `LONGINT` for a byte scanner |
| `-->buffer` | the code-point buffer's fields |
| `-->casing1` | the field holding the lowered character, with IGNORECASE |
| `-->bufferprocs` | the code-point buffer's procedures |
| `-->open` (three times) | the start of reading, in `OpenFile`, `OpenString` and `OpenSource` |
| `-->read` | decoding UTF-8 in `Read` |
| `-->peek` | decoding UTF-8 in `Peek` |
| `-->casing2` | lowering the character, with IGNORECASE |
| `-->addch` | adding the character to the token's text |
| `-->comment` | the procedures that skip comments |
| `-->literals` | the literals' check, in `CheckLiteral` |
| `-->behind` | going back to the end of the longest token |
| `-->scan1` | skipping ignored characters and comments |
| `-->start` | the start states of characters above 255 |
| `-->scan2` | the automaton's states, a `CASE` branch each |
| `-->initialization` | the start states of the characters |
| `-->modulename` | the module's name, after `END` |

### 6.3 Parser.FRM's markers

| Marker | What poCoco/R writes there |
|--------|--------------------------|
| `-->begin` | nothing: the frame is copied from the next line |
| `-->modulename` | the parser module's name |
| `-->scanner` | the scanner module's name, then the grammar's `IMPORT` list |
| `-->constants` | the token constants, `maxT`, `maxP`, `nrSets` |
| `-->scanner` | the scanner module's name |
| `-->globals` | the grammar's `GLOBAL` |
| `-->scanner` | the scanner module's name |
| `-->fields` | the grammar's `FIELDS` |
| `-->messages` | the syntax error messages, a `CASE` branch each |
| `-->scanner` (four times) | the scanner module's name |
| `-->declarations` | the grammar's declarations |
| `-->pragmas` | the pragmas' actions, in `Get` |
| `-->productions` | the productions' procedures |
| `-->parseRoot` | the call of the start symbol, and the check for `EOF` |
| `-->initialization` | the symbol sets' values |
| `-->modulename` | the module's name, after `END` |

A frame's own names must not end in `Sym`, or a token could clash with
them.

## 7. poCoco/R as a library: Coco.Compile

The module `Coco` is poCoco/R as a library. It keeps no state between
calls, so a program can compile any number of grammars in one process.

```oberon
PROCEDURE Compile*(srcName, frameDir, lastFrameDir, outDir, module,
                   ddt, input, encoding: ARRAY OF CHAR;
                   e: CocoP.Errors): BOOLEAN;
PROCEDURE CompileLines*(srcName, frameDir, lastFrameDir, outDir, module,
                        ddt, input, encoding: ARRAY OF CHAR;
                        lines: BOOLEAN; e: CocoP.Errors): BOOLEAN;
```

does what the command line does once it has read its arguments:

- `srcName`: the grammar's file;
- `frameDir`: the `-frames` directory, `""` for none;
- `lastFrameDir`: the installed frames, looked in last, `""` for none;
- `outDir`: the output directory, `""` for the grammar's;
- `module`: the `-module` prefix, `""` for none; it must be an
  identifier;
- `ddt`: the trace letters, as `-trace` takes them;
- `input`: `bytes`, `utf8` or `detect`, or `""`, as `-input`;
- `encoding`: `latin1` or `utf8`, or `""`, as `-encoding`;
- `e`: where messages are reported; its `count` is set to 0 first.
  NIL reports to standard error, as `pococo` does.

It returns TRUE if there were no errors and the modules were written.
`CompileLines` is `Compile` with `lines`, which is `-lines` (§2.7);
`Compile` is `CompileLines` with `lines` FALSE.
It writes the progress line to standard output and the trace file as
`pococo` does, but not the summary line.

The module also exports

```oberon
TYPE Errors* = POINTER TO ErrorsDesc;   (* extends CocoP.ErrorsDesc *)
PROCEDURE NewErrors*(srcName: ARRAY OF CHAR): Errors;
PROCEDURE EndLogLine*;
```

`Coco.Errors` reports to standard error, as `srcName:line:col: (pos
N) msg`, or the message alone for line 0. `EndLogLine` ends the
progress line on standard output if it is not at the start of one.
`CocoMain`, the `pococo` command, and `tests/TwiceTest.Mod` use
them.

## 8. Messages

Every error and warning poCoco/R gives, in the groups of
`tests/messages.txt`: the command line, the grammar analysis, the
scanner generator, the notation and declarations, and Coco's own
parser's syntax errors. Each entry gives the message, an example that
gives it, what it means and how to fix it. Messages about the grammar
are written `file:line:col: (pos N) message` (§2.6); they are shown
here with their position where it helps.

### 8.1 The command line

#### 8.1.1 An option without its value

```
pococo: -frames needs a directory
pococo: -o needs a directory
pococo: -trace needs letters
pococo: -module needs a prefix
pococo: -input needs bytes, utf8 or detect
pococo: -encoding needs latin1 or utf8
```

Example: `pococo Calc.ATG -o`. The option was the last argument, with
nothing after it. Give its value. Exit status 2.

#### 8.1.2 pococo: unknown trace letter in -trace

`pococo -trace AQ Calc.ATG` gives `pococo: unknown trace letter in
-trace AQ`. A letter is not one of §2.5's. Use `A F G I J P S X` or a
digit.

#### 8.1.3 pococo: -input takes bytes, utf8 or detect: / -encoding takes latin1 or utf8:

`pococo -input wide Calc.ATG` gives `pococo: -input takes bytes, utf8
or detect: wide`; `-encoding utf16` gives `pococo: -encoding takes
latin1 or utf8: utf16`. Give one of the values named. (`Coco.Compile`
gives the same messages, without `pococo:`.)

#### 8.1.4 pococo: unknown option

`pococo -z Calc.ATG` gives `pococo: unknown option -z`. An argument
starting with `-` is not one of §2.2's options, or holds a letter
other than `x` and `s`. Fix the option.

#### 8.1.5 more than one grammar

`pococo A.ATG B.ATG` gives `pococo: more than one grammar: B.ATG`.
`pococo` reads one grammar a run; run it once for each.

#### 8.1.6 no grammar given

`pococo` alone gives `pococo: no grammar given`. Name the grammar.

#### 8.1.7 -module needs an identifier:

`pococo -module 9x Calc.ATG` gives `-module needs an identifier: 9x`,
with status 1. The prefix becomes part of the modules' names, so it
must be an Oberon identifier.

#### 8.1.8 cannot read

`pococo nowhere.ATG` gives `cannot read nowhere.ATG`. The grammar does
not exist or cannot be read. Check its name.

#### 8.1.9 cannot write

`pococo -o no/such/dir Calc.ATG` gives `cannot write
no/such/dir/CalcP.Mod` and `cannot write no/such/dir/CalcS.Mod`. The
output directory does not exist or cannot be written. poCoco/R does not
make directories: make it, or choose another.

#### 8.1.10 -map takes nothing else

`pococo -map Calc.ATG` gives `pococo: -map takes nothing else`.
`-map` reads messages and writes them (§2.7); it makes no scanner or
parser. Run `pococo -lines Calc.ATG` and `pococo -map` apart.

### 8.2 The grammar analysis

#### 8.2.1 warning: X deletable

```
Chars = { letter } .
```

gives `warning: Chars deletable`, at `Chars`'s production. A
deletable nonterminal can derive the empty sequence. That is often
intended, but it makes LL(1) conflicts likely where it is used, so
poCoco/R says so. Nothing need be done if it is meant; otherwise make
the production require at least one token, and put the option where
it is used.

#### 8.2.2 A --> B (a circular production)

```
Circular = A "x".
A = B | ident.
B = [ "y" ] C.
C = A.
```

gives `A --> B`, `B --> C` and `C --> A`, errors: `A` can derive `B`
alone, which can derive `A` alone, and so on round, so the parser
could call them for ever without reading a token. Make one of the
productions read a token on that path.

#### 8.2.3 LL1 warning in X: tok is start of several alternatives

```
Stat = ident "=" Expr | ident "(" ")".
```

gives `warning: LL1 warning in Stat: ident is start of several
alternatives`. Two alternatives can start with the same token, so the
next token does not say which to take: the parser always takes the
first. Factor out the common start, `Stat = ident ( "=" Expr | "("
")" ).`, or add a resolver (§3.15).

#### 8.2.4 LL1 warning in X: the other three kinds

- `LL1 warning in LL1: ident is
  start & successor of deletable structure`. An option or iteration can start with a token that can
  also follow it, as `[ ident ] ident`: the parser always enters it.
  Rewrite so the two differ, or add a resolver.
- `LL1 warning in Opt: an ANY node that matches no symbol`. An `ANY`
  stands where every token can come otherwise, as in `{ ANY } ANY`,
  so it matches none. Remove it, or restructure.
- `LL1 warning in Opt:
  contents of [...] or {...} must not be deletable`. What is inside an option or iteration can itself be
  empty, as `[ [ "a" ] ]`: the parser could not tell whether to enter
  it. Remove the inner option.

#### 8.2.5 The resolver warnings

- `warning: Resolver will never be evaluated. Place it at previous
  conflicting alternative.` In `( "a" "b" | IF (y) "a" "c" )`, the
  first alternative already takes every `"a"`, so the parser never
  reaches the resolver. Put it on the first alternative.
- `warning: Misplaced resolver: no LL(1) conflict.` A resolver stands
  where the next token decides anyway: `( IF (x) "x" | "y" )`. Remove
  it.
- `warning: Misplaced resolver: no alternative.` A resolver is not at
  the start of an alternative, option or iteration, as in `C = IF (z)
  "q" "d".`. Move it to the choice it is to decide.

#### 8.2.6 No production for X

```
NoProd = A B.
A = ident.
```

gives `No production for B`, an error, at `B`'s first use. A
nonterminal is used but never defined. Write its production, or fix
the misspelt name.

#### 8.2.7 warning: X cannot be reached

```
Unreach = A.
A = ident.
B = "b" C.
```

gives `warning: B cannot be reached`. No path from the start symbol
uses `B`. Use it, or remove its production.

#### 8.2.8 X cannot be derived to terminals

```
Underiv = ident | A.
A = "a" B.
B = "b" A.
```

gives `A cannot be derived to terminals` and `B cannot be derived to
terminals`, errors: every way through them leads back to them, so
they cannot produce a finite sequence of tokens. Give one of them an
alternative that ends.

#### 8.2.9 incomplete or corrupt frame file

`incomplete or corrupt frame file frames/Parser.FRM: -->begin not
found`, or `... -->pragmas not found`. The frame lacks `-->begin` or
the marker named, or has its markers in the wrong order (§6). Restore
the frame, or the marker.

#### 8.2.10 frame file X not found in ...

`frame file Parser.FRM not found in . or /home/me/.local/share/pococo/frames;
give the frame files' directory with -frames`. The frame is in none
of the directories looked in (§2.4), which the message names. A frame
error is reported after the progress line's `+parser`, with no
position. Give its directory with
`-frames` (the last part of the message is there only without
`-frames`), set `POCOCO_FRAMES`, or install poCoco/R with `make
install`.

### 8.3 The scanner generator

#### 8.3.1 Tokens X and Y cannot be distinguished

```
TOKENS
  ident = letter {letter}.
  ctx   = "a" CONTEXT("b").
```

gives `Tokens ident and ctx cannot be distinguished`, at the later of
the two. Two token declarations can match the same text, so the
scanner cannot tell which it has found. Change one of them; for a
keyword, declare it as a literal, `while = "while".`, which may match
another token's structure (§3.6), as long as that token has no
`CONTEXT`.

#### 8.3.2 tokens X and Y cannot be distinguished

```
TOKENS
  ab = "x" "y".
PRODUCTIONS
  X = "xy".
```

gives `tokens "xy" and ab cannot be distinguished` (with a lowercase
`t`). A literal's text is exactly the text of a token whose spelling
is fixed, as `ab`'s is, so the scanner cannot tell them apart. The
same comes when a literal used in a production runs into a `CONTEXT`:
in the grammar of §8.3.1, `"ab"` gives
`tokens "ab" and ident cannot be distinguished`.
Use the token's name, or declare the text once. A literal is named
in the message as the grammar first spells it (§3.6). Two literal
tokens with the same text give `token string declared twice` (§8.4)
instead.

#### 8.3.3 contents of {...} must not be deletable

`loop = "x" {["y"]}.` gives `contents of {...} must not be deletable`:
an iteration in a token whose contents can be empty would loop for
ever. Write `"x" {"y"}`.

#### 8.3.4 token might be empty

`t6 = "x\".` (a string that does not end) or `empty = [letter].` give
`token might be empty`: the token can match no characters. Make it
require at least one.

#### 8.3.5 character set contains more than 1 character

`COMMENTS FROM two TO "z"`, where `two = "xy".`, gives `character set
contains more than 1 character`. A comment delimiter is fixed text,
so a set in it must hold one character. Use a string.

#### 8.3.6 comment delimiters may not be structured

`COMMENTS FROM ["a"] TO "b"` gives `comment delimiters may not be
structured`: no options, iterations or alternatives. Write the text.

#### 8.3.7 comment delimiters must be 1 or 2 characters long

`COMMENTS FROM "abc" TO "c"` gives `comment delimiters must be 1 or 2
characters long`. Use a shorter delimiter.

### 8.4 The notation and declarations

#### 8.4.1 comment not closed

```
COMPILER X
(* not closed
```

gives `comment not closed`, at the comment's start. The end of the
file came inside a comment. Close it, `*)`; comments nest, so close
the inner ones too. A generated scanner reports the same in its input.

#### 8.4.2 bad escape sequence in string or character

`a = "\q".` or `b = "\u12".` gives `bad escape sequence in string or
character`. A backslash is followed by something that is no escape,
or `\u` or `\x` by fewer than four hex digits (§3.1). Fix the escape;
write a backslash as `\\`.

#### 8.4.3 unacceptable character value

`d = 'ab' .. 'c'.` or `e = '' + 'a'.` gives `unacceptable character
value`. Where one character is needed, as in a range, there are none
or several. Write one character.

#### 8.4.4 warning: use "..." for a string

`f = 'ab'.` gives `warning: use "..." for a string`. V2.2 allowed a
string in single quotes; poCoco/R reads it as `"ab"`. Write `"ab"`.

#### 8.4.5 character value too large

`CHR(1114112)`, or `"Ā"` in a token of a scanner that reads
bytes, gives `character value too large`. A character is above
U+10FFFF, or above U+00FF where the scanner reads bytes (§3.18). Use
a smaller value, or `$input=utf8`.

#### 8.4.6 literal tokens must not contain blanks

`t1 = "a b".` gives `literal tokens must not contain blanks`. The
scanner skips blanks between tokens, so it can never find one inside
one. Make two tokens, or use a character set holding the blank.

#### 8.4.7 a surrogate is not a character

`odd = "x\uD800".`, with `$input=utf8`, gives `a surrogate is not a
character`. U+D800 to U+DFFF are not characters in UTF-8. Write the
code point the surrogate pair stands for.

#### 8.4.8 empty token not allowed

`t4 = "".` gives `empty token not allowed`. A string token must hold
a character. Remove it.

#### 8.4.9 warning: X should come before Y / X should be given once

A V2.2 grammar with its sections out of order gives, for example,
`warning: CHARACTERS should come before TOKENS` or `warning: PRAGMAS
should be given once`. poCoco/R reads them anyway (§3.19). Put the
sections in the order of §3.2, each once.

#### 8.4.10 warning: unknown trace switch Z

`$xZ` gives `warning: unknown trace switch Z`, for the first letter
that is not one of §2.5's. A grammar that writes `$checkEOF = false`
with blanks gets it too (§3.17.4). Fix the switch, or the option.

#### 8.4.11 warning: $checkEOF takes true or false

`$checkEOF=maybe` gives this warning, and changes nothing. Write
`true` or `false`.

#### 8.4.12 warning: -module overrides $module

The grammar has `$module=...`, and `-module` was given: the command
line wins. Leave out one of them to silence it.

#### 8.4.13 $module needs an identifier

`$module=9x` gives `$module needs an identifier`, an error. The prefix
must be an identifier, or empty.

#### 8.4.14 $input must come before CHARACTERS, TOKENS, PRAGMAS, COMMENTS and IGNORE

`$input=utf8` after `CHARACTERS` gives this error: what was read
before it was read without it. Move it up, before the scanner's
sections.

#### 8.4.15 warning: -input overrides $input

The grammar has `$input=...`, and `-input` was given: the command line
wins.

#### 8.4.16 $input takes bytes, utf8 or detect

`$input=wide` gives this error. Use one of the values named.

#### 8.4.17 warning: unknown option $name

`$colour=red` gives `warning: unknown option $colour`. poCoco/R knows
`$checkEOF`, `$module` and `$input` (§3.17). Fix the name.

#### 8.4.18 GLOBAL given twice / FIELDS given twice

A second `GLOBAL` or `FIELDS` section gives `GLOBAL given twice` or
`FIELDS given twice`. Merge them into one.

#### 8.4.19 name reserved by the generated parser

`Get = "a".` gives `name reserved by the generated parser`. A
production's procedure would clash with one of `Parse`'s own names
(§5.3). Rename it.

#### 8.4.20 name declared twice

A character set, token or pragma declared twice, or a second
production for a nonterminal (`A = "a". A = "b".`), gives `name
declared twice`. Remove or rename one.

#### 8.4.21 this symbol kind not allowed on left side of production

`ident = "i".` in `PRODUCTIONS`, where `ident` is a token, gives this
error. Only nonterminals have productions. Rename the production.

#### 8.4.22 attribute mismatch between declaration and use of this symbol

`B<x> = "b".` used as `B` without attributes, or the reverse, gives
`attribute mismatch between declaration and use of this symbol`. Use
a nonterminal with attributes exactly when it is declared with them.

#### 8.4.23 name does not match grammar name

`COMPILER Errors ... END Wrong.` gives this error. Make the names
after `COMPILER` and `END` the same.

#### 8.4.24 missing production for grammar name

`COMPILER NoGram ... PRODUCTIONS A = "a". END NoGram.` gives `missing
production for grammar name`. The grammar's name is its start
symbol, which needs a production.

#### 8.4.25 grammar symbol must not have attributes

`Semantic<x> = ...`, the start symbol with attributes, gives this
error: `Parse` calls it without any. Pass results through `FIELDS`.

#### 8.4.26 IGNORE CASE must come before CHARACTERS, TOKENS, PRAGMAS, COMMENTS and IGNORE

V2.2's `IGNORE CASE` after a section gives this error: that section
was read with case. Write `IGNORECASE` before the sections (§3.4).

#### 8.4.27 warning: use IGNORECASE

`IGNORE CASE` in its place gives this warning: it is V2.2's spelling.
Write `IGNORECASE`.

#### 8.4.28 character set must not be empty

`none = "a" - "a".` gives `character set must not be empty`. Fix the
set.

#### 8.4.29 undefined name

`tok = undefinedClass.` in `TOKENS`, or a set made from an undeclared
set, gives `undefined name`. Declare the set in `CHARACTERS`, before
its use.

#### 8.4.30 a literal must not be declared with a structure

`"lit" = letter.` gives this error. A string token is its own text,
and cannot also have a structure. Give it a name: `lit = letter.`

#### 8.4.31 token string declared twice

`kw = "if". kw2 = "if".` gives `token string declared twice`, and
no other message: the second is not compared with the other tokens
(§8.3.2). One text can be only one token, however it is spelled:
`kw2 = "\x0069f".` is the same literal as `kw`. Remove one, and use
the other's name.

#### 8.4.32 semantic action not allowed here

`act = letter. (. .)` in `TOKENS` gives this error. Only pragmas have
actions. Declare it in `PRAGMAS`, or remove the action.

#### 8.4.33 bad string in attributes / resolver / semantic action

```
A = "a" (. s := "abc
         .)
```

gives `bad string in semantic action`, at the string; the same in
attributes gives `bad string in attributes`, and in a resolver
`bad string in resolver`. A string in the Oberon is cut off by the end of
the line. Close it. Remember that a backslash escapes there (§3.12).

#### 8.4.34 undefined string in production

```
TOKENS
  ident
PRODUCTIONS
  NoScanner = ident "x".
```

gives `undefined string in production`. Without a generated scanner
(§3.6), a production cannot make new literals. Declare `"x"` in
`TOKENS`.

#### 8.4.35 this symbol kind is not allowed in a production

A pragma used in a production, as `"$x"` where `prag = "$x".` is a
pragma, gives this error. The parser never sees pragmas. Remove it.
(A pragma used by its name is taken for a nonterminal, and gives `No
production for prag`, §8.2.6.)

#### 8.4.36 only terminals may be weak

`WEAK B`, `B` a nonterminal, gives this error. Put `WEAK` before a
token.

#### 8.4.37 a literal must not have attributes

`"x"<y>` gives this error. Tokens have no attributes; read `t.val^`
in an action after it.

#### 8.4.38 missing end of previous semantic action

`(. x := 1; (. x := 2 .)` gives this error, at the second `(.`: the
first action was not closed with `.)`. Close it.

#### 8.4.39 attributes not closed / resolver not closed / semantic action not closed

`B <VAR n: INTEGER = "b".`, with no `>` before the end of the file,
gives `attributes not closed`, at the `<`; the same for a resolver
gives `resolver not closed` at its `IF`, and for an action `semantic
action not closed` at its `(.`. Close it.

#### 8.4.40 EOF expected

```
END A.
B = "b".
```

gives `EOF expected` at `B`. Nothing may follow `END X.` Move the text
into the grammar, or remove it. (A generated parser gives the same
for text after the start symbol, unless `$checkEOF=false`.)

### 8.5 Coco's own parser's syntax errors

Errors in the grammar's syntax are reported in the forms of §5.4, made
from §3.20's productions, for example:

- `'PRODUCTIONS' expected`, `'=' expected`, `ident expected`: a
  keyword, symbol or token is missing;
- `invalid TokenFactor`: `t6 = "x\".`, whose string does not end,
  leaves nothing that can start a token factor; `invalid SimSet`: `a =
  "a" + 5.`;
- `this symbol not expected in TokenDecl`: `a ( = "a".`; Coco's parser
  skipped to the next declaration.

Fix the syntax at the place given. After one error, the parser skips
ahead to a point where it can go on, so later messages may come from
the first; fix the first and run again.

## 9. Differences

### 9.1 From Coco/R for C#

poCoco/R follows Coco/R for C#; this is where it differs, and why
(PLAN.md D3 to D8, E6).

#### 9.1.1 The generated code

- **Oberon modules**, `XS` and `XP`, or `prefixScanner` and
  `prefixParser`, in place of `Scanner.cs` and `Parser.cs`, and
  `-module` and `$module` in place of `-namespace` and `$namespace`.
  The prefix must be an identifier, since it makes the module names,
  and `-module` overriding `$module` says so in a warning.
- **The productions are nested in `Parse`**, and the grammar's
  declarations are copied there, so each `Parse` call has its own
  state, and procedures of the grammar can use `t`, `la`, `SemErr` and
  `p` as actions do. Oberon has no classes to hold them.
- **`GLOBAL` and `FIELDS`** take the place of C#'s class members:
  `FIELDS` holds a parser's results, read after `Parse`, and `GLOBAL`
  what must be at module level, such as exported declarations.
- **Token constants end in `Sym`**, `identSym`, where C# writes
  `_ident`, which is not an Oberon identifier.
- **Errors are reported by extending `Errors`** and overriding `Error`
  and `Warning`; C# formats them with `errMsgFormat`, but Oberon has
  no format strings.
- **No exceptions**: what C# throws, poCoco/R's scanner returns as NIL,
  as `OpenFile` does for a file it cannot read.
- **The buffer holds the whole input in memory**, which is simpler,
  and `0X` in it is an ordinary character.
- **`comment not closed`** is reported, in grammars and by generated
  scanners; C#'s scanner silently ends the input.
- **A frame starts after `-->begin`**, so it can carry its own
  license, which is not copied, and its markers are checked, so a
  broken frame gives a message, not a broken module.
- **A `CASE`** is generated only for more than five alternatives that
  do not overlap; fewer are an `IF` chain, as in C#.

#### 9.1.2 The notation

- **Comments are `(* *)`**, nested, only: grammars hold Oberon, whose
  comments these are. C#'s `//` and `/* */` are not comments.
- **`CHR(n)`** is still a character, with no warning, for V2.2's
  grammars; it is also the way to write a character above U+FFFF.
- **One literal per text**: `"a"` and `'a'` are one token, where C#
  keeps each spelling apart.
- **`\x` and `\u` take exactly four hex digits.**
- **V2.2's notation is read** (§3.19), with warnings, not errors, so
  old grammars keep working.
- **Strings, actions and attributes cut off** by the end of the file
  are reported where they start, not at the end of the file.
- **Unknown options and trace letters give warnings**, so that
  `$checkEOF = false`, written with blanks, which turns on trace
  switches, does not pass unnoticed. C# ignores them.
- **Text after `END X.`** is an error, and no modules are written.

#### 9.1.3 Characters and input

- **Characters go up to U+10FFFF**; C# stops at U+FFFF.
- **What the generated scanner reads is chosen** with `$input` or
  `-input`: bytes by default, which makes a smaller scanner and is
  what existing grammars had, or UTF-8, or C#'s detection of a byte
  order mark.
- **The grammar is read as C# reads it**, UTF-8 with a byte order mark
  and Latin-1 without, and `-encoding` says otherwise.
- **`IGNORECASE` lowers** `A` to `Z` in a scanner that reads bytes,
  and every letter `Unicode.ToLower` lowers in one that reads code
  points.
- **Invalid UTF-8 reads as U+FFFD**, as Unicode recommends.

#### 9.1.4 Messages and the command line

- **Messages give the byte offset**, `(pos N)`, as V2.2 reported
  positions, and go to standard error, with the summary `N errors
  detected` always written, in the singular for one.
- **The trace file is named after the grammar**, in the output
  directory, so grammars sharing a directory do not overwrite each
  other's traces; a run with no traces writes none.
- **The cross reference is sorted by ordinal comparison**, so it does
  not depend on a locale.
- **The installed frames are looked in last**, after `-frames` and the
  grammar's directory.
- **`Coco.Compile` keeps no state**, so one process can compile any
  number of grammars; the command line writes the summary, not
  `Compile`.
- **`-lines` writes comments, not `#line` directives**, which Oberon
  does not have: C# and C++ write `#line` so that the compiler's
  messages about an action name the grammar's line. poCoco/R marks the
  grammar's code with comments, and `pococo -map` maps poc's messages
  to the grammar (§2.7).

#### 9.1.5 Not carried over

- Header files and include guards, C++'s `-->headerdef` and its
  `COCO_` macros: an Oberon module is one file, and its exported
  names are its interface.
- `Init` and `Destroy`, which C++'s parser calls before and after
  parsing: put the code in actions at the start and end of the start
  symbol's production.

### 9.2 From Coco/R V2.2

poCoco/R began as V2.2's sources, and since PLAN.md D4 has C#'s design:

- **No fixed limits**: V2.2 had at most 300 symbols, 1500 graph nodes,
  and so on, in module globals; poCoco/R is limited by memory only,
  built under either of poc's size models (PLAN.md B7). The scanner
  and parser it generates keep token kinds, scanner states and error
  numbers in `INTEGER`s, so a grammar with more than 32767 of any of
  them needs its parser built under `-OC`.
- **The generated scanner and parser are objects**, each with its own
  state, where V2.2's were modules with global state, one at a time.
- **The scanner takes the longest token**, going back to it, as C#'s
  does; V2.2's did not go back.
- **The productions are generated in C#'s order**, and `ANY` is
  supported and tested.
- **Every check is C#'s**: LL(1) conflicts and resolvers, deletable
  and unreachable nonterminals, circular productions, tokens that
  cannot be distinguished.
- **C#'s notation**: escapes in strings and characters, ranges `'a' ..
  'z'`, `IGNORECASE`, `CONTEXT`, resolvers, `$` options. V2.2's
  `CHR(n)`, `'abc'`, `IGNORE CASE` and sections in any order are still
  read (§3.19).
- **Messages give line, column and byte position**, where V2.2 gave
  the position only.
- **Unicode**: V2.2 read bytes; poCoco/R reads UTF-8 grammars and can
  generate scanners that read UTF-8.
- **License**: poCoco/R is derived from Coco/R for C#, and is under the
  GPL with Coco/R's exceptions, so the code it generates is not
  covered by the GPL (see README.md).
