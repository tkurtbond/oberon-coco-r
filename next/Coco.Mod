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
   grammars. The traces go to Oberon.Log; C#'s go to trace.txt (D7.6). *)
MODULE Coco;

IMPORT Oberon, Texts, CocoS, CocoP, Tab, DFA, ParserGen, CRF;

TYPE
	(* reports the scanner's, parser's and checks' errors to Oberon.Log *)
	Errors* = POINTER TO ErrorsDesc;
	ErrorsDesc* = RECORD (CocoP.ErrorsDesc)
		name: ARRAY CRF.pathLength OF CHAR  (* the grammar's file *)
	END;

(* write msg, as file:line:col: (pos N) msg, or alone if line is 0 (a
   position Coco does not know), with "warning: " before a warning's;
   after a line end if the log is not at the start of a line *)
PROCEDURE (e: Errors) Report (line, col, pos: LONGINT; warning: BOOLEAN; msg: ARRAY OF CHAR);
	VAR w: Texts.Writer;
BEGIN
	Texts.OpenWriter(w);
	Tab.BeginLine(w, Oberon.Log);  (* after the grammar's name, or a trace *)
	IF line > 0 THEN
		Texts.WriteString(w, e.name); Texts.Write(w, ":");
		Texts.WriteInt(w, line, 0); Texts.Write(w, ":");
		Texts.WriteInt(w, col, 0); Texts.WriteString(w, ": (pos ");
		Texts.WriteInt(w, pos, 0); Texts.WriteString(w, ") ")
	END;
	IF warning THEN Texts.WriteString(w, "warning: ") END;
	Texts.WriteString(w, msg); Texts.WriteLn(w); Texts.Append(Oberon.Log, w.buf)
END Report;

PROCEDURE (e: Errors) Error* (line, col, pos: LONGINT; msg: ARRAY OF CHAR);
BEGIN
	INC(e.count); e.Report(line, col, pos, FALSE, msg)
END Error;

PROCEDURE (e: Errors) Warning* (line, col, pos: LONGINT; msg: ARRAY OF CHAR);
BEGIN
	e.Report(line, col, pos, TRUE, msg)
END Warning;

(* errors that report to Oberon.Log, naming the grammar's file srcName *)
PROCEDURE NewErrors* (srcName: ARRAY OF CHAR): Errors;
	VAR e: Errors;
BEGIN
	NEW(e); e.count := 0; e.fileName := NIL; COPY(srcName, e.name); RETURN e
END NewErrors;

(* Compile the grammar in the file srcName: write the parser and the
   scanner made from the frames in frameDir into outDir ("" for either:
   the grammar's directory), and report its errors and warnings to e
   (NIL: NewErrors(srcName)), whose count it sets to 0 first. ddt holds
   the trace switches, as -trace or the $ pragma gives them (Tab.SetDDT).
   TRUE if there were no errors, and the modules were written. *)
PROCEDURE Compile* (srcName, frameDir, outDir, ddt: ARRAY OF CHAR; e: CocoP.Errors): BOOLEAN;
	VAR src: CocoS.Buffer; s: CocoS.Scanner; p: CocoP.Parser; w: Texts.Writer;
		msg: ARRAY 2 * CRF.pathLength OF CHAR;
BEGIN
	IF e = NIL THEN e := NewErrors(srcName) END;
	e.count := 0;
	src := CocoS.OpenFile(srcName);
	IF src = NIL THEN
		msg := "cannot read "; Tab.Append(msg, srcName); e.Error(0, 0, -1, msg);
		RETURN FALSE
	END;
	Texts.OpenWriter(w); Texts.WriteString(w, srcName); Texts.Append(Oberon.Log, w.buf);
	s := CocoS.NewScanner(src); p := CocoP.NewParser(s);
	p.errors := e; s.errors := e;
	p.tab := Tab.New(e);
	COPY(srcName, p.tab.srcName); CRF.Dir(srcName, p.tab.srcDir);
	IF frameDir = "" THEN COPY(p.tab.srcDir, p.tab.frameDir) ELSE COPY(frameDir, p.tab.frameDir) END;
	IF outDir = "" THEN COPY(p.tab.srcDir, p.tab.outDir) ELSE COPY(outDir, p.tab.outDir) END;
	p.tab.SetDDT(ddt);
	p.dfa := DFA.New(p.tab, e);
	p.pgen := ParserGen.New(p.tab, p.dfa, src, e);
	p.Parse;
	IF e.count = 0 THEN p.tab.WriteOutputs END;  (* the parser and the scanner *)
	RETURN e.count = 0
END Compile;

END Coco.
