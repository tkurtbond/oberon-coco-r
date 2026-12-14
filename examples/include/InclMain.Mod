MODULE InclMain;
(* inclmain file: prints the value of each expression in file and in
   the files it includes; status 1 if they have errors, which go to
   standard error, 2 if file cannot be read (PLAN.md D3.7) *)
IMPORT Args, Err, InclS, InclP;
VAR name: ARRAY 256 OF CHAR; b: InclS.Buffer; p: InclP.Parser;
BEGIN
  Args.Get(1, name); b := InclS.OpenFile(name);
  IF b = NIL THEN Err.String("inclmain: cannot read "); Err.String(name); Err.Ln; HALT(2) END;
  p := InclP.NewParser(InclS.NewScanner(b));
  p.errors.fileName := InclS.NewString(name);
  p.depth := 0;
  p.Parse;
  IF p.errors.count > 0 THEN HALT(1) END
END InclMain.
