(* UniTest: runs the scanner that build/pococo generates from
   uni.ATG on uni.txt, and prints each token's line, column, byte
   position, kind and text (PLAN.md D8).

   Part of the Oberon port of Coco/R; GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md. *)
MODULE UniTest;

IMPORT Out, Args, UniS;

PROCEDURE Run;
  VAR b: UniS.Buffer; s: UniS.Scanner; t: UniS.Token; name: ARRAY 256 OF CHAR;
BEGIN
  Args.Get(1, name);
  b := UniS.OpenFile(name);
  IF b = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln; HALT(1) END;
  s := UniS.NewScanner(b);
  REPEAT
    t := s.Scan();
    Out.Int(t.line, 3); Out.Char(":"); Out.Int(t.col, 0); Out.Char(" "); Out.Int(t.pos, 0); Out.Char(" ");
    Out.Int(t.kind, 2); Out.String(" ["); Out.String(t.val^); Out.Char("]"); Out.Ln
  UNTIL t.kind = UniS.EOFSym
END Run;

BEGIN
  Run
END UniTest.
