MODULE Plain;
(* Oberon-2 as the report has it: nothing here is poc's own (PLAN.md
   E7). (* Comments nest. *) *)
IMPORT Out, SYSTEM;

CONST
  size* = 8; mask = {0, 2..4}; ch = 41X; name = 'a "name"'; pi = 3.14159;
  big = 1.0D10; small = 2.5E-3; hex = 0FFH;

TYPE
  Shape* = POINTER TO ShapeDesc;
  ShapeDesc* = RECORD x-, y-: INTEGER END;
  Circle = POINTER TO CircleDesc;
  CircleDesc = RECORD (ShapeDesc) r: INTEGER END;
  Handler = PROCEDURE (s: Shape): BOOLEAN;
  Grid = ARRAY size, size OF CHAR;
  Buffer = POINTER TO ARRAY OF CHAR;

VAR
  s: Shape; c: Circle; g: Grid; b: Buffer; h: Handler; set: SET;
  i, j: INTEGER; x: REAL; done: BOOLEAN; p: SYSTEM.PTR;

PROCEDURE^ (s: Shape) Area*(): INTEGER;

PROCEDURE (s: Shape) Area*(): INTEGER;
BEGIN RETURN 0
END Area;

PROCEDURE (c: Circle) Area*(): INTEGER;
BEGIN RETURN 3 * c.r * c.r + c.Area^()
END Area;

PROCEDURE Visible(s: Shape): BOOLEAN;
BEGIN RETURN (s # NIL) & (s IS Circle)
END Visible;

PROCEDURE Fill(VAR g: Grid; ch: CHAR);
  VAR i, j: INTEGER;
BEGIN
  FOR i := 0 TO size - 1 DO
    FOR j := size - 1 TO 0 BY -1 DO g[i, j] := ch END
  END
END Fill;

BEGIN
  NEW(c); c.r := 2; s := c; h := Visible; NEW(b, 10); b[0] := ch;
  Fill(g, "."); set := mask + {i} - {1}; x := pi * i / 2; done := ~h(s);
  i := 0;
  LOOP
    INC(i);
    IF i > 3 THEN EXIT ELSIF ODD(i) THEN j := i DIV 2 ELSE j := i MOD 2 END
  END;
  REPEAT DEC(i) UNTIL (i <= 0) OR (i IN set);
  WHILE i < 2 DO INC(i) END;
  CASE i OF
  | 0..1, 3: j := 1
  | 2: j := 2
  ELSE j := 0
  END;
  WITH s: Circle DO j := s.r | s: Shape DO j := 0 ELSE j := -1 END;
  p := SYSTEM.VAL(SYSTEM.PTR, s);
  Out.Int(s.Area(), 0); Out.String(name); Out.Ln
END Plain.
