(* ScanTest: runs the scanner that build/pococo generates from
   states.ATG on states.txt, and prints each token's kind, position and
   text (PLAN.md D4.4).

   Part of the Oberon port of Coco/R; GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md. *)
MODULE ScanTest;

IMPORT Out, Args, StatesS;

PROCEDURE Run;
  VAR b: StatesS.Buffer; s: StatesS.Scanner; t: StatesS.Token; name: ARRAY 256 OF CHAR;
BEGIN
  Args.Get(1, name);
  b := StatesS.OpenFile(name);
  IF b = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln; HALT(1) END;
  s := StatesS.NewScanner(b);
  REPEAT
    t := s.Scan();
    Out.Int(t.line, 3); Out.Char(":"); Out.Int(t.col, 0); Out.Char(" ");
    Out.Int(t.kind, 2); Out.String(" ["); Out.String(t.val^); Out.Char("]"); Out.Ln
  UNTIL t.kind = StatesS.EOFSym
END Run;

BEGIN
  Run
END ScanTest.
