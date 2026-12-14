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

   It reports errors as file:line:col: message, and exits with status 1
   if the grammar has errors or a frame file is missing, 2 if the
   command line is wrong (99, from Files, if an output file cannot be
   created). It writes the generated modules only if all succeeded.
==========================================================================*)
MODULE Coco;

IMPORT Args, Oberon, Texts, CRS, CRP, CRT, CRF;

CONST minErrDist = 8;

TYPE
	(* reports the parser's syntax errors to Oberon.Log, as Error does (PLAN.md D3.5) *)
	Errors = POINTER TO RECORD (CRP.ErrorsDesc) END;

VAR
	w: Texts.Writer; lastErrPos: LONGINT;
	src: CRS.Buffer;  (* the grammar (PLAN.md D3.2) *)
	srcName: ARRAY CRF.pathLength OF CHAR;


(* line and col (both from 1) of the character at pos in src *)
PROCEDURE LineCol (pos: LONGINT; VAR line, col: LONGINT);
	VAR s: CRS.String; i: LONGINT;
BEGIN
	line := 1; col := 1; i := 0;
	s := src.GetString(0, pos + 1);  (* a copy, so the scanner's place is kept *)
	WHILE (i < pos) & (s[i] # 0X) DO
		(* LF, CR LF and a lone CR are line ends (PLAN.md D3.2) *)
		IF (s[i] = 0AX) OR (s[i] = 0DX) & (s[i+1] # 0AX) THEN INC(line); col := 1
		ELSIF s[i] # 0DX THEN INC(col)
		END;
		INC(i)
	END
END LineCol;

(* count an error and write file:line:col: for it *)
PROCEDURE ErrorPos (line, col: LONGINT);
BEGIN
	IF CRS.errors = 0 THEN Texts.WriteLn(w) END;  (* after the grammar's name *)
	INC(CRS.errors);
	Texts.WriteString(w, srcName); Texts.Write(w, ":");
	Texts.WriteInt(w, line, 0); Texts.Write(w, ":");
	Texts.WriteInt(w, col, 0); Texts.WriteString(w, ": ")
END ErrorPos;

PROCEDURE (e: Errors) Error* (line, col: LONGINT; msg: ARRAY OF CHAR);
BEGIN
	INC(e.count); ErrorPos(line, col);
	Texts.WriteString(w, msg); Texts.WriteLn(w); Texts.Append(Oberon.Log, w.buf)
END Error;

(* the errors that the grammar's actions and the scanner report by number *)
PROCEDURE Error (n: INTEGER; pos: LONGINT);
	VAR line, col: LONGINT;

	PROCEDURE Msg (s: ARRAY OF CHAR);
	BEGIN Texts.WriteString(w, s)
	END Msg;

BEGIN
	IF pos < lastErrPos + minErrDist THEN
		IF CRS.errors = 0 THEN Texts.WriteLn(w) END;
		INC(CRS.errors); lastErrPos := pos; RETURN
	END;
	lastErrPos := pos;
	LineCol(pos, line, col);
	ErrorPos(line, col);
	CASE n OF
  |  201: Msg("unexpected end of file");
  |  202: Msg("string terminator not on this line");
  |  203: Msg("a literal must not have attributes");
  |  204: Msg("this symbol kind not allowed in production");
  |  205: Msg("symbol declared without attributes");
  |  206: Msg("symbol declared with attributes");
  |  207: Msg("name declared twice");
  |  208: Msg("this type not allowed on left side of production");
  |  209: Msg("symbol earlier referenced without attributes");
  | 210: Msg("symbol earlier referenced with attributes");
  | 211: Msg("missing production for grammar name");
  | 212: Msg("grammar symbol must not have attributes");
  | 213: Msg("a literal must not be declared with a structure")
  | 214: Msg("semantic action not allowed here")
  | 215: Msg("undefined name")
  | 216: Msg("attributes not allowed in token declaration")
  | 217: Msg("name does not match name in heading")
  | 218: Msg("bad string in semantic action")
  | 219: Msg("Missing end of previous semantic action")
  | 220: Msg("token may be empty")
  | 221: Msg("token must not start with an iteration")
  | 222: Msg("only characters allowed in comment declaration")
  | 223: Msg("only terminals may be weak")
  | 224: Msg("tokens must not contain blanks")
  | 225: Msg("comment delimiter must not exceed 2 characters")
  | 226: Msg("character set contains more than one character")
  | 227: Msg("GLOBAL or FIELDS given twice")  (* PLAN.md D3.5 *)
  | 228: Msg("name reserved by the generated parser")  (* PLAN.md D3.5 *)
  | CRS.commentNotClosed: Msg("comment not closed")  (* PLAN.md D3.3 *)
	ELSE Texts.WriteString(w, "error "); Texts.WriteInt(w, n, 0)
	END;
	Texts.WriteLn(w); Texts.Append(Oberon.Log, w.buf)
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
		p: CRP.Parser; e: Errors;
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
	CRS.Reset(src, Error); lastErrPos := -10;
	p := CRP.NewParser(CRS.scanner);  (* PLAN.md D3.5 *)
	NEW(e); e.count := 0; e.fileName := NIL; p.errors := e; CRS.scanner.errors := e;
	p.Parse;
	IF ~CRT.generated THEN HALT(1) END;
	CRF.WriteOutputs(ok);  (* only now, so a run that fails writes nothing (B2) *)
	IF ~ok THEN HALT(1) END
END Compile;

BEGIN
	Texts.OpenWriter(w);
	Compile
END Coco.
