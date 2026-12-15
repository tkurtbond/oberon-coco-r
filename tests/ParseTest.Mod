(* ParseTest: runs the parser that build/pococo generates from
   parser.ATG on the file named, printing what its actions print and
   its errors, both to standard output (PLAN.md D4.5).

   Part of the Oberon port of Coco/R; GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md. *)
MODULE ParseTest;

IMPORT Out, Args, ProgS, ProgP;

TYPE
  Errors = POINTER TO RECORD (ProgP.ErrorsDesc) END;

(* errors go to standard output, so they come in order with the actions' output *)
PROCEDURE (e: Errors) Error*(line, col, pos: LONGINT; msg: ARRAY OF CHAR);
BEGIN
  Out.String("error "); Out.Int(line, 0); Out.Char(":"); Out.Int(col, 0);
  Out.String(": "); Out.String(msg); Out.Ln;
  INC(e.count)
END Error;

PROCEDURE Run;
  VAR b: ProgS.Buffer; p: ProgP.Parser; e: Errors; name: ARRAY 256 OF CHAR;
BEGIN
  Args.Get(1, name);
  b := ProgS.OpenFile(name);
  IF b = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln; HALT(2) END;
  p := ProgP.NewParser(ProgS.NewScanner(b));
  NEW(e); e.count := 0; e.fileName := NIL; p.errors := e;
  p.Parse;
  Out.Int(e.count, 0); Out.String(" errors"); Out.Ln;
  IF e.count > 0 THEN HALT(1) END
END Run;

BEGIN
  Run
END ParseTest.
