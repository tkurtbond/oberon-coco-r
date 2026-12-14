(* CharSet: a set of characters, as in Coco/R for C# (CharSet.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   PLAN.md D4.1: a stand-in, a bit set of 0X to 0FFX. D4.2a makes it a
   list of ranges, with the same interface. *)
MODULE CharSet;

CONST
	max = 255;  (* the largest element the stand-in holds *)
	words = (max + 1) DIV 32;

TYPE
	Set* = POINTER TO SetDesc;
	SetDesc* = RECORD
		bits: ARRAY words OF SET
	END;

(* a new, empty set *)
PROCEDURE New* (): Set;
	VAR s: Set; i: INTEGER;
BEGIN
	NEW(s); i := 0; WHILE i < words DO s.bits[i] := {}; INC(i) END;
	RETURN s
END New;

(* whether i is in s *)
PROCEDURE (s: Set) Get* (i: LONGINT): BOOLEAN;
BEGIN
	RETURN (i >= 0) & (i <= max) & (SHORT(i MOD 32) IN s.bits[i DIV 32])
END Get;

(* add i to s; the stand-in drops values above 0FFX *)
PROCEDURE (s: Set) Set* (i: LONGINT);
BEGIN
	IF (i >= 0) & (i <= max) THEN INCL(s.bits[i DIV 32], SHORT(i MOD 32)) END
END Set;

(* a copy of s *)
PROCEDURE (s: Set) Clone* (): Set;
	VAR c: Set;
BEGIN
	NEW(c); c^ := s^; RETURN c
END Clone;

(* whether s and s2 hold the same elements *)
PROCEDURE (s: Set) Equals* (s2: Set): BOOLEAN;
	VAR i: INTEGER;
BEGIN
	i := 0; WHILE (i < words) & (s.bits[i] = s2.bits[i]) DO INC(i) END;
	RETURN i = words
END Equals;

(* the number of elements *)
PROCEDURE (s: Set) Elements* (): LONGINT;
	VAR i, n: LONGINT;
BEGIN
	n := 0; i := 0;
	WHILE i <= max DO IF s.Get(i) THEN INC(n) END; INC(i) END;
	RETURN n
END Elements;

(* the smallest element, or -1 if s is empty *)
PROCEDURE (s: Set) First* (): LONGINT;
	VAR i: LONGINT;
BEGIN
	i := 0; WHILE (i <= max) & ~s.Get(i) DO INC(i) END;
	IF i > max THEN i := -1 END;
	RETURN i
END First;

(* s := s + s2 *)
PROCEDURE (s: Set) Or* (s2: Set);
	VAR i: INTEGER;
BEGIN
	i := 0; WHILE i < words DO s.bits[i] := s.bits[i] + s2.bits[i]; INC(i) END
END Or;

(* s := s * s2 *)
PROCEDURE (s: Set) And* (s2: Set);
	VAR i: INTEGER;
BEGIN
	i := 0; WHILE i < words DO s.bits[i] := s.bits[i] * s2.bits[i]; INC(i) END
END And;

(* s := s - s2 *)
PROCEDURE (s: Set) Subtract* (s2: Set);
	VAR i: INTEGER;
BEGIN
	i := 0; WHILE i < words DO s.bits[i] := s.bits[i] - s2.bits[i]; INC(i) END
END Subtract;

(* whether s2 is a subset of s *)
PROCEDURE (s: Set) Includes* (s2: Set): BOOLEAN;
	VAR i: INTEGER;
BEGIN
	i := 0; WHILE (i < words) & (s2.bits[i] - s.bits[i] = {}) DO INC(i) END;
	RETURN i = words
END Includes;

(* whether s and s2 have an element in common *)
PROCEDURE (s: Set) Intersects* (s2: Set): BOOLEAN;
	VAR i: INTEGER;
BEGIN
	i := 0; WHILE (i < words) & (s.bits[i] * s2.bits[i] = {}) DO INC(i) END;
	RETURN i < words
END Intersects;

(* make s every character *)
PROCEDURE (s: Set) Fill*;
	VAR i: INTEGER;
BEGIN
	i := 0; WHILE i < words DO s.bits[i] := {0 .. 31}; INC(i) END
END Fill;

END CharSet.
