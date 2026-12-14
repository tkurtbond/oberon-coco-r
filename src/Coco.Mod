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

PROCEDURE Error (n: INTEGER; pos: LONGINT);
	VAR line, col: LONGINT;

	PROCEDURE Msg (s: ARRAY OF CHAR);
	BEGIN Texts.WriteString(w, s)
	END Msg;

BEGIN
	IF CRS.errors = 0 THEN Texts.WriteLn(w) END;  (* after the grammar's name *)
	INC(CRS.errors);
	IF pos < lastErrPos + minErrDist THEN lastErrPos := pos; RETURN END;
	lastErrPos := pos;
	LineCol(pos, line, col);
	Texts.WriteString(w, srcName); Texts.Write(w, ":");
	Texts.WriteInt(w, line, 0); Texts.Write(w, ":");
	Texts.WriteInt(w, col, 0); Texts.WriteString(w, ": ");
	IF n < 200 THEN
		CASE n OF
  |  0: Msg("EOF expected")
  |  1: Msg("ident expected")
  |  2: Msg("string expected")
  |  3: Msg("badString expected")
  |  4: Msg("number expected")
  |  5: Msg("'COMPILER' expected")
  |  6: Msg("'IMPORT' expected")
  |  7: Msg("';' expected")
  |  8: Msg("'PRODUCTIONS' expected")
  |  9: Msg("'=' expected")
  | 10: Msg("'.' expected")
  | 11: Msg("'END' expected")
  | 12: Msg("'CHARACTERS' expected")
  | 13: Msg("'TOKENS' expected")
  | 14: Msg("'PRAGMAS' expected")
  | 15: Msg("'COMMENTS' expected")
  | 16: Msg("'FROM' expected")
  | 17: Msg("'TO' expected")
  | 18: Msg("'NESTED' expected")
  | 19: Msg("'IGNORE' expected")
  | 20: Msg("'CASE' expected")
  | 21: Msg("'+' expected")
  | 22: Msg("'-' expected")
  | 23: Msg("'CHR' expected")
  | 24: Msg("'(' expected")
  | 25: Msg("')' expected")
  | 26: Msg("'ANY' expected")
  | 27: Msg("'|' expected")
  | 28: Msg("'WEAK' expected")
  | 29: Msg("'[' expected")
  | 30: Msg("']' expected")
  | 31: Msg("'{' expected")
  | 32: Msg("'}' expected")
  | 33: Msg("'SYNC' expected")
  | 34: Msg("'CONTEXT' expected")
  | 35: Msg("'<' expected")
  | 36: Msg("'>' expected")
  | 37: Msg("'<.' expected")
  | 38: Msg("'.>' expected")
  | 39: Msg("'(.' expected")
  | 40: Msg("'.)' expected")
  | 41: Msg("??? expected")
  | 42: Msg("invalid TokenFactor")
  | 43: Msg("invalid Factor")
  | 44: Msg("invalid Factor")
  | 45: Msg("invalid Term")
  | 46: Msg("invalid Symbol")
  | 47: Msg("invalid SimSet")
  | 48: Msg("this symbol not expected in TokenDecl")
  | 49: Msg("invalid TokenDecl")
  | 50: Msg("invalid Attribs")
  | 51: Msg("invalid Declaration")
  | 52: Msg("invalid Declaration")
  | 53: Msg("invalid Declaration")
  | 54: Msg("this symbol not expected in CR")
  | 55: Msg("invalid CR")
		ELSE Texts.WriteString(w, "error "); Texts.WriteInt(w, n, 0)
		END
	ELSE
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
	  | CRS.commentNotClosed: Msg("comment not closed")  (* PLAN.md D3.3 *)
		ELSE Texts.WriteString(w, "error "); Texts.WriteInt(w, n, 0)
		END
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
	CRP.Parse;
	IF ~CRT.generated THEN HALT(1) END;
	CRF.WriteOutputs(ok);  (* only now, so a run that fails writes nothing (B2) *)
	IF ~ok THEN HALT(1) END
END Compile;

BEGIN
	Texts.OpenWriter(w);
	Compile
END Coco.
