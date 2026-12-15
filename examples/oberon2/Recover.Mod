MODULE Recover;
(* Errors that the parser recovers from (PLAN.md E15): each is
   reported, and so is the next. *)
IMPORT Out Strings;

CONST a = ; b = 2;
TYPE T = RECORD x: INTEGER; y INTEGER END;
VAR i, j: INTEGER; k: ;

PROCEDURE P(n: INTEGER, VAR m: INTEGER);
BEGIN
  m := n +;
  IF m > THEN m := 0 END;
  WHILE m < 3 DO INC(m) END
END P;

PROCEDURE Q;
BEGIN
  i := (1 + 2;
  j := 3 4;
  FOR i := 0 TO DO END;
  CASE i OF 1: j := 0 | 2 j := 1 END
END Q;

BEGIN
  i := ;
  Out.Int(i, 0)
END Recover.
