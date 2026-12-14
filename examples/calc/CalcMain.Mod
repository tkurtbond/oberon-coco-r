MODULE CalcMain;
(* calcmain file: prints the value of each expression in file; status 1
   if it has errors, which go to standard error, 2 if it cannot be read *)
IMPORT Args, Err, CalcS, CalcP;
VAR name: ARRAY 256 OF CHAR; b: CalcS.Buffer; p: CalcP.Parser;
BEGIN
  Args.Get(1, name); b := CalcS.OpenFile(name);
  IF b = NIL THEN Err.String("calcmain: cannot read "); Err.String(name); Err.Ln; HALT(2) END;
  p := CalcP.NewParser(CalcS.NewScanner(b));
  p.errors.fileName := CalcS.NewString(name);
  p.Parse;
  IF p.errors.count > 0 THEN HALT(1) END
END CalcMain.
