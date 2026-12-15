(* TasteMain: parses a Taste program into an abstract syntax tree and
   prints it (PLAN.md E8), as in Coco/R's AST example (Taste.java).

   Derived from Coco/R's AST example, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz. GPL v2 or later, with the Coco/R
   exceptions: see COPYING and README.md.

   ast prog.TAS: parses prog.TAS, prints the tree of each procedure,
   and then how many errors it found, which go to standard error.
   Status 1 if there are any; 2 if the file cannot be read. *)
MODULE TasteMain;

IMPORT Args, Err, Out, TasteS, TasteP;

VAR
  name: ARRAY 256 OF CHAR;
  b: TasteS.Buffer; p: TasteP.Parser;

BEGIN
  IF Args.argc < 2 THEN
    Out.String("-- No source file specified"); Out.Ln
  ELSE
    Args.Get(1, name); b := TasteS.OpenFile(name);
    IF b = NIL THEN
      Err.String("ast: cannot read "); Err.String(name); Err.Ln; HALT(2)
    END;
    p := TasteP.NewParser(TasteS.NewScanner(b));
    p.errors.fileName := TasteS.NewString(name);
    p.Parse;
    Out.Int(p.errors.count, 0); Out.String(" errors detected"); Out.Ln;
    IF p.errors.count > 0 THEN HALT(1) END
  END
END TasteMain.
