MODULE Oberon2Main;
(* oberon2 [-strict] file ...: parse each file as poc's Oberon-2, with
   -strict as the Oberon-2 report's (PLAN.md E7). The errors go to
   standard error; the status is 1 if there were any, 2 for a file that
   cannot be read or a bad command line. *)
IMPORT Args, Err, Oberon2S, Oberon2P;
VAR
  arg: ARRAY 256 OF CHAR; i: INTEGER; strict, failed: BOOLEAN;
  b: Oberon2S.Buffer; p: Oberon2P.Parser;
BEGIN
  i := 1; strict := FALSE; failed := FALSE;
  IF (Args.argc > 1) THEN
    Args.Get(1, arg);
    IF arg = "-strict" THEN strict := TRUE; i := 2 END
  END;
  IF i >= Args.argc THEN Err.String("usage: oberon2 [-strict] file ..."); Err.Ln; HALT(2) END;
  WHILE i < Args.argc DO
    Args.Get(i, arg); b := Oberon2S.OpenFile(arg);
    IF b = NIL THEN Err.String("cannot read "); Err.String(arg); Err.Ln; HALT(2) END;
    p := Oberon2P.NewParser(Oberon2S.NewScanner(b));
    p.errors.fileName := Oberon2S.NewString(arg);
    p.strict := strict;
    p.Parse;
    IF p.errors.count > 0 THEN failed := TRUE END;
    INC(i)
  END;
  IF failed THEN HALT(1) END
END Oberon2Main.
