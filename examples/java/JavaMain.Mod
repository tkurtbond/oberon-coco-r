MODULE JavaMain;
(* javaparse [-d] file ...: parse each file as Java 1.4 (PLAN.md E13);
   with -d, print each declaration (class, interface, field, method,
   constructor, initializer) with its line, column and modifiers,
   indented by how deeply it is nested. The errors go to standard error;
   the status is 1 if there were any, 2 for a file that cannot be read
   or a bad command line. *)
IMPORT Args, Err, CS := JavaS, CP := JavaP;
VAR
  arg: ARRAY 256 OF CHAR; i: INTEGER; showDecls, failed: BOOLEAN;
  b: CS.Buffer; p: CP.Parser;
BEGIN
  i := 1; showDecls := FALSE; failed := FALSE;
  IF Args.argc > 1 THEN
    Args.Get(1, arg);
    IF arg = "-d" THEN showDecls := TRUE; i := 2 END
  END;
  IF i >= Args.argc THEN Err.String("usage: javaparse [-d] file ..."); Err.Ln; HALT(2) END;
  WHILE i < Args.argc DO
    Args.Get(i, arg); b := CS.OpenFile(arg);
    IF b = NIL THEN Err.String("cannot read "); Err.String(arg); Err.Ln; HALT(2) END;
    p := CP.NewParser(CS.NewScanner(b));
    p.errors.fileName := CS.NewString(arg);
    p.showDecls := showDecls;
    p.Parse;
    IF p.errors.count > 0 THEN failed := TRUE END;
    INC(i)
  END;
  IF failed THEN HALT(1) END
END JavaMain.
