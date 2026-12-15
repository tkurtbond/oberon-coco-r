(* CocoMain: Coco/R's command line, as in Coco/R for C# (Coco.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

     coco [-x] [-s] [-frames dir] [-o dir] [-module prefix] grammar.ATG

   as V2.2's (src/Coco.Mod at the v2.2-poc tag), until D7.6 (PLAN.md D4.6): -x lists the
   cross reference ($7), -s the first and follow sets ($1); each frame
   is looked for in the -frames directory, if given, then in the
   grammar's (PLAN.md D7.4b), and the modules are written to the
   grammar's directory unless -o says otherwise; -module prefix names
   them prefixScanner and prefixParser, as the grammar's $module=prefix
   does, which it overrides (PLAN.md D7.5). It runs Coco.Compile, ends with
   "N errors detected" on standard error, as C# does on standard output
   (PLAN.md D6.3), and exits with status 1 if the grammar has errors, 2
   if the command line is wrong. Errors go to standard error, and the
   usage after them; -h writes the usage to standard output. *)
MODULE CocoMain;

IMPORT Args, Oberon, Texts, Err, Tab, Coco, CRF;

VAR
	w: Texts.Writer;

CONST usage = "usage: coco [-x] [-s] [-frames dir] [-o dir] [-module prefix] grammar.ATG";

PROCEDURE Fail (s1, s2: ARRAY OF CHAR);
BEGIN
	Err.String("coco: "); Err.String(s1); Err.String(s2); Err.Ln;
	Err.String(usage); Err.Ln; HALT(2)
END Fail;

PROCEDURE Run;
	VAR i, j: INTEGER; arg, srcName, frameDir, outDir, module: ARRAY CRF.pathLength OF CHAR;
		ddt: ARRAY 3 OF CHAR; e: Coco.Errors; ok: BOOLEAN;
BEGIN
	srcName := ""; frameDir := ""; outDir := ""; module := ""; ddt := "";
	i := 1;
	WHILE i < Args.argc DO
		Args.Get(i, arg);
		IF (arg = "-h") OR (arg = "-help") OR (arg = "--help") THEN
			Texts.WriteString(w, usage); Texts.WriteLn(w); Texts.Append(Oberon.Log, w.buf); RETURN
		ELSIF arg = "-frames" THEN
			INC(i); IF i >= Args.argc THEN Fail("-frames needs a directory", "") END;
			Args.Get(i, frameDir)
		ELSIF arg = "-o" THEN
			INC(i); IF i >= Args.argc THEN Fail("-o needs a directory", "") END;
			Args.Get(i, outDir)
		ELSIF arg = "-module" THEN
			INC(i); IF i >= Args.argc THEN Fail("-module needs a prefix", "") END;
			Args.Get(i, module)
		ELSIF (arg[0] = "-") & (arg[1] # 0X) THEN
			j := 1;
			WHILE arg[j] # 0X DO
				IF CAP(arg[j]) = "X" THEN Tab.Append(ddt, "7")
				ELSIF CAP(arg[j]) = "S" THEN Tab.Append(ddt, "1")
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
	Texts.WriteString(w, "Coco/R - Compiler-Compiler (Oberon, after the C# version)"); Texts.WriteLn(w);
	Texts.Append(Oberon.Log, w.buf);
	e := Coco.NewErrors(srcName);
	ok := Coco.Compile(srcName, frameDir, outDir, module, ddt, e);
	Coco.EndLogLine;
	Err.Int(e.count, 0);
	IF e.count = 1 THEN Err.String(" error detected") ELSE Err.String(" errors detected") END;
	Err.Ln;
	IF ~ok THEN HALT(1) END
END Run;

BEGIN
	Texts.OpenWriter(w);
	Run
END CocoMain.
