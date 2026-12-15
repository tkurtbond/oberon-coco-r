MODULE ProgMain;
IMPORT Args, Err, ProgS, ProgP;
VAR name: ARRAY 256 OF CHAR; b: ProgS.Buffer; p: ProgP.Parser;
BEGIN
  Args.Get(1, name); b := ProgS.OpenFile(name);
  IF b = NIL THEN Err.String("cannot read "); Err.String(name); Err.Ln; HALT(2) END;
  p := ProgP.NewParser(ProgS.NewScanner(b));
  p.errors.fileName := ProgS.NewString(name);
  p.Parse;
  IF p.errors.count > 0 THEN HALT(1) END
END ProgMain.
