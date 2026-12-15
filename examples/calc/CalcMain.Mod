MODULE CalcMain;
(* calcmain [file]: prints the value of each expression in file, or in
   standard input, read a line at a time, if there is no file (PLAN.md
   E12); status 1 if it has errors, which go to standard error, 2 if the
   file cannot be read *)
IMPORT Args, Err, CalcS, CalcP;
VAR name: ARRAY 256 OF CHAR; b: CalcS.Buffer; p: CalcP.Parser;
BEGIN
  IF Args.argc > 1 THEN
    Args.Get(1, name); b := CalcS.OpenFile(name);
    IF b = NIL THEN Err.String("calcmain: cannot read "); Err.String(name); Err.Ln; HALT(2) END
  ELSE
    b := CalcS.OpenInput()
  END;
  p := CalcP.NewParser(CalcS.NewScanner(b));
  IF Args.argc > 1 THEN p.errors.fileName := CalcS.NewString(name) END;
  p.Parse;
  IF p.errors.count > 0 THEN HALT(1) END
END CalcMain.
