(* DeclsTest: runs the scanner that build/pococo generates from
   decls.ATG on decls.txt, and prints each token's kind, position and
   text (PLAN.md D5.2).

   Part of the Oberon port of Coco/R; GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md. *)
MODULE DeclsTest;

IMPORT Out, Args, DeclsS;

PROCEDURE Run;
  VAR b: DeclsS.Buffer; s: DeclsS.Scanner; t: DeclsS.Token; name: ARRAY 256 OF CHAR;
BEGIN
  Args.Get(1, name);
  b := DeclsS.OpenFile(name);
  IF b = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln; HALT(1) END;
  s := DeclsS.NewScanner(b);
  REPEAT
    t := s.Scan();
    Out.Int(t.line, 3); Out.Char(":"); Out.Int(t.col, 0); Out.Char(" ");
    Out.Int(t.kind, 2); Out.String(" ["); Out.String(t.val^); Out.Char("]"); Out.Ln
  UNTIL t.kind = DeclsS.EOFSym
END Run;

BEGIN
  Run
END DeclsTest.
