MODULE ListMain;
(* listmain file: says "ok" if file holds a list; if not, its errors go
   to standard error and the status is 1 *)
IMPORT Args, Out, Err, ListS, ListP;
VAR name: ARRAY 256 OF CHAR; b: ListS.Buffer; p: ListP.Parser;
BEGIN
  Args.Get(1, name); b := ListS.OpenFile(name);
  IF b = NIL THEN Err.String("cannot read "); Err.String(name); Err.Ln; HALT(2) END;
  p := ListP.NewParser(ListS.NewScanner(b));
  p.errors.fileName := ListS.NewString(name);
  p.Parse;
  IF p.errors.count = 0 THEN Out.String("ok"); Out.Ln ELSE HALT(1) END
END ListMain.
