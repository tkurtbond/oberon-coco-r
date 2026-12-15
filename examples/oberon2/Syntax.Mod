MODULE Syntax;
(* poc's extensions that its parser finds (PLAN.md E7) *)

TYPE
  Point = RECORD x, y: INTEGER := 1 END;

VAR
  count: INTEGER := 0;
  my_name, cost$: INTEGER;

PROCEDURE Length(s-: ARRAY OF CHAR): INTEGER;
  VAR i: INTEGER;
BEGIN
  i := 0; WHILE s[i] # 0X DO INC(i) END;
  RETURN i
END Length;

CONST limit = 10;
VAR p: Point;

BEGIN
  count := Length("abc") + limit + my_name + cost$
END Syntax.
