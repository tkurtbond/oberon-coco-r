# poCoco/R User Manual

poCoco/R is Coco/R, the compiler generator by Hanspeter Mössenböck, in
Oberon-2, built with poc, the Peaseblossom Oberon-2 compiler, and
generating Oberon-2 for poc. This manual shows how to use it, by
examples, from a first grammar to a small compiler. The
[Reference Manual](reference-manual.md) gives the details: each
chapter here points to its sections, written "RM §3.14".

## Contents

- [1. Introduction](#1-introduction)
  - [1.1 What poCoco/R does](#11-what-pococor-does)
  - [1.2 What you need](#12-what-you-need)
  - [1.3 The examples](#13-the-examples)
- [2. A first grammar](#2-a-first-grammar)
  - [2.1 The grammar](#21-the-grammar)
  - [2.2 Generating the scanner and parser](#22-generating-the-scanner-and-parser)
  - [2.3 A main module](#23-a-main-module)
  - [2.4 Compiling and running](#24-compiling-and-running)
  - [2.5 What poCoco/R checks](#25-what-pococor-checks)
- [3. The scanner on its own](#3-the-scanner-on-its-own)
- [4. Attributes and actions: a calculator](#4-attributes-and-actions-a-calculator)
  - [4.1 The grammar](#41-the-grammar)
  - [4.2 Productions become procedures](#42-productions-become-procedures)
  - [4.3 Oberon for the parser: IMPORT, GLOBAL, FIELDS](#43-oberon-for-the-parser-import-global-fields)
  - [4.4 Running it](#44-running-it)
  - [4.5 Reading standard input](#45-reading-standard-input)
  - [4.6 Mistakes in the actions](#46-mistakes-in-the-actions)
- [5. Reporting errors your own way](#5-reporting-errors-your-own-way)
- [6. Error recovery: SYNC and WEAK](#6-error-recovery-sync-and-weak)
- [7. LL(1) conflicts and resolvers](#7-ll1-conflicts-and-resolvers)
  - [7.1 The conflict](#71-the-conflict)
  - [7.2 Resolvers](#72-resolvers)
- [8. CONTEXT tokens](#8-context-tokens)
- [9. Ignoring case](#9-ignoring-case)
- [10. A parser run from an action: include files](#10-a-parser-run-from-an-action-include-files)
- [11. A larger example: Taste](#11-a-larger-example-taste)
  - [11.1 The symbol table, in the grammar's declarations](#111-the-symbol-table-in-the-grammars-declarations)
  - [11.2 The code generator, in a field](#112-the-code-generator-in-a-field)
  - [11.3 The productions](#113-the-productions)
  - [11.4 Its errors](#114-its-errors)
- [12. A real language: poc's Oberon-2](#12-a-real-language-pocs-oberon-2)
  - [12.1 One grammar, two languages](#121-one-grammar-two-languages)
  - [12.2 A resolver in a literal](#122-a-resolver-in-a-literal)
  - [12.3 Names: a small symbol table](#123-names-a-small-symbol-table)
  - [12.4 What it does not check](#124-what-it-does-not-check)
  - [12.5 Its tests](#125-its-tests)
  - [12.6 Error recovery](#126-error-recovery)
- [13. A syntax tree: Taste again](#13-a-syntax-tree-taste-again)
  - [13.1 The tree, in a module of its own](#131-the-tree-in-a-module-of-its-own)
  - [13.2 Building it with output attributes](#132-building-it-with-output-attributes)
  - [13.3 Errors from the tree's procedures](#133-errors-from-the-trees-procedures)
  - [13.4 Its output and its tests](#134-its-output-and-its-tests)
- [14. Resolvers that ask a symbol table: C](#14-resolvers-that-ask-a-symbol-table-c)
  - [14.1 The table of names](#141-the-table-of-names)
  - [14.2 Entering the names](#142-entering-the-names)
  - [14.3 Resolvers that do not loop](#143-resolvers-that-do-not-loop)
  - [14.4 Its output and its tests](#144-its-output-and-its-tests)
  - [14.5 Error recovery](#145-error-recovery)
- [15. Resolvers that only peek: Java](#15-resolvers-that-only-peek-java)
  - [15.1 Peeking](#151-peeking)
  - [15.2 Casts](#152-casts)
  - [15.3 Checks in attributes](#153-checks-in-attributes)
  - [15.4 Its output and its tests](#154-its-output-and-its-tests)
  - [15.5 Error recovery](#155-error-recovery)
- [16. Where next](#16-where-next)

## 1. Introduction

### 1.1 What poCoco/R does

You describe a language in an attributed grammar, a file `X.ATG`: its
characters, its tokens, and its syntax, as productions in extended
BNF, with Oberon code in them that says what to do with what is
recognized. poCoco/R reads it and writes two Oberon modules: `XS`, a
scanner, which splits the input into tokens, and `XP`, a parser, which
checks that the tokens follow the syntax, runs your code, and reports
errors. A main module of yours opens the input, makes a scanner and a
parser, and calls `Parse`.

### 1.2 What you need

- poc, the Peaseblossom Oberon-2 compiler.
- poCoco/R: `make` in its sources builds `build/pococo`, and `make
  install` installs it in `~/.local`, with its frames, the templates
  it makes the modules from. An installed `pococo` finds its frames by
  itself; a `pococo` run from the sources is given them with `-frames
  frames` (RM [§2.4](reference-manual.md#24-frame-files)).
- For scanners that read UTF-8 (RM
  [§3.18](reference-manual.md#318-unicode-what-the-grammar-and-the-scanner-read)),
  pounicode, the Unicode library for poc, and `poc -library-path
  ~/.local/lib/poc`. No example here needs it.

### 1.3 The examples

Each chapter has its example in a directory of `examples/`, with a
grammar, a main module, and inputs with the output they give
(`expected-*.txt`). `make test` generates, compiles and runs each of
them, and checks that the code this manual quotes is in their files,
so what you read here is what runs.

To try an example, copy it to a directory of its own, so the
generated files do not go among the sources:

```sh
mkdir -p ~/try/first && cp examples/first/List.ATG examples/first/ListMain.Mod ~/try/first
cd ~/try/first
pococo List.ATG
poc -o listmain ListMain.Mod
```

The examples, chapter by chapter:

| Chapter | Directory | What it shows |
|---|---|---|
| 2 | `examples/first` | a grammar that only checks its input |
| 3 | `examples/scanner` | the scanner used on its own |
| 4 | `examples/calc` | attributes and actions: a calculator |
| 5 | `examples/errors` | reporting errors your own way |
| 6 | `examples/recovery` | error recovery with `SYNC` and `WEAK` |
| 7 | `examples/resolvers` | LL(1) conflicts and resolvers |
| 8 | `examples/context` | `CONTEXT` tokens |
| 9 | `examples/ignorecase` | `IGNORECASE` |
| 10 | `examples/include` | a parser run from an action: include files |
| 11 | `examples/taste` | Taste, a small compiler |
| 12 | `examples/oberon2` | poc's Oberon-2, and a `-strict` mode |
| 13 | `examples/ast` | Taste parsed into a syntax tree |
| 14 | `examples/c` | C: resolvers that ask a symbol table |
| 15 | `examples/java` | Java: resolvers that only peek |

## 2. A first grammar

### 2.1 The grammar

The first example recognizes lists such as `(1, (a, b2), (), 42)`:
names and numbers between parentheses, separated by commas, where an
item may be a list itself.

<!-- file: examples/first/List.ATG -->
```
COMPILER List
(* A first grammar: lists of names and numbers, which may hold lists,
   such as (1, (a, b2), (), 42). The parser only checks its input. *)
CHARACTERS
  letter = 'a' .. 'z' + 'A' .. 'Z'.
  digit = '0' .. '9'.
TOKENS
  ident = letter { letter | digit }.
  number = digit { digit }.
COMMENTS FROM "(*" TO "*)" NESTED
IGNORE '\t' + '\r' + '\n'
PRODUCTIONS
  List = "(" [ Item { "," Item } ] ")".
  Item = ident | number | List.
END List.
```

A grammar begins with `COMPILER` and the name of the language, and
ends with `END` and the name again. Between them come the scanner's
sections and then the parser's:

- `CHARACTERS` names sets of characters: `letter` is the letters,
  written as two ranges joined by `+` (RM
  [§3.5](reference-manual.md#35-characters-character-sets)).
- `TOKENS` says what the tokens look like, in the notation of the
  productions, built from character sets: a name is a letter and then
  letters and digits, and a number is digits (RM
  [§3.6](reference-manual.md#36-tokens)).
- `COMMENTS` says how comments begin and end; these nest (RM
  [§3.8](reference-manual.md#38-comments)).
- `IGNORE` lists the characters skipped between tokens, here tabs and
  line ends; blanks are always skipped (RM
  [§3.9](reference-manual.md#39-ignore)).
- `PRODUCTIONS` gives the syntax. `[ ... ]` is optional, `{ ... }`
  repeats zero or more times, `|` separates alternatives, and the
  strings, `"("`, `","` and `")"`, are tokens too, literals, which need
  no declaration (RM [§3.10](reference-manual.md#310-productions)).
  The first production, the one named after the grammar, is the start
  symbol.

### 2.2 Generating the scanner and parser

```
$ pococo List.ATG
Coco/R - Compiler-Compiler (Oberon, after the C# version)
List.ATG checking +parser +scanner generated
0 errors detected
```

poCoco/R checks the grammar, and writes `ListS.Mod`, the scanner, and
`ListP.Mod`, the parser, beside it. `-o dir` writes them elsewhere
(RM [§2.2](reference-manual.md#22-options)).

### 2.3 A main module

<!-- file: examples/first/ListMain.Mod -->
```oberon
MODULE ListMain;
(* listmain file: says "ok" if file holds a list; if not, its errors go
   to standard error and the status is 1 *)
IMPORT Args, Out, Err, ListS, ListP;
VAR name: ARRAY 256 OF CHAR; b: ListS.Buffer; p: ListP.Parser;
BEGIN
  Args.Get(1, name); b := ListS.OpenFile(name);
  IF b = NIL THEN Err.String("cannot read "); Err.String(name); Err.Ln; HALT(2) END;
  p := ListP.NewParser(ListS.NewScanner(b));
  p.errors.fileName := ListS.NewString(name);
  p.Parse;
  IF p.errors.count = 0 THEN Out.String("ok"); Out.Ln ELSE HALT(1) END
END ListMain.
```

`OpenFile` reads the whole file into a buffer, or returns `NIL` if it
cannot. `NewScanner` makes a scanner that reads the buffer, and
`NewParser` a parser that reads the scanner's tokens. Setting
`p.errors.fileName` puts the file's name at the start of each message.
`Parse` parses the input from the start symbol to its end, and
`p.errors.count` says how many errors it found.

### 2.4 Compiling and running

```
$ poc -o listmain ListMain.Mod
$ ./listmain good.txt
ok
```

poc compiles `ListS.Mod` and `ListP.Mod` too, as `ListMain` imports
them. On `bad.txt`,

<!-- file: examples/first/bad.txt -->
```
(1, (* a comment *)
 (a b2), 42
```

the parser reports

<!-- file: examples/first/expected-bad.txt -->
```
examples/first/bad.txt:2:5: (pos 24) ')' expected
```

at line 2, column 5, which is byte 24 of the file: after `a`, the
list must go on with `,` or end with `)`. The other error, the missing
`)` at the end, is not reported: after an error, the parser reports
the next only when it has got back in step with the input, which
chapter 6 shows how to help it do. The messages and what each means
are in RM [§8](reference-manual.md#8-messages); a syntax error's in
RM [§5.4](reference-manual.md#54-syntax-errors).

### 2.5 What poCoco/R checks

poCoco/R checks that the grammar is complete (each name used is defined,
each production can be reached and can end) and that it is LL(1): that
the parser can always choose what to do by looking at the next token
alone. What it finds goes to standard error, as errors, which stop it
writing the modules, or warnings, which do not (RM
[§3.16](reference-manual.md#316-ll1-and-the-grammar-checks)). Chapter 7
shows a grammar that is not LL(1), and what to do about it.

## 3. The scanner on its own

The scanner can be used without the parser, to split text into
tokens. A grammar still needs productions, but its main module need
not import the parser.

<!-- file: examples/scanner/Lex.ATG -->
```
COMPILER Lex
(* A scanner used on its own: LexMain calls LexS's Scan and prints each
   token. The parser, which pococo generates too, is not used. *)
CHARACTERS
  letter = 'a' .. 'z' + 'A' .. 'Z'.
  digit = '0' .. '9'.
  noQuote = ANY - '"' - '\n'.
TOKENS
  ident = letter { letter | digit }.
  number = digit { digit } [ "." digit { digit } ].
  string = '"' { noQuote } '"'.
COMMENTS FROM "(*" TO "*)" NESTED
COMMENTS FROM "--" TO '\n'
IGNORE '\t' + '\r' + '\n'
PRODUCTIONS
  Lex = { ident | number | string | "+" | "-" | ":=" | "(" | ")" }.
END Lex.
```

- `ANY - '"' - '\n'` is every character but a quote and a line end (RM
  [§3.13](reference-manual.md#313-any)), so a string is a quote, any
  characters on the same line, and a quote.
- A number may have a fraction: `"."` in a token is the character
  `.`.
- There are two kinds of comment: `(* ... *)`, which nest, and `--` to
  the end of the line.
- The literals, `"+"` to `")"`, need only be used in a production to
  become tokens.

poCoco/R warns `Lex deletable`: the start symbol can match nothing, so
an empty input is a correct one. That is what is meant here.

<!-- file: examples/scanner/LexMain.Mod -->
```oberon
MODULE LexMain;
(* lexmain file: prints the tokens of file, one to a line, with their
   line, column and kind *)
IMPORT Args, Out, Err, LexS;
VAR name: ARRAY 256 OF CHAR; b: LexS.Buffer; s: LexS.Scanner; t: LexS.Token;
BEGIN
  Args.Get(1, name); b := LexS.OpenFile(name);
  IF b = NIL THEN Err.String("cannot read "); Err.String(name); Err.Ln; HALT(2) END;
  s := LexS.NewScanner(b);
  s.errors.fileName := LexS.NewString(name);
  REPEAT
    t := s.Scan();
    Out.Int(t.line, 0); Out.Char(":"); Out.Int(t.col, 0); Out.Char(" ");
    CASE t.kind OF
    | LexS.EOFSym: Out.String("end")
    | LexS.identSym: Out.String("name ")
    | LexS.numberSym: Out.String("number ")
    | LexS.stringSym: Out.String("string ")
    | LexS.maxT: Out.String("unknown ")
    ELSE Out.String("symbol ")
    END;
    Out.String(t.val^); Out.Ln
  UNTIL t.kind = LexS.EOFSym;
  IF s.errors.count > 0 THEN HALT(1) END
END LexMain.
```

`Scan` returns the next token: its `kind`, a number; its `line` and
`col`; and `val`, its text. The scanner module has a constant for each
named token, the name with `Sym` after it, `identSym`, and `EOFSym`
for the end of the input. Literals have kinds but no names. A
character that begins no token gives a token of kind `maxT` (RM
[§4.2](reference-manual.md#42-constants-and-types)). On

<!-- file: examples/scanner/in.txt -->
```
-- a line comment
total := (price + 2.50) - "a string" (* (* nested *) comment *)
x1 ? y
```

it prints

<!-- file: examples/scanner/expected-in.txt -->
```
2:1 name total
2:7 symbol :=
2:10 symbol (
2:11 name price
2:17 symbol +
2:19 number 2.50
2:23 symbol )
2:25 symbol -
2:27 string "a string"
3:1 name x1
3:4 unknown ?
3:6 name y
4:1 end
```

The scanner reports one error of its own, a comment the end of the
input cuts off, through its `errors`:

<!-- file: examples/scanner/expected-open.txt -->
```
1:1 name a
examples/scanner/open.txt:1:3: (pos 2) comment not closed
3:1 end
```

The scanner reads on as long as some token could still match, and
takes the longest (RM
[§4.4](reference-manual.md#44-line-ends-longest-match-comments)): `x1`
is one name, not `x` and `1`. `Peek` and `ResetPeek` look at the
tokens ahead without taking them (RM
[§4.3](reference-manual.md#43-procedures)); chapter 7 uses them.

## 4. Attributes and actions: a calculator

### 4.1 The grammar

A parser that only checks its input is seldom enough. This one
computes: it prints the value of each expression ended by `;`.

<!-- file: examples/calc/Calc.ATG -->
```
COMPILER Calc
(* A calculator: each expression ended by ";" is printed. It shows the
   parser's sections (PLAN.md D3.5): GLOBAL for module-level
   declarations and FIELDS for the parser's own state. *)
IMPORT Out;
GLOBAL
  CONST maxNumber = 1000000;
FIELDS
  results*: LONGINT;  (* the values printed *)
CHARACTERS
  digit = "0123456789".
  eol = '\n'.
  cr = CHR(13).
TOKENS
  number = digit {digit}.
COMMENTS FROM "(*" TO "*)" NESTED
IGNORE eol + cr + '\t' + CHR(32)
PRODUCTIONS
  Calc                    (. VAR v: LONGINT; .)
  =                       (. p.results := 0 .)
    { Expr <v>            (. Out.Int(v, 0); Out.Ln; INC(p.results) .)
      ";" }.
  Expr <VAR v: LONGINT>   (. VAR w: LONGINT; .)
  = Term <v> { "+" Term <w> (. v := v + w .) | "-" Term <w> (. v := v - w .) }.
  Term <VAR v: LONGINT>   (. VAR w: LONGINT; .)
  = Factor <v> { "*" Factor <w> (. v := v * w .) }.
  Factor <VAR v: LONGINT> (. VAR i: INTEGER; .)
  = number                (. v := 0; i := 0;
                             WHILE t.val[i] # 0X DO v := v * 10 + ORD(t.val[i]) - ORD("0"); INC(i) END;
                             IF v > maxNumber THEN SemErr("number too large") END .)
  | "(" Expr <v> ")".
END Calc.
```

### 4.2 Productions become procedures

Each production becomes a procedure of the parser, and each use of a
production a call of it:

- **Attributes**, in `<...>`, are its parameters. `Expr <VAR v:
  LONGINT>` declares a VAR parameter, through which `Expr` returns the
  value of the expression, and `Expr <v>` passes the variable `v` (RM
  [§3.11](reference-manual.md#311-attributes)).
- **Semantic actions**, in `(. ... .)`, are Oberon statements, run
  when the parser gets to them (RM
  [§3.12](reference-manual.md#312-semantic-actions)). An action right
  after the production's name, before the `=`, holds its local
  declarations: `(. VAR w: LONGINT; .)`.
- In an action, `t` is the token just recognized, and `t.val^` its
  text: after `number`, the digits. `SemErr(msg)` reports an error at
  `t`. The other names an action can use are in RM
  [§5.3](reference-manual.md#53-inside-parse-what-actions-can-use).

So `Expr` calls `Term` for the first operand, and then, for each `+`
or `-`, `Term` again for the next one, adding or subtracting it.

### 4.3 Oberon for the parser: IMPORT, GLOBAL, FIELDS

After the grammar's name come Oberon declarations for the parser
module (RM
[§3.3](reference-manual.md#33-the-parsers-oberon-import-declarations-global-fields)):

- `IMPORT` adds modules to the parser's imports: here `Out`, to print.
- Declarations after it (constants, types, variables, procedures) go
  inside `Parse`, beside the productions, where the actions can use
  them; chapter 5 has one.
- `GLOBAL` holds declarations for the module itself, outside `Parse`:
  `maxNumber` here.
- `FIELDS` adds fields to the parser's record: `results` is how many
  values were printed, which the main module can read after `Parse`.
  An action reaches the parser as `p`: `INC(p.results)`.

### 4.4 Running it

The main module, `CalcMain.Mod`, is `ListMain` with the names
changed, and reads standard input when it is given no file (4.5). On

<!-- file: examples/calc/in.txt -->
```
1 + 2 * 3;
(* c (* n *) *) (10 - 4) * 7;
```

it prints

<!-- file: examples/calc/expected.txt -->
```
7
42
```

and on `bad.txt`, which has two syntax errors,

<!-- file: examples/calc/expected-bad.txt -->
```
examples/calc/bad.txt:1:5: (pos 4) invalid Factor
1
examples/calc/bad.txt:2:7: (pos 12) ')' expected
6
4
```

`invalid Factor` means that no alternative of `Factor` can start with
the token found, `;`. The parser goes on after it, with `v` as it
was, so it prints values for the lines with errors too: a compiler
would check `p.errors.count` before using what it computed.

### 4.5 Reading standard input

`OpenFile` reads all of a file before the scanner starts, and cannot
read a pipe. `OpenInput` gives a buffer that reads standard input as
the scanner asks for it, a line at a time, so `calcmain` with no file
works on a pipe and at a terminal:

<!-- file: examples/calc/CalcMain.Mod -->
```oberon
  IF Args.argc > 1 THEN
    Args.Get(1, name); b := CalcS.OpenFile(name);
    IF b = NIL THEN Err.String("calcmain: cannot read "); Err.String(name); Err.Ln; HALT(2) END
  ELSE
    b := CalcS.OpenInput()
  END;
```

Typed at a terminal, `1 + 2;` prints `3` as soon as the line is
entered. The parser always reads one token ahead, so an action runs
when the token after it has been read: here the `;` that ends `Expr`.
Messages about standard input have no file name, as `errors.fileName`
is left NIL.

To read from anything else, a socket or a file a part at a time,
extend `CalcS.Source`, override its `Read`, and open the buffer with
`CalcS.OpenSource`; `tests/UniTest.Mod` has one that reads a file a
few bytes at a time. The buffer keeps what it has read, so tokens'
positions and `GetString` work as with a file (RM
[§4.3](reference-manual.md#43-procedures)).

### 4.6 Mistakes in the actions

poCoco/R does not compile the actions; poc does, in `CalcP.Mod`, and
names its lines. To have poc's messages name the grammar's lines,
generate the parser with `-lines`, which marks the grammar's code in
it with comments, and pass the messages through `pococo -map`:

```
$ pococo -lines Calc.ATG
$ poc -o calcmain CalcMain.Mod 2>&1 | pococo -map
```

With `results` misspelt in `Calc`'s action, and two mistakes in
`Factor`'s, it gives

<!-- file: tests/expected-lines.txt -->
```
Calc.ATG:21:58: error: undeclared field or type-bound procedure: resultz
Calc.ATG:30:37: error: undeclared identifier: maxNumbr
Calc.ATG:30:83: error: undeclared identifier: w
3 error(s) in imported module CalcP
```

Run it in the directory where `pococo` and poc ran, as it opens the
files the messages name (RM
[§2.7](reference-manual.md#27-the-compilers-messages-about-the-grammars-code--lines-and--map)).

## 5. Reporting errors your own way

The parser reports errors through its `errors`, an object of type
`XP.Errors`, which writes them to standard error as
`file:line:col: (pos N) message`. To report them another way, extend
the type and override `Error` and `Warning`, the two procedures every
message goes through (RM
[§5.2](reference-manual.md#52-constants-types-and-procedures)).

This grammar reads settings, `name = value;`. A setting given twice
is an error, reported with `SemErr`, and a value of 0 a warning, with
`Warning`. The list of names is in the declarations after `IMPORT`,
inside `Parse`, so each parse has its own, and `Add` can call
`SemErr`.

<!-- file: examples/errors/Conf.ATG -->
```
COMPILER Conf
(* Settings, name = value; one to a line. A name given twice is an
   error, and a value of 0 a warning. ConfMain reports them its own
   way. *)
IMPORT Out;
  VAR names: ARRAY 64 OF ARRAY 32 OF CHAR; n: INTEGER;

  PROCEDURE Add(name: ARRAY OF CHAR);
    VAR i: INTEGER;
  BEGIN
    i := 0; WHILE (i < n) & (names[i] # name) DO INC(i) END;
    IF i < n THEN SemErr("setting given twice")
    ELSIF n < LEN(names) THEN COPY(name, names[n]); INC(n)
    END
  END Add;
FIELDS
  settings*: INTEGER;
CHARACTERS
  letter = 'a' .. 'z' + 'A' .. 'Z' + '_'.
  digit = '0' .. '9'.
TOKENS
  ident = letter { letter | digit }.
  number = digit { digit }.
COMMENTS FROM "#" TO '\n'
IGNORE '\t' + '\r' + '\n'
PRODUCTIONS
  Conf =                 (. n := 0 .)
    { Setting }          (. p.settings := n .)
    .
  Setting = ident        (. Add(t.val^) .)
    "=" number           (. IF t.val^ = "0" THEN Warning("value is 0") END .)
    ";".
END Conf.
```

The main module reports each message on standard output as `line L,
column C: message`, and counts the warnings, which `Errors` does not:

<!-- file: examples/errors/ConfMain.Mod -->
```oberon
TYPE
  Errors = POINTER TO ErrorsDesc;
  ErrorsDesc = RECORD (ConfP.ErrorsDesc)
    warnings: LONGINT
  END;
```

<!-- file: examples/errors/ConfMain.Mod -->
```oberon
PROCEDURE (e: Errors) Error*(line, col, pos: LONGINT; msg: ARRAY OF CHAR);
BEGIN
  Report(line, col, "", msg); INC(e.count)
END Error;

PROCEDURE (e: Errors) Warning*(line, col, pos: LONGINT; msg: ARRAY OF CHAR);
BEGIN
  Report(line, col, "warning: ", msg); INC(e.warnings)
END Warning;
```

`Error` must count the error in `count`, as the one it replaces does.
The main module gives the parser and the scanner the new object
before `Parse`, so the scanner's errors come to it too:

<!-- file: examples/errors/ConfMain.Mod -->
```oberon
  p := ConfP.NewParser(ConfS.NewScanner(b));
  NEW(e); e.count := 0; e.warnings := 0; e.fileName := NIL;
  p.errors := e; p.scanner.errors := e;
  p.Parse;
```

On

<!-- file: examples/errors/bad.txt -->
```
width = 80;
height = 0;   # a warning
width = 72;   # an error: given twice
depth 3;      # a syntax error
```

it prints

<!-- file: examples/errors/expected-bad.txt -->
```
line 2, column 10: warning: value is 0
line 3, column 1: setting given twice
line 4, column 7: '=' expected
3 settings, 2 errors, 1 warnings
```

The three settings are `width`, `height` and `depth`, whose name was
read before the error. Syntax errors come through `Error` too: the
parser's `SynErr` makes the message, `'=' expected`, and passes it on.

## 6. Error recovery: SYNC and WEAK

After a syntax error the parser must get back in step with the input
before it can find the next error. Two marks in the grammar help it
(RM [§3.14](reference-manual.md#314-error-recovery-sync-and-weak)):

- `SYNC` marks a place, such as the start of a statement, where the
  parser, if the next token cannot come there, skips tokens until one
  that can.
- `WEAK` marks a token that is often left out or mistyped, such as a
  `;` between statements: if it is missing, the parser reports it and
  goes on with what comes next.

This grammar has assignments, `x = e;`, and `print e;`, and ends with
`end`. The variables are in the declarations, as in chapter 5.

<!-- file: examples/recovery/Prog.ATG -->
```
PRODUCTIONS
  Prog =                       (. n := 0 .)
    { Stat SYNC } "end".
  Stat                         (. VAR i: INTEGER; v: LONGINT; .)
  = ident                      (. i := Find(t.val^) .)
    "=" Expr <v> WEAK ";"      (. IF i < n THEN values[i] := v END .)
  | "print" Expr <v> WEAK ";"  (. Out.Int(v, 0); Out.Ln .).
```

On a program with three errors,

<!-- file: examples/recovery/bad.txt -->
```
a = 6
b = a + 1;
print a + b;
c = = 3;
print b - 2;
x y z;
print a;
end
```

it reports each of them, and runs the statements that have none:

<!-- file: examples/recovery/expected-bad.txt -->
```
examples/recovery/bad.txt:2:1: (pos 6) ';' expected
13
examples/recovery/bad.txt:4:5: (pos 34) invalid Term
5
examples/recovery/bad.txt:6:3: (pos 54) '=' expected
6
```

- The `;` missing after `a = 6` is weak, so the parser reports it and
  goes on with `b`, which can start a statement: the assignment is
  done, and `print a + b` prints 13.
- `c = = 3;` has no expression after the first `=`. The parser reports
  `invalid Term`. The `;` is weak and `=` is not it, so the parser
  skips `= 3 ;` to `print`, a token that can follow the `;`, and
  `print b - 2` prints 5. The second message, `';' expected`, is not
  given, as it comes too soon after the first.
- In `x y z;` the `=` is missing; the parser gets back in step at
  `print a` in the same way.

The `SYNC` at the end of the loop's body skips, after a statement, to
a token that can start another statement or follow the loop: `ident`,
`print`, `end` or the end of the file. Here the `WEAK`s leave it
nothing to skip, but either is enough for this program: with plain
`";"`, the `SYNC` skips `= 3 ;` and `z ;`. Without either, the same
program gives only the first two errors and prints only 13: after
`invalid Term` the parser does not get back in step, and the
statements after it do not run.

Put `SYNC` where the language has tokens that are seldom missing and
easy to find again, such as between statements or declarations, and
`WEAK` on separators. Only tokens can be weak. In an iteration, put
`SYNC` at the end of the body, as here: at its start, `{ SYNC Stat }`,
it never skips, as the parser enters the body only at a token that
can start `Stat`.

§14.5 puts `SYNC` in a larger grammar, C's, and shows where it skips.

## 7. LL(1) conflicts and resolvers

### 7.1 The conflict

poCoco/R's parsers choose between alternatives by the next token alone.
When two alternatives can start with the same token, the grammar is
not LL(1), and poCoco/R warns. This grammar has statements of three
kinds:

- `type T;` declares `T` as the name of a type;
- `L:` is a label;
- `x = e;` is an assignment, in which `(T) e` converts `e` to the type
  `T`.

A label and an assignment both start with a name, and a conversion
and an expression in parentheses both start with `(`. Without help,
poCoco/R says:

```
Res.ATG:46:5: (pos 1363) warning: LL1 warning in Stat: ident is start of several alternatives
Res.ATG:53:5: (pos 1623) warning: LL1 warning in Term: "(" is start of several alternatives
```

and the parser would always take the first alternative. Often the
grammar can be rewritten so that the alternatives differ, by moving
what they start with in front of them (RM
[§8.2.3](reference-manual.md#82-the-grammar-analysis)). When it
cannot, or should not, a resolver decides.

### 7.2 Resolvers

A resolver, `IF ( condition )` at the start of an alternative, makes
the parser take that alternative when the condition, an Oberon
expression, is TRUE (RM [§3.15](reference-manual.md#315-resolvers)):

<!-- file: examples/resolvers/Res.ATG -->
```
  Stat
  = "type" ident                  (. IF n < LEN(types) THEN COPY(t.val^, types[n]); INC(n) END .)
    ";"
  | IF (IsLabel())
    ident                         (. Out.String("label "); Out.String(t.val^); Out.Ln .)
    ":"
  | ident                         (. Out.String("assign to "); Out.String(t.val^); Out.Ln .)
    "=" Expr ";".
  Expr = Term { "+" Term }.
  Term
  = IF (IsCast())
    "(" ident                     (. Out.String("  convert to "); Out.String(t.val^); Out.Ln .)
    ")" Term
  | "(" Expr ")"
  | ident                         (. Out.String("  name "); Out.String(t.val^); Out.Ln .)
  | number.
```

The conditions are procedures in the grammar's declarations. In
them, `la` is the next token, the one the parser has not yet taken,
and `scanner.Peek()` returns the tokens after it, one at a time;
`scanner.ResetPeek` starts again after `la`. A label is a name
followed by `:`:

<!-- file: examples/resolvers/Res.ATG -->
```
  PROCEDURE IsLabel(): BOOLEAN;
    VAR x: ResS.Token;
  BEGIN
    scanner.ResetPeek; x := scanner.Peek();
    RETURN (la.kind = identSym) & (x.val^ = ":")
  END IsLabel;
```

A conversion is `(` followed by the name of a type, which only the
names declared so far can tell, so `IsCast` looks in them:

<!-- file: examples/resolvers/Res.ATG -->
```
  PROCEDURE IsCast(): BOOLEAN;
    VAR x: ResS.Token;
  BEGIN
    scanner.ResetPeek; x := scanner.Peek();
    RETURN (la.val^ = "(") & (x.kind = identSym) & IsType(x.val^)
  END IsCast;
```

On

<!-- file: examples/resolvers/in.txt -->
```
type Real;
start:
x = (Real) y + (z) + 1;
again: y = ((Real) 2);
```

the parser prints

<!-- file: examples/resolvers/expected-in.txt -->
```
label start
assign to x
  convert to Real
  name y
  name z
label again
assign to y
  convert to Real
```

`(z)` is an expression in parentheses, as `z` is no type. poCoco/R
checks resolvers too: one where there is no conflict, or after the
alternative it competes with, gives a warning (RM
[§8.2.5](reference-manual.md#82-the-grammar-analysis)).

## 8. CONTEXT tokens

Sometimes a token can only be told from another by what follows it.
In this language `1..23` is a number, `..` and a number, but `4.5` is
a real number: after digits, a `.` starts a real unless another `.`
follows. `CONTEXT` says so (RM [§3.6](reference-manual.md#36-tokens)):

<!-- file: examples/context/Ctx.ATG -->
```
TOKENS
  number = digit {digit} | digit {digit} CONTEXT("..").
  real = digit {digit} "." {digit}.
```

`digit {digit} CONTEXT("..")` is digits followed by `..`, where the
`..` is not part of the token: the scanner looks at it, then gives
back the digits alone. On

<!-- file: examples/context/in.txt -->
```
1..23 4.5
100..7
```

the parser prints

<!-- file: examples/context/expected.txt -->
```
number 1
..
number 23
real 4.5
number 100
..
number 7
```

## 9. Ignoring case

`IGNORECASE`, after the parser's declarations and before
`CHARACTERS`, makes the scanner ignore case: `"begin"` matches
`BEGIN` and `Begin`, and the set `'a' .. 'z'` matches capitals too.
A token's text is as written (RM
[§3.4](reference-manual.md#34-ignorecase)).

<!-- file: examples/ignorecase/Case.ATG -->
```
IGNORECASE
CHARACTERS
  letter = 'a' .. 'z'.
TOKENS
  ident = letter { letter }.
IGNORE '\t' + '\r' + '\n'
PRODUCTIONS
  Case = "begin" { "print" ident (. Out.String(t.val^); Out.Ln .)
                   ";" }
         "end".
```

On

<!-- file: examples/ignorecase/in.txt -->
```
BEGIN
  print Hello;
  PRINT World;
  Print mIxEd;
End
```

it prints

<!-- file: examples/ignorecase/expected-in.txt -->
```
Hello
World
mIxEd
```

## 10. A parser run from an action: include files

Each scanner and parser keeps its state in its own record, so a
program can have several at once, and an action can make a new parser
and run it (RM
[§5.6](reference-manual.md#56-several-scanners-and-parsers-at-once)).
This example is the calculator of chapter 4 with a statement
`include "file";`, whose action parses the file with a parser of its
own, to its end, and then lets the first go on.

<!-- file: examples/include/Incl.ATG -->
```
  Include                 (. VAR name, path: ARRAY 256 OF CHAR; i: LONGINT; q: Parser; b: InclS.Buffer; .)
  = "include" string      (. i := 1; WHILE t.val[i] # '"' DO name[i-1] := t.val[i]; INC(i) END;
                             name[i-1] := 0X;
                             IF p.depth >= maxDepth THEN SemErr("includes nested too deeply")
                             ELSE
                               Path(p.errors.fileName^, name, path);
                               b := InclS.OpenFile(path);
                               IF b = NIL THEN SemErr("cannot read the file")
                               ELSE
                                 q := NewParser(InclS.NewScanner(b));
                                 q.errors.fileName := InclS.NewString(path);
                                 q.depth := p.depth + 1;
                                 q.Parse;  (* to the end of the file, while p waits at la *)
                                 INC(p.errors.count, q.errors.count)
                               END
                             END .)
    ";".
```

- The action takes the name out of the string, without its quotes,
  and finds the file beside the one that includes it, with `Path`,
  a procedure in `GLOBAL`.
- `NewParser` makes the new parser, `q`; inside the parser module, its
  procedures are named without the module.
- `depth`, a field from `FIELDS`, stops an include of a file by
  itself from going on for ever.
- `q`'s errors are counted in `p`'s, so the main module sees them all.

`main.txt` includes `sub.txt`, which includes `subsub.txt`:

<!-- file: examples/include/main.txt -->
```
1 + 2;
include "sub.txt";
3 * 4;
```

<!-- file: examples/include/expected-main.txt -->
```
3
10
100
end of examples/include/subsub.txt, results: 1
20
end of examples/include/sub.txt, results: 2
12
end of examples/include/main.txt, results: 2
```

## 11. A larger example: Taste

Taste is the example compiler of Coco/R for C#, ported: a small
language with integer and boolean variables, procedures, `if`,
`while`, `read` and `write`, compiled to the code of a stack machine,
which it then runs.

<!-- file: examples/taste/Test.TAS -->
```
program Test {
	int i;
	
	void Foo() {
		int a, b, max;
		read a; read b;
		if (a > b) max = a; else max = b;
		write max;
	}
```

`taste prog.TAS [input]` compiles a program, lists its code, and runs
it, its `read` statements reading `input`, or standard input. It has
three parts: the grammar, `Taste.ATG`; the code generator and
interpreter, `CodeGen.Mod`; and the main module, `TasteMain.Mod`.

### 11.1 The symbol table, in the grammar's declarations

The symbol table, which records each declared name, is in the
declarations after `IMPORT`, so it is inside `Parse` and can report
with `SemErr`, and each parse has a table of its own. `NewObj` enters
a name in the current scope:

<!-- file: examples/taste/Taste.ATG -->
```
  (* A new object in the current scope *)
  PROCEDURE NewObj(name: TasteS.String; kind, type: INTEGER): Obj;
    VAR p, last, obj: Obj;
  BEGIN
    NEW(obj); obj.name := name; obj.kind := kind; obj.type := type;
    obj.level := curLevel;
    p := topScope.locals; last := NIL;
    WHILE p # NIL DO
      IF p.name^ = name^ THEN SemErr("name declared twice") END;
      last := p; p := p.next
    END;
    IF last = NIL THEN topScope.locals := obj ELSE last.next := obj END;
    IF kind = var THEN obj.adr := topScope.nextAdr; INC(topScope.nextAdr) END;
    RETURN obj
  END NewObj;
```

### 11.2 The code generator, in a field

The code generator is a module of its own, `CodeGen`, which the
grammar imports. The parser is given one in a field,

<!-- file: examples/taste/Taste.ATG -->
```
FIELDS
  gen*: CodeGen.Generator;  (* the code generator, given by the caller *)
```

which the actions call to emit code, and which the main module keeps
after the parse, to list the code and run it:

<!-- file: examples/taste/TasteMain.Mod -->
```oberon
  p := TasteP.NewParser(TasteS.NewScanner(b));
  p.errors.fileName := TasteS.NewString(name);
  p.gen := CodeGen.New();
  p.Parse;
  IF p.errors.count > 0 THEN HALT(1) END;
  p.gen.Decode;
  IF ~p.gen.Interpret(in) THEN HALT(1) END
```

### 11.3 The productions

A procedure declaration shows attributes, the symbol table and the
code generator together. `Ident<name>` returns the name's text; the
actions enter it, open a scope for the procedure's locals, emit its
entry, and, at its end, patch the entry with the number of locals,
known only then:

<!-- file: examples/taste/Taste.ATG -->
```
ProcDecl                 (. VAR name: TasteS.String; obj: Obj; adr: INTEGER; .)
= "void"
  Ident<name>            (. obj := NewObj(name, proc, undef); obj.adr := p.gen.pc;
                            IF name^ = "Main" THEN p.gen.progStart := p.gen.pc END;
                            OpenScope .)
  "(" ")"
  "{"                    (. p.gen.Emit2(CodeGen.enter, 0); adr := p.gen.pc - 2 .)
  { VarDecl | Stat }
  "}"                    (. p.gen.Emit(CodeGen.leave); p.gen.Emit(CodeGen.ret);
                            p.gen.Patch(adr, topScope.nextAdr);
                            CloseScope .).
```

The start symbol opens the global scope, and at the end checks what
can only be checked then:

<!-- file: examples/taste/Taste.ATG -->
```
Taste                    (. VAR name: TasteS.String; .)
= "program"              (. InitSymTab .)
  Ident<name>            (. OpenScope .)
  "{"
  { VarDecl | ProcDecl }
  "}"                    (. CloseScope;
                            IF p.gen.progStart = -1 THEN SemErr("main function never defined") END;
                            IF p.gen.full THEN SemErr("program too long") END .).
```

poCoco/R warns that Taste's grammar is not LL(1), at its `if`
statement's `else`: in `if (a) if (b) x = 1; else x = 2;` the `else`
could belong to either `if`. The parser gives it to the nearest, as
most languages do, so the warning is expected.

### 11.4 Its errors

`bad.TAS` has an error on each line, and Taste reports each of them,
the semantic errors from the actions and the syntax error from the
parser:

<!-- file: examples/taste/expected-errors.txt -->
```
examples/taste/bad.TAS:3:9: (pos 82) name declared twice
examples/taste/bad.TAS:8:11: (pos 165) incompatible types
examples/taste/bad.TAS:9:11: (pos 213) integer type expected
examples/taste/bad.TAS:10:8: (pos 261) boolean type expected
examples/taste/bad.TAS:11:3: (pos 307) x is undeclared
```

## 12. A real language: poc's Oberon-2

`examples/oberon2` is a parser for Oberon-2 as poc takes it: the
language of the Oberon-2 report and poc's extensions to it, the ones
section 3 of poc's Reference Guide lists. With `-strict` it reports
each extension it finds as an error, with the message `poc -strict`
gives, so it checks that a program is plain Oberon-2:

```sh
oberon2 [-strict] file ...
```

It parses, and does not check types; section 12.4 says what that
leaves out. It reads poc's own sources, and poCoco/R's, without a
message, and `make test` checks both.

### 12.1 One grammar, two languages

There is one grammar, for poc's language, and the parser has a field
that says whether to report what is poc's own:

<!-- file: examples/oberon2/Oberon2.ATG -->
```
FIELDS
  strict*: BOOLEAN;  (* report poc's extensions, as poc -strict *)
```

The main module sets it from the command line, for each file it
parses:

<!-- file: examples/oberon2/Oberon2Main.Mod -->
```oberon
    p := Oberon2P.NewParser(Oberon2S.NewScanner(b));
    p.errors.fileName := Oberon2S.NewString(arg);
    p.strict := strict;
    p.Parse;
```

Each extension is in the grammar where the syntax has it, with an
action that calls `Ext` with what it is; `Ext` reports it only if
`strict` is set. A read-only parameter, `s-`:

<!-- file: examples/oberon2/Oberon2.ATG -->
```
  ParamName
  = Ident                         (. Declare(t.val^) .)
    [ "-"                         (. Ext(t, "a read-only parameter") .)
    ].
```

and a record or array literal, `Point{x := 1, y := 2}`, reported at the
name of its type, which the action keeps before the parser reads it:

<!-- file: examples/oberon2/Oberon2.ATG -->
```
  Factor                          (. VAR start: Oberon2S.Token; .)
  =                               (. start := la .)
    Designator
    [ "{"                         (. Ext(start, "a record or array literal") .)
      Elements "}"
    ]
```

The others are the same: a variable or record field initializer, a
`CONST`, `TYPE` or `VAR` section after a procedure, an external
procedure or variable, `_` or `$` in an identifier, and a hexadecimal
constant of 16 digits above `7FFFFFFFFFFFFFFFH`.

### 12.2 A resolver in a literal

In a literal, an element may be a field's value, `x := 1`, or an
expression, as in a set, and both can begin with a name. A resolver
looks at the token after the name (chapter 7):

<!-- file: examples/oberon2/Oberon2.ATG -->
```
  Element
  = IF (IsFieldValue())
    Ident ":=" Expr
  | "[" Label { "," Label } "]" ":" Expr
  | Expr [ ".." Expr ].
```

The number `1` in a range `1..5` is followed by `..`, which the scanner
must not read as the start of a real, `1.`; a `CONTEXT` token says so
(chapter 8):

<!-- file: examples/oberon2/Oberon2.ATG -->
```
  number = digit { digit } | digit { hexDigit } 'H' | digit { digit } CONTEXT("..").
```

### 12.3 Names: a small symbol table

Some of poc's extensions are names: `HUGEINT`, `ASSERT`, `VAL` and the
unsigned types, and `SYSTEM.INT32` and its kind. They are poc's only
if the program has not declared them itself. The grammar keeps a
small symbol table, in its declarations, of the names a program
declares that are also extensions, innermost last, and a procedure's
are dropped at its `END`:

<!-- file: examples/oberon2/Oberon2.ATG -->
```
  (* A use of the unqualified name in tok, reported at at *)
  PROCEDURE CheckName(at, tok: Oberon2S.Token);
  BEGIN
    IF IsExtension(tok.val^) & ~Declared(tok.val^) THEN Ext(at, tok.val^) END
  END CheckName;
```

It also keeps the name the module imports `SYSTEM` as, so that `IMPORT
S := SYSTEM` makes `S.ADDRESS` poc's, and named as written. A program
that declares its own `HUGEINT` and `ASSERT`, and imports `SYSTEM` as
`S` (`examples/oberon2/Own.Mod`), gives two errors under `-strict`,
the second at a `VAL` outside the procedure that declared its own:

<!-- file: examples/oberon2/expected.txt -->
```
== Own -strict
examples/oberon2/Own.Mod:12:6: (pos 231) S.ADDRESS is not in the Oberon-2 report (-strict)
examples/oberon2/Own.Mod:27:10: (pos 467) VAL is not in the Oberon-2 report (-strict)
status 1
```

Each error is where poc reports it, so the two can be compared line
for line; poc reports a result type at the `:` before it, so
`Qualident` takes the token to report at:

<!-- file: examples/oberon2/Oberon2.ATG -->
```
  FormalPars                      (. VAR colon: Oberon2S.Token; .)
  = "(" [ FPSection { ";" FPSection } ] ")"
    [ ":"                         (. colon := t .)
      Qualident <colon>           (* poc reports a result type at the ":" *)
    ].
```

### 12.4 What it does not check

Some of poc's extensions are not syntax, and depend on types or
values, which a parser does not know: an integer constant too large
for `LONGINT`, a set element above `MAX(SET)`, indexing a string
constant or taking its `LEN`, assigning an array of another type,
`ORD` of a `SET`, comparing `SYSTEM.PTR` with another pointer type,
and the address of an external procedure. `oberon2 -strict` does not
report them; `poc -strict` does.

poc reports some of the others only when its parser has found no
error, so on a file with a read-only parameter, say, it may report
fewer than `oberon2 -strict`, which reports every one it finds.

### 12.5 Its tests

`examples/oberon2` has a module with no extension, `Plain.Mod`; one
for those poc's parser finds, `Syntax.Mod`; external declarations and
literals, `Foreign.Mod`; the names, `Names.Mod`; a program's own
names, `Own.Mod`; errors of syntax, `Bad.Mod`; and errors it gets
past, `Recover.Mod` (§12.6). `make test` runs
each with and without `-strict`, and checks the output against
`expected.txt`, which agrees with `poc -strict`. It then parses
poCoco/R's sources and, if it finds them, poc's, in `../Peaseblossom/src`
or the directory `make test POCSRC=dir` names, which must give no
message.

### 12.6 Error recovery

Like `c` (§14.5), `oberon2` has `SYNC`s, so that after a syntax error
it gets back in step and finds the errors after it. One follows each
declaration in a `CONST`, `TYPE` or `VAR` section, one each section or
procedure, and one each statement:

<!-- file: examples/oberon2/Oberon2.ATG -->
```
  StatementSeq = Statement SYNC { ";" Statement SYNC }.
```

After a statement the parser skips to a `;`, or to a token that can
end the sequence, such as `END`, `ELSE` or `UNTIL`. A statement can be
empty, so in `j := 3 4;` the error is the `SYNC`'s own, at the `4`:
`this symbol not expected in StatementSeq`.

Two more are not in an iteration, so they can skip as soon as the
parser reaches them: one in front of a module's declarations, and one
in front of a procedure's:

<!-- file: examples/oberon2/Oberon2.ATG -->
```
    ";" [ ImportList ] SYNC DeclSeq
```

There it skips to a token that can start a declaration, or `BEGIN` or
`END`, so an error in the `IMPORT` list or in a procedure's heading
does not lose what follows.

`Recover.Mod` has thirteen errors, and `oberon2` reports each; without
the `SYNC`s it reports only the first, in the `IMPORT` list. On modules
with two errors at least four lines apart, it found the second in 290
of 328, where it found 122; on 2,784 modules with one token deleted,
doubled or replaced, it gave 3,750 messages, where it gave 2,776. Most
of the pairs it still misses have an `END` too many or too few, as
when a `RECORD` is lost: the module then ends at the wrong `END`, and
as the grammar does not ask for the end of the file after it
(`$checkEOF=false`), the rest is not read.

## 13. A syntax tree: Taste again

`examples/ast` is Coco/R's AST example, ported from its Java: the
Taste language of chapter 11, parsed into an abstract syntax tree,
which is then printed. Where chapter 11 generates code as it parses,
this grammar only builds the tree; whatever is to be done with the
program, a compiler's later passes, say, works on the tree.

`ast prog.TAS` prints the tree of each procedure of the program, and
then how many errors it found, and its output is the Java example's,
line for line. It has three parts: the grammar, `Taste.ATG`; the tree,
`AST.Mod`; and the main module, `TasteMain.Mod`.

### 13.1 The tree, in a module of its own

`AST.Mod` has a record for each kind of node: an abstract `Node`;
the declared objects, `Obj`, and its extensions `Var` and `Proc`; the
expressions, `Expr` and its extensions; and the statements, `Stat`
and its extensions. Each has a type-bound procedure `Dump`, which
prints it. A statement's `Dump` begins with the `Stat`'s, which
indents it, and an `if` prints its condition and then its statement,
nested one level deeper:

<!-- file: examples/ast/AST.Mod -->
```oberon
PROCEDURE NewIf*(e: Expr; stat: Stat): If;
  VAR s: If;
BEGIN NEW(s); s.cond := e; s.stat := stat; RETURN s
END NewIf;

PROCEDURE (s: If) Dump*;
BEGIN
  s.Dump^; Out.String("if "); DumpNode(s.cond); Out.Ln; DumpNested(s.stat)
END Dump;
```

The tree does not import the generated modules, so it has a string
type of its own, `AST.String`, and the grammar copies each name into
one.

### 13.2 Building it with output attributes

Each production gives the node it builds in an output attribute, a
`VAR` parameter of its procedure. A statement builds the node of its
kind; for an `if`, the statement after the condition comes back in
`s`, and the node for the whole `if` then replaces it, and the one for
an `else` replaces that:

<!-- file: examples/ast/Taste.ATG -->
```
| "if"
  "(" Expr<e> ")"
  Stat<s>                (. s := AST.NewIf(e, s) .)
  [ "else" Stat<s2>      (. s := AST.NewIfElse(s, s2) .)
  ]
```

An expression builds its tree from the left, each operator making a
node of the expression so far and the next operand:

<!-- file: examples/ast/Taste.ATG -->
```
SimExpr<VAR e: AST.Expr> (. VAR op: INTEGER; e2: AST.Expr; .)
= Term<e>
  { AddOp<op>
    Term<e2>             (. e := AST.NewBinExpr(e, op, e2) .)
  }.
```

The attribute can be a field: a procedure's block goes straight into
its `Proc`, with `Block<curProc.block>`. At the end, the start symbol
prints the tree of each procedure of the program.

### 13.3 Errors from the tree's procedures

In Java, a `Proc` reports a name declared twice, and one not
declared, through the parser it is given. `AST.Mod` knows nothing of
the parser: `Add` returns how many objects of the same name the
procedure has already, and `Find` returns `NIL` for a name it does not
find. The grammar's declarations turn those into errors with
`SemErr`, and give an undeclared name an object `_undef`, as the Java
does, so that the tree is whole:

<!-- file: examples/ast/Taste.ATG -->
```
  (* The object called name, or an object "_undef" if there is none *)
  PROCEDURE Find(name: AST.String): AST.Obj;
    VAR obj: AST.Obj;
  BEGIN
    obj := curProc.Find(name^);
    IF obj = NIL THEN
      Report(name, " undeclared"); obj := AST.NewObj("_undef", AST.int)
    END;
    RETURN obj
  END Find;
```

### 13.4 Its output and its tests

For Taste's test program, `Test.TAS`, it prints

<!-- file: examples/ast/expected.txt -->
```
Proc Foo
Block(
  read a
  read b
  if a GTR b
    max = a
  else 
    max = b
  write max
)
```

and so on for `SumUp` and `Main`, and then `0 errors detected`, as the
Java does; `make test` checks the whole of it. `bad.TAS` has names
declared twice and names not declared, and gives the Java's messages
and tree; `syntax.TAS` has syntax errors and a number too large,
where the Java stops with an exception, and poCoco/R's prints what it
could parse, leaving out the parts the errors left out. Unlike the
Java, `ast` ends with status 1 when it finds errors.

## 14. Resolvers that ask a symbol table: C

`examples/c` is Coco/R's grammar of ANSI C 89, `C/C.atg`, ported.
C cannot be parsed by its tokens alone: `T * x;` declares `x` if `T`
names a type and multiplies if it names a variable, and `(T) -1` is a
cast or a subtraction in the same way. So the grammar's resolvers
(chapter 7) ask whether a name is a type's, and the parser keeps a
table of the names in scope for them to ask; the actions enter the
names as the declarations declare them.

`c [-d] file ...` parses each file. Preprocessor lines are pragmas,
skipped, so a file whose macros matter must be preprocessed first.
With `-d`, `c` prints each name it declares, a type's or not,
indented by its scope's depth. It ends with status 1 when it finds
errors, 2 when a file cannot be read.

### 14.1 The table of names

The table is in the grammar's declarations (chapter 11 put Taste's
there too): a list of scopes, the innermost first, each a small hash
table of its names, chains of them by `Hash` of the name, the newest
first in each. A name is a type's if `typedef` declared it, in the
innermost scope that has the name at all, so that a variable hides a
type of the same name:

<!-- file: examples/c/C.ATG -->
```oberon
  (* x is a name that, in the innermost scope that has it, is a type's *)
  PROCEDURE IsTypeName(x: CS.Token): BOOLEAN;
    VAR s: Scope; n: Name; h: INTEGER;
  BEGIN
    IF x.kind = identSym THEN
      s := scope; h := Hash(x.val);
      WHILE s # NIL DO
        n := s.names[h];
        WHILE n # NIL DO
          IF n.text^ = x.val^ THEN RETURN n.isType END;
          n := n.next
        END;
        s := s.outer
      END
    END;
    RETURN FALSE
  END IsTypeName;
```

A block opens a scope, and so does a parameter list. A function's
body sees its parameters: the declarator leaves them in `params`, and
`ExternalDecl` makes them the body's scope. Struct and union members
and tags are not entered, as C keeps them apart from the other names.

The parser asks the table at nearly every name it reads, so it is
worth hashing: with one list for each scope, a file of 6 MB, whose
outermost scope gathers 76,000 names, took 25 times as long
(PLAN.md E17).

### 14.2 Entering the names

A declaration's specifiers say whether its declarators declare types:
`DeclSpecifierList` gives that back in its output attribute `typedef`,
and the declarators enter their names with it:

<!-- file: examples/c/C.ATG -->
```
DeclSpecifierList<VAR typedef: BOOLEAN> (. VAR typed: BOOLEAN; .)
=                                 (. typedef := FALSE; typed := FALSE .)
  DeclSpecifier<typedef, typed>
  {IF(IsSpecifier(typed, TRUE)) DeclSpecifier<typedef, typed>}.

DeclSpecifier<VAR typedef, typed: BOOLEAN> =
    "typedef"                     (. typedef := TRUE .)
  | "extern" | "static" | "auto" | "register" (* storage class specifier *)
  | "const" | "volatile"                      (* TypeQualifier *)
  | TypeSpecifier                 (. typed := TRUE .).
```

`Declarator`'s input attributes say whether to enter the name at all
(not for a member) and whether it is a type's:

<!-- file: examples/c/C.ATG -->
```
Declarator<declare, isType: BOOLEAN> (. VAR first: BOOLEAN; .)
= [Pointer]
  ( ident                         (. IF declare THEN Declare(t, isType) END; first := TRUE .)
  | '(' Declarator<declare, isType> ')' (. first := FALSE .)
  )
  { '[' [ConstExpr] ']'           (. first := FALSE .)
  | '('                           (. OpenScope .)
    [IF(IsIdentList()) IdentList | ParamTypeList]
    ')'                           (. IF first THEN params := scope END;
                                     CloseScope; first := FALSE .)
  }.
```

The name is entered as soon as it is read, before its initializer, as
C has it.

### 14.3 Resolvers that do not loop

The loop in `DeclSpecifierList` has a resolver and no other condition:
Coco makes it `WHILE IsSpecifier(typed, TRUE) DO ... END`. Such a
resolver must be TRUE only where the loop's body can take a token, or
the parser calls the body, which reports an error and takes nothing,
for ever. C.atg's resolver here was `!IsDeclarator()`, TRUE at `,`,
`)` and `{`, so that `f(int, char)`, the cast `(int)` and many a
syntax error made its parser loop; and its `Continued` did the same
to `{1, 2}`. Here the loop goes on only at a specifier:

<!-- file: examples/c/C.ATG -->
```oberon
  (* la continues a list of specifiers, with storage classes if storage;
     a type's name does only if the list has no type specifier yet *)
  PROCEDURE IsSpecifier(typed, storage: BOOLEAN): BOOLEAN;
  BEGIN
    RETURN StartOfTypeName(la.kind) OR storage & IsStorageClass(la.kind)
      OR ~typed & IsTypeName(la)
  END IsSpecifier;
```

`typed` is C's rule that, once the specifiers have a type, a name is
the declarator, even a type's: in `typedef int T; f() { int T; }` the
second `T` is a variable. The other differences from C.atg are listed
at the top of `C.ATG`: an old style parameter list is told from a
prototype by `IsIdentList` (C.atg took `f(int a)` for the old style),
and `float` starts a type.

### 14.4 Its output and its tests

`types.c` has type names hidden and shown again; for the function
`blocks`,

<!-- file: examples/c/types.c -->
```c
void blocks(void)
{
  T * p;                        /* T is a type: p is declared */
  {
    int T;                      /* after "int", T is declared */
    T * 2;                      /* T is a variable */
  }
  {
    T T;                        /* the type T, then a variable T */
    T = 1;
  }
```

`c -d` prints

<!-- file: examples/c/expected.txt -->
```
35:6 name blocks
  37:7 name p
    39:9 name T
    43:7 name T
```

`make test` checks the whole of it, and the files `bad*.c`, each with a
syntax error that made C.atg's parser loop for ever: `c` reports the
error and ends. §14.5 says how `c` goes on after an error.

### 14.5 Error recovery

A failed `Expect` reports the token missing and goes on, so `c` gets
past many an error without help. But where the next token can come
nowhere near, it stops for good: in `int k = 3 3;` the second `3`
cannot start a declaration, so the loop of external declarations
ends there, the parser expects the end of the file, and the errors
after it are not found. Two `SYNC`s (chapter 6) get it back in step,
one after each external declaration and one after each declaration
or statement in a block:

<!-- file: examples/c/C.ATG -->
```
C =                               (. scope := NIL; params := NIL; OpenScope .)
  ExternalDecl SYNC {(ExternalDecl | StrayBlock) SYNC}.
```

A `SYNC` skips tokens until one that can come after it: at the end
of an iteration's body, one that can start the body again or follow
the iteration. Here that is a token that can start a declaration, or
the end of the file; in a block, one that can start a declaration or
a statement, or the `}`, so that the block's end is not skipped. A
`SYNC` at the start of an iteration's body, `{SYNC X}`, would never
skip: the parser enters the body only at a token that can start `X`.

When an error in a function's declarator loses its body's `{`, the
`SYNC` skipped the `{`, stopped at each name in the body and took it
for the start of a declaration, with an error each time. So a block
where a declaration should be is parsed as a block:

<!-- file: examples/c/C.ATG -->
```
StrayBlock
=                                 (. Error("block outside a function"); OpenScope .)
  '{' {(IF(IsDecl()) Decl | Stat) SYNC} '}' (. CloseScope .).
```

`Error` reports at `la`, the `{`. Its `{` is also a token the `SYNC`
before it stops at. Just after a syntax error, the message is not
given (RM [§3.14](reference-manual.md#314-error-recovery-sync-and-weak)).

`recover.c` has an error in most of its declarations, and `c` finds
each:

<!-- file: examples/c/expected-errors.txt -->
```
examples/c/recover.c:5:1: (pos 164) semicolon expected
examples/c/recover.c:9:11: (pos 212) invalid CastExpr
examples/c/recover.c:10:13: (pos 226) rpar expected
examples/c/recover.c:12:3: (pos 255) semicolon expected
examples/c/recover.c:13:12: (pos 299) semicolon expected
examples/c/recover.c:16:25: (pos 351) semicolon expected
examples/c/recover.c:17:38: (pos 394) semicolon expected
examples/c/recover.c:18:11: (pos 406) semicolon expected
examples/c/recover.c:19:14: (pos 422) block outside a function
examples/c/recover.c:19:32: (pos 440) invalid CastExpr
```

Without the `SYNC`s it stops after line 18. With them, on C files
with two errors in different declarations, it found the second error
in every one of 263; without them, in 159. The price is more
messages: on 2,120 files with one token deleted, doubled or replaced,
it gave 3,468 where it gave 2,167. Those with the most come after a
misplaced `}`, which leaves the rest of a function's body outside it.

C.ATG has no `WEAK`. `WEAK ";"` changed nothing here, as a `WEAK`
token skips until a token that can follow it or one that a `SYNC`
stops at, and in a block a `SYNC` already stops at nearly every
token. `WEAK ","` made the messages worse: in `int a = 1` with its
`;` missing, the parser, seeing `int` where it hoped for another
declarator, reported a comma missing.

## 15. Resolvers that only peek: Java

`examples/java` is Coco/R's grammar of Java 1.4, `Java/Java.ATG`,
ported. Unlike C, Java can be parsed by its tokens alone, but not by
the next token alone: `a.b c;` declares `c` where `a.b = c;` assigns,
and `(a) b` is a cast where `(a) - b` is a subtraction. So its
resolvers (chapter 7) read on past `la`, as far as they need, and
decide by what they find. None of them asks what a name stands for,
and the parser keeps no table of names. Its actions check two things
the syntax does not say: which modifiers each declaration may have,
and that an expression used as a statement does something.

`javaparse [-d] file ...` parses each file. With `-d` it prints each
declaration (class, interface, field, method, constructor and
initializer) with its modifiers, indented by how deeply it is nested.
It ends with status 1 when it finds errors, 2 when a file cannot be
read.

### 15.1 Peeking

`scanner.Peek` returns the token after the last one peeked, without
taking it: `la` and `t` stay where they were. `scanner.ResetPeek`
starts again from `la`. The grammar's helpers each skip a part of a
type and return the token after it, or NIL if the part is not there:

<!-- file: examples/java/Java.ATG -->
```oberon
  (* from x, the last token peeked: skip ident {"." ident}; return the
     token after, or NIL if there is no such qualident *)
  PROCEDURE SkipQualident(x: JavaS.Token): JavaS.Token;
  BEGIN
    IF x.kind # identSym THEN RETURN NIL END;
    x := scanner.Peek();
    WHILE x.kind = dotSym DO
      x := scanner.Peek();
      IF x.kind # identSym THEN RETURN NIL END;
      x := scanner.Peek()
    END;
    RETURN x
  END SkipQualident;
```

A local variable's declaration is a type followed by a name:

<!-- file: examples/java/Java.ATG -->
```oberon
  (* ["final"] Type ident: a local variable's declaration; with
     finalIsSuccess, "final" is enough *)
  PROCEDURE IsLocalVarDecl(finalIsSuccess: BOOLEAN): BOOLEAN;
    VAR x: JavaS.Token;
  BEGIN
    scanner.ResetPeek; x := la;
    IF la.kind = finalSym THEN
      IF finalIsSuccess THEN RETURN TRUE END;
      x := scanner.Peek()
    END;
    IF IsTypeKW(x.kind) THEN x := scanner.Peek() ELSE x := SkipQualident(x) END;
    x := SkipDims(x);
    RETURN (x # NIL) & (x.kind = identSym)
  END IsLocalVarDecl;
```

It decides between a declaration, a local class and a statement:

<!-- file: examples/java/Java.ATG -->
```
BlockStatement
= IF(IsLocalVarDecl(FALSE)) LocalVariableDeclaration ";"
| ClassOrInterfaceDeclaration
| Statement
.
```

So `int[] a;` and `a.b c;` are declarations, and `a.b = c;` and
`x[3] = 5;` are statements: `SkipDims` gives NIL at the `3`. In a
block, `final` may also start a local class, so the resolver reads on
past it; in a `for` statement's first part it may not, and
`IsLocalVarDecl(TRUE)` stops there.

### 15.2 Casts

A `(` starts a cast or an expression in parentheses. `(int)` and
`(int[])` are casts (`IsSimpleTypeCast`). A name in parentheses, such
as `(a.b)`, is a cast only if the token after the `)` can start its
operand: a name, a literal, `(`, `!`, `~` and the like, but not `+`
or `-`, so that `(x) + 1` adds, as Java has it:

<!-- file: examples/java/Java.ATG -->
```oberon
  (* "(" Qualident {"[" "]"} ")" followed by a token that may follow a cast *)
  PROCEDURE GuessTypeCast(): BOOLEAN;
    VAR x: JavaS.Token;
  BEGIN
    x := SkipDims(SkipQualident(Next()));
    IF (x = NIL) OR (x.kind # rparSym) THEN RETURN FALSE END;
    x := scanner.Peek(); RETURN IsCastFollower(x.kind)
  END GuessTypeCast;
```

The loop in `Expression3` takes the prefix operators and the casts.
Its only condition is a resolver, so the resolver must be FALSE
wherever the loop's body cannot take a token (§14.3), and
`IsPrefixOrCast` is TRUE only at a prefix operator or at a `(` that
starts a cast:

<!-- file: examples/java/Java.ATG -->
```
Expression3<VAR info: INTEGER>    (. VAR pre: INTEGER; .)
=                                 (. pre := kNone .)
  { IF(IsPrefixOrCast())
    ( PrefixOp<info>
    | "(" Type ")"                (. info := kTypeCast .)
    )                             (. IF pre = kNone THEN pre := info END .)
  }
  Primary<info> {Selector<info>} {PostfixOp<info>}
                                  (. IF pre # kNone THEN info := pre END .)
.
```

When the resolver says no, the parser takes the other way, and its
error says what that way expected: in `badsyntax.java`, `(int 3` is
not a cast, so `int` must start `int.class`, and `javaparse` reports
`dot expected` at the `3`.

### 15.3 Checks in attributes

Each declaration collects its modifiers in a `SET`, passed down as an
attribute. `Add` reports a repeated modifier, and `Check` those the
declaration may not have, or more than one of `public`, `protected`
and `private`:

<!-- file: examples/java/Java.ATG -->
```oberon
  PROCEDURE Add(VAR m: SET; x: INTEGER);
  BEGIN
    IF x IN m THEN Error("repeated modifier") ELSE INCL(m, x) END
  END Add;
```

`Error` reports at `la`, as Java.ATG does, where the frame's `SemErr`
reports at `t`. A member's modifiers come first, and what follows says
what they were for; a block after them is an initializer, which may
be `static` and nothing else:

<!-- file: examples/java/Java.ATG -->
```
ClassBodyDeclaration              (. VAR m: SET; .)
= ";"
|                                 (. m := {} .)
  {Modifier<m>}
  (                               (. Check(m, initializers); Show(la, "initializer", "", m) .)
    Body
  | MemberDecl<m>
  )
.
```

Java.ATG read a leading `static` by itself here, so `static static
int x;` was a syntax error; here it is a repeated modifier.

An expression gives its kind back in an output attribute, and
`StatementExpression` checks that the kind is an assignment, a call,
an increment or decrement, or a `new`:

<!-- file: examples/java/Java.ATG -->
```
StatementExpression               (. VAR info: INTEGER; .)
= Expression<info>                (. CheckExprStat(info) .)
.
```

Each part of an expression that can change its kind must set it.
Java.ATG's selectors did not, so it took `a().b;` for a call and
`a.new B();` for a name. Here they set it:

<!-- file: examples/java/Java.ATG -->
```
Selector<VAR info: INTEGER>       (. VAR dummy: INTEGER; .)
= "." ( ident                     (. info := kSelect .)
        ArgumentsOpt<info>
      | "super" Arguments         (. info := kApply .)
      | "new" InnerCreator        (. info := kNewClass .)
      )
| "[" Expression<dummy> "]"       (. info := kIndexed .)
.
```

The cast in `Expression3` above sets `pre` too, which Java.ATG's did
not, so `(A) m();` is not a statement. The other differences from
Java.ATG are listed at the top of `Java.ATG`: `instanceof` may be
followed by more operators, and Java 1.4's `assert` is there.

### 15.4 Its output and its tests

`Shapes.java` has the parts of Java 1.4 the resolvers tell apart, and
declarations of each kind. It begins

<!-- file: examples/java/Shapes.java -->
```java
public abstract class Shape implements Comparable {
  private static int count = 0, made;
  protected final double[] dims;
  static { count = 0; }
  { made++; }

  public Shape(double[] d) { dims = d; count++; }
```

and `javaparse -d` prints for it

<!-- file: examples/java/expected.txt -->
```
9:23 class Shape (public abstract)
  10:22 field count (private static)
  10:33 field made (private static)
  11:28 field dims (protected final)
  12:10 initializer (static)
  13:3 initializer
  15:10 constructor Shape (public)
```

`make test` checks the whole of it, and the errors in `badmods.java`
(modifiers), `badstats.java` (expressions that are not statements)
`badsyntax.java` and `recover.java` (§15.5). For `badmods.java`:

<!-- file: examples/java/expected-errors.txt -->
```
examples/java/badmods.java:1:16: (pos 15) illegal combination of modifiers: public private
examples/java/badmods.java:2:17: (pos 44) repeated modifier
examples/java/badmods.java:3:10: (pos 60) modifier(s) native not allowed here
examples/java/badmods.java:4:16: (pos 91) modifier(s) abstract not allowed here
examples/java/badmods.java:5:9: (pos 106) modifier(s) final not allowed here
examples/java/badmods.java:9:17: (pos 146) modifier(s) private not allowed here
status 1
```

### 15.5 Error recovery

`javaparse` has `SYNC`s after each declaration at the top level, each
member of a class or interface, and each statement in a block:

<!-- file: examples/java/Java.ATG -->
```
Block = "{" {BlockStatement SYNC} "}".
```

After an error in a class's heading, or a `}` that ends its body too
soon, what follows is members outside any class. With the `SYNC`s
alone, the parser skipped to each modifier at the top level and
expected `class` after it, with an error at each member. So at the
top level a member is parsed as in a class, and a `}` is reported:

<!-- file: examples/java/Java.ATG -->
```
TypeDeclaration                   (. VAR m: SET; .)
= ";"
|                                 (. Error("'}' without its '{'") .)
  "}"
|                                 (. m := {} .)
  {Modifier<m>}                   (. Stray .)
  ( Body
  | MemberDecl<m>
  )
.
```

`Stray` reports the first such member, and no more until the next
class or interface:

<!-- file: examples/java/Java.ATG -->
```oberon
  PROCEDURE Stray;
  BEGIN
    IF (la.kind = classSym) OR (la.kind = interfaceSym) THEN stray := FALSE
    ELSIF ~stray THEN Error("'class' or 'interface' expected"); stray := TRUE
    END
  END Stray;
```

A class at the top level now has its modifiers read by `Modifier`, so
`native class A { }` gives `modifier(s) native not allowed here`, not
a syntax error.

`recover.java` has twelve errors, and `javaparse` reports each;
without these changes it stops after the third, at the `2` in
`int c = 1 2;`. On Java files with two errors at least four lines
apart, it found the second in 225 of 231, where it found 140. The
price is more messages: on 2,881 files with one token deleted, doubled
or replaced, it gave 6,501, where it gave 3,244, and 9,910 with the
`SYNC`s but without the members at the top level. Most come after a
`}` too soon in a method, when the rest of its statements are taken
for members, each with an error.

## 16. Where next

- Every part of the notation, and the options in the grammar, such as
  `$module` and `$input`: RM
  [§3](reference-manual.md#3-the-grammar-notation).
- poCoco/R's command line, its frames and its traces, which show the
  automaton, the first and follow sets and more: RM
  [§2](reference-manual.md#2-running-pococo).
- Every message poCoco/R gives, what it means and how to fix it: RM
  [§8](reference-manual.md#8-messages).
- Writing frames of your own: RM [§6](reference-manual.md#6-frames).
- poCoco/R as a library, `Coco.Compile`: RM
  [§7](reference-manual.md#7-pococor-as-a-library-cococompile).
