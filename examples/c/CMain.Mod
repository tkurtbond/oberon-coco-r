MODULE CMain;
(* c [-d] file ...: parse each file as ANSI C 89 (PLAN.md E10), its
   preprocessor lines skipped; with -d, print each name declared, a
   type's or not, indented by its scope's depth. The errors go to
   standard error; the status is 1 if there were any, 2 for a file that
   cannot be read or a bad command line. *)
IMPORT Args, Err, CS, CP;
VAR
  arg: ARRAY 256 OF CHAR; i: INTEGER; showNames, failed: BOOLEAN;
  b: CS.Buffer; p: CP.Parser;
BEGIN
  i := 1; showNames := FALSE; failed := FALSE;
  IF Args.argc > 1 THEN
    Args.Get(1, arg);
    IF arg = "-d" THEN showNames := TRUE; i := 2 END
  END;
  IF i >= Args.argc THEN Err.String("usage: c [-d] file ..."); Err.Ln; HALT(2) END;
  WHILE i < Args.argc DO
    Args.Get(i, arg); b := CS.OpenFile(arg);
    IF b = NIL THEN Err.String("cannot read "); Err.String(arg); Err.Ln; HALT(2) END;
    p := CP.NewParser(CS.NewScanner(b));
    p.errors.fileName := CS.NewString(arg);
    p.showNames := showNames;
    p.Parse;
    IF p.errors.count > 0 THEN failed := TRUE END;
    INC(i)
  END;
  IF failed THEN HALT(1) END
END CMain.
