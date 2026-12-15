MODULE ResMain;
IMPORT Args, Err, ResS, ResP;
VAR name: ARRAY 256 OF CHAR; b: ResS.Buffer; p: ResP.Parser;
BEGIN
  Args.Get(1, name); b := ResS.OpenFile(name);
  IF b = NIL THEN Err.String("cannot read "); Err.String(name); Err.Ln; HALT(2) END;
  p := ResP.NewParser(ResS.NewScanner(b));
  p.errors.fileName := ResS.NewString(name);
  p.Parse;
  IF p.errors.count > 0 THEN HALT(1) END
END ResMain.
