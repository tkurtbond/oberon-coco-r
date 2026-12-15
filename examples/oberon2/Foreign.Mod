MODULE Foreign;
(* poc's external declarations and literals (PLAN.md E7) *)
IMPORT SYSTEM;

TYPE
  Point = RECORD x, y: INTEGER END;
  Line = RECORD from, to: Point END;
  Vector = ARRAY 4 OF INTEGER;

VAR
  ["C", "environ"] environment: SYSTEM.PTR;
  p: Point; l: Line; v: Vector; n: INTEGER;

PROCEDURE ["C", "abs"] Abs(x: INTEGER): INTEGER;

BEGIN
  p := Point{x := 3, y := 4};
  l := Line{from := p, to := {x := 5, y := 6}};
  v := Vector{1, [2..3]: 7};
  n := Abs(-1)
END Foreign.
