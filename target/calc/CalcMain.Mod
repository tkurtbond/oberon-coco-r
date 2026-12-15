MODULE CalcMain;
(* PLAN.md D3.1: a main module for the hand-written CalcS and CalcP.
   calcmain file... parses each file with its own scanner and parser,
   then says how many results it printed; status 1 if any file had
   errors, 2 if one could not be read. *)
IMPORT Args, Err, Out, CalcS, CalcP;
VAR
  name: ARRAY 256 OF CHAR;
  b: CalcS.Buffer; p: CalcP.Parser;
  i, errors: LONGINT;
BEGIN
  errors := 0; i := 1;
  WHILE i < Args.argc DO
    Args.Get(SHORT(i), name);
    b := CalcS.OpenFile(name);
    IF b = NIL THEN
      Err.String("calcmain: cannot read "); Err.String(name); Err.Ln; HALT(2)
    END;
    p := CalcP.NewParser(CalcS.NewScanner(b));
    p.errors.fileName := CalcS.NewString(name);
    p.Parse;
    Out.Int(p.results, 0); Out.String(" results"); Out.Ln;
    INC(errors, p.errors.count);
    INC(i)
  END;
  IF errors > 0 THEN HALT(1) END
END CalcMain.
