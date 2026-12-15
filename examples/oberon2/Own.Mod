MODULE Own;
(* Names that are poc's extensions, but declared here, and SYSTEM
   imported under another name (PLAN.md E7) *)
IMPORT S := SYSTEM;

TYPE
  HUGEINT = LONGINT;
  CARDINAL = INTEGER;

VAR
  h: HUGEINT; c: CARDINAL;
  a: S.ADDRESS;  (* reported as S.ADDRESS *)
  p: S.PTR;  (* the report's *)

PROCEDURE ASSERT(b: BOOLEAN);
BEGIN
END ASSERT;

PROCEDURE Scoped;
  VAR VAL: INTEGER;
BEGIN
  VAL := 1
END Scoped;

PROCEDURE Unscoped(): INTEGER;
BEGIN
  RETURN VAL(INTEGER, 1)  (* the VAL above was Scoped's *)
END Unscoped;

BEGIN
  ASSERT(h = c);
  c := Unscoped()
END Own.
