(* TasteMain: the Taste compiler (PLAN.md D9.1), as in Coco/R for C#'s
   Taste example (Taste.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   taste prog.TAS [input]: compiles prog.TAS, lists its code and runs
   it, its read statements reading input, or standard input without
   one. Status 1 if the program has errors, which go to standard error,
   or stops with one; 2 if a file cannot be read. *)
MODULE TasteMain;

IMPORT Args, Err, Files, TasteS, TasteP, CodeGen;

VAR
  name, inName: ARRAY 256 OF CHAR;
  b: TasteS.Buffer; p: TasteP.Parser; in: Files.File;

PROCEDURE CannotRead(name: ARRAY OF CHAR);
BEGIN Err.String("taste: cannot read "); Err.String(name); Err.Ln; HALT(2)
END CannotRead;

BEGIN
  IF (Args.argc < 2) OR (Args.argc > 3) THEN
    Err.String("usage: taste prog.TAS [input]"); Err.Ln; HALT(2)
  END;
  Args.Get(1, name); b := TasteS.OpenFile(name);
  IF b = NIL THEN CannotRead(name) END;
  in := NIL;
  IF Args.argc = 3 THEN
    Args.Get(2, inName); in := Files.Old(inName);
    IF in = NIL THEN CannotRead(inName) END
  END;
  p := TasteP.NewParser(TasteS.NewScanner(b));
  p.errors.fileName := TasteS.NewString(name);
  p.gen := CodeGen.New();
  p.Parse;
  IF p.errors.count > 0 THEN HALT(1) END;
  p.gen.Decode;
  IF ~p.gen.Interpret(in) THEN HALT(1) END
END TasteMain.
