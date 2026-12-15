(* Coco: Coco/R as a library, as in Coco/R for C# (Coco.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   PLAN.md D4.6. Compile does what C#'s Main does once it has read the
   command line, which CocoMain reads: it makes the scanner, the parser,
   Tab, DFA and ParserGen for the grammar, parses it, which checks it
   and makes the modules, and writes them if there were no errors. Coco
   keeps no state between calls, so a program may compile any number of
   grammars. The progress line goes to Oberon.Log, which is standard
   output, and the traces to GrammarTrace.txt in the output directory
   (Tab.WriteTrace, PLAN.md D7.6). Errors and warnings go to standard
   error (D6.3). *)
MODULE Coco;

IMPORT Oberon, Texts, Err, CocoS, CocoP, Tab, DFA, ParserGen, CRF;

TYPE
  (* reports the scanner's, parser's and checks' errors to standard error *)
  Errors* = POINTER TO ErrorsDesc;
  ErrorsDesc* = RECORD (CocoP.ErrorsDesc)
    name: ARRAY CRF.pathLength OF CHAR  (* the grammar's file *)
  END;

(* end the line on Oberon.Log, if it is not at the start of one *)
PROCEDURE EndLogLine*;
  VAR w: Texts.Writer;
BEGIN
  Texts.OpenWriter(w); Tab.BeginLine(w, Oberon.Log); Texts.Append(Oberon.Log, w.buf)
END EndLogLine;

(* write msg, as file:line:col: (pos N) msg, or alone if line is 0 (a
   position Coco does not know), with "warning: " before a warning's,
   to standard error; first end the log's line, if it is not at the
   start of one, so that the two read in order when they are merged *)
PROCEDURE (e: Errors) Report (line, col, pos: LONGINT; warning: BOOLEAN; msg: ARRAY OF CHAR);
BEGIN
  EndLogLine;  (* after the grammar's name, or a trace *)
  IF line > 0 THEN
    Err.String(e.name); Err.Char(":");
    Err.Int(line, 0); Err.Char(":");
    Err.Int(col, 0); Err.String(": (pos ");
    Err.Int(pos, 0); Err.String(") ")
  END;
  IF warning THEN Err.String("warning: ") END;
  Err.String(msg); Err.Ln
END Report;

PROCEDURE (e: Errors) Error* (line, col, pos: LONGINT; msg: ARRAY OF CHAR);
BEGIN
  INC(e.count); e.Report(line, col, pos, FALSE, msg)
END Error;

PROCEDURE (e: Errors) Warning* (line, col, pos: LONGINT; msg: ARRAY OF CHAR);
BEGIN
  e.Report(line, col, pos, TRUE, msg)
END Warning;

(* errors that report to standard error, naming the grammar's file srcName *)
PROCEDURE NewErrors* (srcName: ARRAY OF CHAR): Errors;
  VAR e: Errors;
BEGIN
  NEW(e); e.count := 0; e.fileName := NIL; COPY(srcName, e.name); RETURN e
END NewErrors;

(* Compile the grammar in the file srcName: write the parser and the
   scanner made from the frames, looked for in frameDir ("" for none),
   then the grammar's directory (PLAN.md D7.4b), and then lastFrameDir
   ("" for none; the installed frames, PLAN.md D9.6), into outDir (""
   for the grammar's directory), and report its errors and warnings to e
   (NIL: NewErrors(srcName)), whose count it sets to 0 first. module,
   if not "", names the modules moduleScanner and moduleParser and
   overrides the grammar's $module (PLAN.md D7.5); it must be an
   identifier. ddt holds the trace switches, as -trace or the $ pragma
   gives them (Tab.SetDDT). input, if not "", is what the generated
   scanner reads, bytes, utf8 or detect, and overrides the grammar's
   $input (PLAN.md D8.1). encoding, if not "", is how the grammar is
   read, latin1 or utf8; "" reads it as UTF-8 if it starts with a byte
   order mark and as Latin-1 otherwise (PLAN.md D8.4).
   TRUE if there were no errors, and the modules were written.
   CompileLines is Compile that, if lines, marks the grammar's text in
   the parser with where it is in the grammar, as -lines does (PLAN.md
   E18). *)
PROCEDURE CompileLines* (srcName, frameDir, lastFrameDir, outDir, module, ddt, input, encoding: ARRAY OF CHAR;
    lines: BOOLEAN; e: CocoP.Errors): BOOLEAN;
  VAR src: CocoS.Buffer; s: CocoS.Scanner; p: CocoP.Parser; w: Texts.Writer;
    msg: ARRAY 2 * CRF.pathLength OF CHAR; i: LONGINT; in: INTEGER;
BEGIN
  IF e = NIL THEN e := NewErrors(srcName) END;
  e.count := 0;
  i := 0; WHILE (i < LEN(module)) & (module[i] # 0X) DO INC(i) END;
  IF (i > 0) & ((i >= CRF.pathLength) OR ~Tab.IsIdent(module)) THEN
    msg := "-module needs an identifier: "; Tab.Append(msg, module); e.Error(0, 0, -1, msg);
    RETURN FALSE
  END;
  IF (input # "") & ~Tab.InputSetting(input, in) THEN
    msg := "-input takes bytes, utf8 or detect: "; Tab.Append(msg, input); e.Error(0, 0, -1, msg);
    RETURN FALSE
  END;
  IF (encoding # "") & (encoding # "latin1") & (encoding # "utf8") THEN
    msg := "-encoding takes latin1 or utf8: "; Tab.Append(msg, encoding); e.Error(0, 0, -1, msg);
    RETURN FALSE
  END;
  src := CocoS.OpenFile(srcName);
  IF src = NIL THEN
    msg := "cannot read "; Tab.Append(msg, srcName); e.Error(0, 0, -1, msg);
    RETURN FALSE
  END;
  IF encoding # "" THEN src.SetUtf8(encoding = "utf8") END;  (* PLAN.md D8.4 *)
  Texts.OpenWriter(w); Texts.WriteString(w, srcName); Texts.Append(Oberon.Log, w.buf);
  s := CocoS.NewScanner(src); p := CocoP.NewParser(s);
  p.errors := e; s.errors := e;
  p.tab := Tab.New(e);
  COPY(srcName, p.tab.srcName); CRF.Dir(srcName, p.tab.srcDir);
  COPY(frameDir, p.tab.frameDir); COPY(lastFrameDir, p.tab.lastFrameDir);
  IF i > 0 THEN COPY(module, p.tab.moduleName); p.tab.moduleArg := TRUE END;
  IF input # "" THEN p.tab.input := in; p.tab.inputArg := TRUE END;
  IF outDir = "" THEN COPY(p.tab.srcDir, p.tab.outDir) ELSE COPY(outDir, p.tab.outDir) END;
  p.tab.SetDDT(ddt); p.tab.lines := lines;
  p.dfa := DFA.New(p.tab, e);
  p.pgen := ParserGen.New(p.tab, p.dfa, src, e);
  p.Parse;
  p.tab.WriteTrace;  (* PLAN.md D7.6 *)
  IF e.count = 0 THEN p.tab.WriteOutputs END;  (* the parser and the scanner *)
  RETURN e.count = 0
END CompileLines;

PROCEDURE Compile* (srcName, frameDir, lastFrameDir, outDir, module, ddt, input, encoding: ARRAY OF CHAR;
    e: CocoP.Errors): BOOLEAN;
BEGIN
  RETURN CompileLines(srcName, frameDir, lastFrameDir, outDir, module, ddt, input, encoding, FALSE, e)
END Compile;

END Coco.
