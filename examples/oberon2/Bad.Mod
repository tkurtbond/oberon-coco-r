MODULE Bad;
(* Errors of syntax, and an END with the wrong name (PLAN.md E7) *)

VAR i: INTEGER

PROCEDURE P;
BEGIN
  i := (1 + 2
END Q;

BEGIN
  IF i = 0 THEN i := 1 END END
END Good.
