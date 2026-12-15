(* CharsTest: runs the scanner that build/pococo generates from
   chars.ATG on chars.txt, and prints each token's kind, position and
   text (PLAN.md D5.1).

   Part of the Oberon port of Coco/R; GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md. *)
MODULE CharsTest;

IMPORT Out, Args, CharsS;

PROCEDURE Run;
  VAR b: CharsS.Buffer; s: CharsS.Scanner; t: CharsS.Token; name: ARRAY 256 OF CHAR;
BEGIN
  Args.Get(1, name);
  b := CharsS.OpenFile(name);
  IF b = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln; HALT(1) END;
  s := CharsS.NewScanner(b);
  REPEAT
    t := s.Scan();
    Out.Int(t.line, 3); Out.Char(":"); Out.Int(t.col, 0); Out.Char(" ");
    Out.Int(t.kind, 2); Out.String(" ["); Out.String(t.val^); Out.Char("]"); Out.Ln
  UNTIL t.kind = CharsS.EOFSym
END Run;

BEGIN
  Run
END CharsTest.
