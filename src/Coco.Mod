(* Implementation restrictions
       3  too many nodes in graph (>1500)              			     CRG.NewNode
       4  too many sets (ANY-symbols or SYNC symbols)     CRT.NewAnySet, 
                                                         									    CRT.ComputeSyncSet
       6  too many symbols (>300)                 				          CRT.NewSym
       7  too many character classes (>50)          			        CRT.NewClass
       9  too many conditions in generated code (>100)  	    CRX.NewCondSet
       
   Trace output (ddt settings: ${digit})
		0	Prints states of automaton
		1	Prints start symbols and followers of nonterminals (also option /s)
		2	Prints the internal graph
		3	Trace of start symbol set computation
		4	Trace of follow set computation
		5	suppresses FORWARD declarations in parser (for multipass compilers)
		6	Prints the symbol list
		7	Prints a cross reference list  (also option /x)
		8	Write statistics
   Built with poc, Coco is a program:

     coco [-x] [-s] [-frames dir] [-o dir] grammar.ATG

   -x   prints a cross reference list (ddt 7)
   -s   prints start symbols and followers of nonterminals (ddt 1)
        (options may be combined: -xs)
   -frames dir   reads Parser.FRM and Scanner.FRM from dir
                 (default: the grammar's directory)
   -o dir        writes the generated modules to dir
                 (default: the grammar's directory)

   It reports errors as file:line:col: (pos N) message, and exits with status 1
   if the grammar has errors or a frame file is missing, 2 if the
   command line is wrong (99, from Files, if an output file cannot be
   created). It writes the generated modules only if all succeeded.
==========================================================================*)
MODULE Coco;

IMPORT Args, Oberon, Texts, CRS, CRP, CRT, CRX, CRF;

TYPE
	(* reports the scanner's and parser's errors to Oberon.Log (PLAN.md D3.6) *)
	Errors = POINTER TO RECORD (CRP.ErrorsDesc) END;

VAR
	w: Texts.Writer;
	src: CRS.Buffer;  (* the grammar (PLAN.md D3.2) *)
	srcName: ARRAY CRF.pathLength OF CHAR;


(* write the error as file:line:col: (pos N) message, after a line end if it is the first (PLAN.md E6) *)
PROCEDURE (e: Errors) Error* (line, col, pos: LONGINT; msg: ARRAY OF CHAR);
BEGIN
	IF e.count = 0 THEN Texts.WriteLn(w) END;  (* after the grammar's name *)
	INC(e.count);
	Texts.WriteString(w, srcName); Texts.Write(w, ":");
	Texts.WriteInt(w, line, 0); Texts.Write(w, ":");
	Texts.WriteInt(w, col, 0); Texts.WriteString(w, ": (pos ");
	Texts.WriteInt(w, pos, 0); Texts.WriteString(w, ") ");
	Texts.WriteString(w, msg); Texts.WriteLn(w); Texts.Append(Oberon.Log, w.buf)
END Error;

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
	VAR i, j: INTEGER; ok, framesGiven, outGiven: BOOLEAN;
		arg, dir: ARRAY CRF.pathLength OF CHAR;
		s: CRS.Scanner; p: CRP.Parser; e: Errors;
BEGIN
	i := 0; WHILE i < 10 DO CRT.ddt[i] := FALSE; INC(i) END;
	srcName := ""; framesGiven := FALSE; outGiven := FALSE;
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
				IF CAP(arg[j]) = "X" THEN CRT.ddt[7] := TRUE
				ELSIF CAP(arg[j]) = "S" THEN CRT.ddt[1] := TRUE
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

	src := CRS.OpenFile(srcName);
	IF src = NIL THEN Texts.WriteString(w, "coco: cannot read "); Texts.WriteString(w, srcName); Texts.WriteLn(w);
		Texts.Append(Oberon.Log, w.buf); HALT(1)
	END;
	Texts.WriteString(w, "Coco/R - Compiler-Compiler V2.2"); Texts.WriteLn(w);
	Texts.WriteString(w, srcName); Texts.Append(Oberon.Log, w.buf);
	CRX.src := src;  (* PLAN.md D3.6 *)
	s := CRS.NewScanner(src); p := CRP.NewParser(s);
	NEW(e); e.count := 0; e.fileName := NIL; p.errors := e; s.errors := e;
	p.Parse;
	IF ~CRT.generated THEN HALT(1) END;
	CRF.WriteOutputs(ok);  (* only now, so a run that fails writes nothing (B2) *)
	IF ~ok THEN HALT(1) END
END Compile;

BEGIN
	Texts.OpenWriter(w);
	Compile
END Coco.
