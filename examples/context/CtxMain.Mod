MODULE CtxMain;
IMPORT Args, Err, CtxS, CtxP;
VAR name: ARRAY 256 OF CHAR; b: CtxS.Buffer; p: CtxP.Parser;
BEGIN
  Args.Get(1, name); b := CtxS.OpenFile(name);
  IF b = NIL THEN Err.String("ctxmain: cannot read "); Err.String(name); Err.Ln; HALT(2) END;
  p := CtxP.NewParser(CtxS.NewScanner(b));
  p.errors.fileName := CtxS.NewString(name);
  p.Parse;
  IF p.errors.count > 0 THEN HALT(1) END
END CtxMain.
