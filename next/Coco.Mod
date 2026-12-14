(* Coco: the command line of Coco/R, as in Coco/R for C# (Coco.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

     coco [-x] [-s] [-frames dir] [-o dir] grammar.ATG

   as V2.2's (src/Coco.Mod). PLAN.md D4: it reads the grammar, reports
   its errors and checks it (D4.3); DFA and ParserGen are stand-ins, so
   it generates nothing yet. It exits with status 1 if the grammar has
   errors, 2 if the command line is wrong. *)
MODULE Coco;

IMPORT Args, Oberon, Texts, CocoS, CocoP, Tab, DFA, ParserGen, CRF;

TYPE
	(* reports the scanner's and parser's errors to Oberon.Log *)
	Errors = POINTER TO RECORD (CocoP.ErrorsDesc)
		name: ARRAY CRF.pathLength OF CHAR  (* the grammar's file *)
	END;

VAR
	w: Texts.Writer;

(* write msg, as file:line:col: (pos N) msg, or alone if line is 0 (a
   position Coco does not know), with "warning: " before a warning's;
   after a line end if the log is not at the start of a line *)
PROCEDURE (e: Errors) Report (line, col, pos: LONGINT; warning: BOOLEAN; msg: ARRAY OF CHAR);
BEGIN
	Tab.BeginLine(w);  (* after the grammar's name, or a trace *)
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

PROCEDURE Usage;
BEGIN
	Texts.WriteString(w, "usage: coco [-x] [-s] [-frames dir] [-o dir] grammar.ATG"); Texts.WriteLn(w);
	Texts.Append(Oberon.Log, w.buf)
END Usage;

PROCEDURE Fail (s1, s2: ARRAY OF CHAR);
BEGIN
	Texts.WriteString(w, "coco: "); Texts.WriteString(w, s1); Texts.WriteString(w, s2); Texts.WriteLn(w);
	Usage; HALT(2)
END Fail;

PROCEDURE Compile*;
	VAR i, j: INTEGER; framesGiven, outGiven, xref, starts: BOOLEAN;
		arg, dir, srcName: ARRAY CRF.pathLength OF CHAR;
		src: CocoS.Buffer; s: CocoS.Scanner; p: CocoP.Parser; e: Errors; ok: BOOLEAN;
BEGIN
	srcName := ""; framesGiven := FALSE; outGiven := FALSE; xref := FALSE; starts := FALSE;
	i := 1;
	WHILE i < Args.argc DO
		Args.Get(i, arg);
		IF (arg = "-h") OR (arg = "-help") OR (arg = "--help") THEN Usage; RETURN
		ELSIF arg = "-frames" THEN
			INC(i); IF i >= Args.argc THEN Fail("-frames needs a directory", "") END;
			Args.Get(i, CRF.frameDir); framesGiven := TRUE
		ELSIF arg = "-o" THEN
			INC(i); IF i >= Args.argc THEN Fail("-o needs a directory", "") END;
			Args.Get(i, CRF.outDir); outGiven := TRUE
		ELSIF (arg[0] = "-") & (arg[1] # 0X) THEN
			j := 1;
			WHILE arg[j] # 0X DO
				IF CAP(arg[j]) = "X" THEN xref := TRUE
				ELSIF CAP(arg[j]) = "S" THEN starts := TRUE
				ELSE Fail("unknown option ", arg)
				END;
				INC(j)
			END
		ELSIF srcName # "" THEN Fail("more than one grammar: ", arg)
		ELSE COPY(arg, srcName)
		END;
		INC(i)
	END;
	IF srcName = "" THEN Fail("no grammar given", "") END;
	CRF.Dir(srcName, dir);
	IF ~framesGiven THEN COPY(dir, CRF.frameDir) END;
	IF ~outGiven THEN COPY(dir, CRF.outDir) END;

	src := CocoS.OpenFile(srcName);
	IF src = NIL THEN Texts.WriteString(w, "coco: cannot read "); Texts.WriteString(w, srcName); Texts.WriteLn(w);
		Texts.Append(Oberon.Log, w.buf); HALT(1)
	END;
	Texts.WriteString(w, "Coco/R - Compiler-Compiler (PLAN.md D4)"); Texts.WriteLn(w);
	Texts.WriteString(w, srcName); Texts.Append(Oberon.Log, w.buf);
	NEW(e); e.count := 0; e.fileName := NIL; COPY(srcName, e.name);
	s := CocoS.NewScanner(src); p := CocoP.NewParser(s);
	p.errors := e; s.errors := e;
	p.tab := Tab.New(e);
	p.tab.ddt[7] := xref; p.tab.ddt[1] := starts;
	p.dfa := DFA.New(p.tab, e);
	p.pgen := ParserGen.New(p.tab, p.dfa, src, e);
	p.Parse;
	IF e.count > 0 THEN HALT(1) END;
	CRF.WriteOutputs(ok);  (* the scanner; the parser too from D4.5 *)
	IF ~ok THEN HALT(1) END
END Compile;

BEGIN
	Texts.OpenWriter(w);
	Compile
END Coco.
