MODULE CaseMain;
IMPORT Args, Err, CaseS, CaseP;
VAR name: ARRAY 256 OF CHAR; b: CaseS.Buffer; p: CaseP.Parser;
BEGIN
  Args.Get(1, name); b := CaseS.OpenFile(name);
  IF b = NIL THEN Err.String("cannot read "); Err.String(name); Err.Ln; HALT(2) END;
  p := CaseP.NewParser(CaseS.NewScanner(b));
  p.errors.fileName := CaseS.NewString(name);
  p.Parse;
  IF p.errors.count > 0 THEN HALT(1) END
END CaseMain.
