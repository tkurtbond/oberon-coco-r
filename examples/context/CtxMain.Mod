MODULE CtxMain;
IMPORT Args, Out, CtxS, CtxP;
VAR b: CtxS.Buffer; name: ARRAY 256 OF CHAR;
PROCEDURE Error (n: INTEGER; pos: LONGINT);
BEGIN INC(CtxS.errors); Out.String("error "); Out.Int(n, 0); Out.String(" at "); Out.Int(pos, 0); Out.Ln
END Error;
BEGIN
  Args.Get(1, name); b := CtxS.OpenFile(name);
  IF b = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln; HALT(2) END;
  CtxS.Reset(b, Error); CtxP.Parse
END CtxMain.
