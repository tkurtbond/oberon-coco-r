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
