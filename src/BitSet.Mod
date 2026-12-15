(* BitSet: a set of small numbers, as C#'s BitArray in Coco/R for C#,
   which uses it for the terminals, nonterminals and nodes (PLAN.md
   D4.2).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   A set has a size, Count, given when it is made: Fill and Not work on
   0 .. Count-1. Unlike a BitArray, it grows: setting an element at or
   above Count makes Count that element plus one, and Get is FALSE for
   any element above. Sets of different sizes can be combined; the
   result has the larger size. *)
MODULE BitSet;

CONST
  wordSize = 32;  (* bits in a SET *)

TYPE
  Words = POINTER TO ARRAY OF SET;

  Set* = POINTER TO SetDesc;
  SetDesc* = RECORD
    count: LONGINT;  (* the size: elements are 0 .. count-1 *)
    bits: Words  (* LEN(bits) * wordSize >= count; bits above count are 0 *)
  END;

(* make room in s for elements 0 .. n-1 *)
PROCEDURE Grow (s: Set; n: LONGINT);
  VAR new: Words; i, len: LONGINT;
BEGIN
  IF n > LEN(s.bits^) * wordSize THEN
    len := 2 * LEN(s.bits^);
    IF len * wordSize < n THEN len := (n + wordSize - 1) DIV wordSize END;
    NEW(new, len);
    i := 0; WHILE i < LEN(s.bits^) DO new[i] := s.bits[i]; INC(i) END;
    WHILE i < len DO new[i] := {}; INC(i) END;
    s.bits := new
  END;
  IF n > s.count THEN s.count := n END
END Grow;

(* a new, empty set of size n *)
PROCEDURE New* (n: LONGINT): Set;
  VAR s: Set; i, len: LONGINT;
BEGIN
  IF n < 0 THEN n := 0 END;
  len := (n + wordSize - 1) DIV wordSize; IF len = 0 THEN len := 1 END;
  NEW(s); NEW(s.bits, len); s.count := n;
  i := 0; WHILE i < len DO s.bits[i] := {}; INC(i) END;
  RETURN s
END New;

(* the size of s *)
PROCEDURE (s: Set) Count* (): LONGINT;
BEGIN RETURN s.count
END Count;

(* whether i is in s *)
PROCEDURE (s: Set) Get* (i: LONGINT): BOOLEAN;
BEGIN
  RETURN (i >= 0) & (i < s.count) & (SHORT(i MOD wordSize) IN s.bits[i DIV wordSize])
END Get;

(* put i in s if val, else take it out; s grows to hold i *)
PROCEDURE (s: Set) Set* (i: LONGINT; val: BOOLEAN);
BEGIN
  ASSERT(i >= 0);
  IF val THEN
    Grow(s, i + 1); INCL(s.bits[i DIV wordSize], SHORT(i MOD wordSize))
  ELSIF i < s.count THEN EXCL(s.bits[i DIV wordSize], SHORT(i MOD wordSize))
  END
END Set;

(* word i of s, {} past its end *)
PROCEDURE Word (s: Set; i: LONGINT): SET;
BEGIN
  IF i < LEN(s.bits^) THEN RETURN s.bits[i] ELSE RETURN {} END
END Word;

(* a copy of s *)
PROCEDURE (s: Set) Clone* (): Set;
  VAR c: Set; i: LONGINT;
BEGIN
  c := New(s.count);  (* c.bits may be shorter than s.bits, whose words past count are {} *)
  i := 0; WHILE i < LEN(c.bits^) DO c.bits[i] := Word(s, i); INC(i) END;
  RETURN c
END Clone;

(* make s every element 0 .. Count-1 *)
PROCEDURE (s: Set) Fill*;
  VAR i: LONGINT;
BEGIN
  i := 0; WHILE i < s.count DO INCL(s.bits[i DIV wordSize], SHORT(i MOD wordSize)); INC(i) END
END Fill;

(* make s empty; its size stays *)
PROCEDURE (s: Set) Clear*;
  VAR i: LONGINT;
BEGIN
  i := 0; WHILE i < LEN(s.bits^) DO s.bits[i] := {}; INC(i) END
END Clear;

(* the number of elements *)
PROCEDURE (s: Set) Elements* (): LONGINT;
  VAR i, n: LONGINT; j: INTEGER; w: SET;
BEGIN
  n := 0; i := 0;
  WHILE i < LEN(s.bits^) DO
    w := s.bits[i];
    IF w # {} THEN j := 0; WHILE j < wordSize DO IF j IN w THEN INC(n) END; INC(j) END END;
    INC(i)
  END;
  RETURN n
END Elements;

(* whether s and s2 hold the same elements, whatever their sizes *)
PROCEDURE (s: Set) Equals* (s2: Set): BOOLEAN;
  VAR i, len: LONGINT;
BEGIN
  len := LEN(s.bits^); IF LEN(s2.bits^) > len THEN len := LEN(s2.bits^) END;
  i := 0; WHILE (i < len) & (Word(s, i) = Word(s2, i)) DO INC(i) END;
  RETURN i = len
END Equals;

(* whether s and s2 have an element in common *)
PROCEDURE (s: Set) Intersects* (s2: Set): BOOLEAN;
  VAR i, len: LONGINT;
BEGIN
  len := LEN(s.bits^); IF LEN(s2.bits^) < len THEN len := LEN(s2.bits^) END;
  i := 0; WHILE (i < len) & (s.bits[i] * s2.bits[i] = {}) DO INC(i) END;
  RETURN i < len
END Intersects;

(* whether every element of s2 is in s *)
PROCEDURE (s: Set) Includes* (s2: Set): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(s2.bits^)) & (s2.bits[i] - Word(s, i) = {}) DO INC(i) END;
  RETURN i = LEN(s2.bits^)
END Includes;

(* s := s + s2 *)
PROCEDURE (s: Set) Or* (s2: Set);
  VAR i: LONGINT;
BEGIN
  Grow(s, s2.count);
  i := 0; WHILE i < LEN(s.bits^) DO s.bits[i] := s.bits[i] + Word(s2, i); INC(i) END
END Or;

(* s := s * s2 *)
PROCEDURE (s: Set) And* (s2: Set);
  VAR i: LONGINT;
BEGIN
  Grow(s, s2.count);
  i := 0; WHILE i < LEN(s.bits^) DO s.bits[i] := s.bits[i] * Word(s2, i); INC(i) END
END And;

(* s := s - s2 *)
PROCEDURE (s: Set) Subtract* (s2: Set);
  VAR i, len: LONGINT;
BEGIN
  len := LEN(s.bits^); IF LEN(s2.bits^) < len THEN len := LEN(s2.bits^) END;
  i := 0; WHILE i < len DO s.bits[i] := s.bits[i] - s2.bits[i]; INC(i) END
END Subtract;

(* s := the elements of 0 .. Count-1 not in s *)
PROCEDURE (s: Set) Not*;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE i < s.count DO
    IF SHORT(i MOD wordSize) IN s.bits[i DIV wordSize] THEN
      EXCL(s.bits[i DIV wordSize], SHORT(i MOD wordSize))
    ELSE INCL(s.bits[i DIV wordSize], SHORT(i MOD wordSize))
    END;
    INC(i)
  END
END Not;

END BitSet.
