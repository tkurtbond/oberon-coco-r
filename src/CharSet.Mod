(* CharSet: a set of characters, as in Coco/R for C# (DFA.cs, CharSet)
   (PLAN.md D4.2a).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   A set is a list of ranges, in ascending order, that neither overlap
   nor touch. Its elements are code points, 0 .. maxChar. The C# version
   adds one character at a time; this one works on whole ranges. *)
MODULE CharSet;

CONST
  maxChar* = 10FFFFH;  (* the largest element, and the top of Fill: the largest code point, where C#'s is 0FFFFH, its char (PLAN.md D8) *)

TYPE
  Range* = POINTER TO RangeDesc;
  RangeDesc* = RECORD
    from-, to-: LONGINT;  (* the characters from .. to *)
    next-: Range
  END;

  Set* = POINTER TO SetDesc;
  SetDesc* = RECORD
    head-: Range  (* the first range, or NIL; read it, but change the set only by its methods *)
  END;

PROCEDURE NewRange (from, to: LONGINT; next: Range): Range;
  VAR r: Range;
BEGIN
  NEW(r); r.from := from; r.to := to; r.next := next; RETURN r
END NewRange;

(* a new, empty set *)
PROCEDURE New* (): Set;
  VAR s: Set;
BEGIN
  NEW(s); s.head := NIL; RETURN s
END New;

(* whether i is in s *)
PROCEDURE (s: Set) Get* (i: LONGINT): BOOLEAN;
  VAR r: Range;
BEGIN
  r := s.head; WHILE (r # NIL) & (r.to < i) DO r := r.next END;
  RETURN (r # NIL) & (r.from <= i)
END Get;

(* add from .. to to s *)
PROCEDURE (s: Set) SetRange* (from, to: LONGINT);
  VAR prev, r: Range;
BEGIN
  IF from < 0 THEN from := 0 END;
  IF to > maxChar THEN to := maxChar END;
  IF from <= to THEN
    (* skip the ranges that end before from-1 *)
    prev := NIL; r := s.head;
    WHILE (r # NIL) & (r.to < from - 1) DO prev := r; r := r.next END;
    IF (r = NIL) OR (r.from > to + 1) THEN  (* no range overlaps or touches *)
      r := NewRange(from, to, r);
      IF prev = NIL THEN s.head := r ELSE prev.next := r END
    ELSE  (* r overlaps or touches: widen it, and absorb those after it that do *)
      IF from < r.from THEN r.from := from END;
      IF to > r.to THEN r.to := to END;
      WHILE (r.next # NIL) & (r.next.from <= r.to + 1) DO
        IF r.next.to > r.to THEN r.to := r.next.to END;
        r.next := r.next.next
      END
    END
  END
END SetRange;

(* add i to s *)
PROCEDURE (s: Set) Set* (i: LONGINT);
BEGIN s.SetRange(i, i)
END Set;

(* a copy of s *)
PROCEDURE (s: Set) Clone* (): Set;
  VAR c: Set; r, last, n: Range;
BEGIN
  c := New(); last := NIL; r := s.head;
  WHILE r # NIL DO
    n := NewRange(r.from, r.to, NIL);
    IF last = NIL THEN c.head := n ELSE last.next := n END;
    last := n; r := r.next
  END;
  RETURN c
END Clone;

(* whether s and s2 hold the same elements *)
PROCEDURE (s: Set) Equals* (s2: Set): BOOLEAN;
  VAR p, q: Range;
BEGIN
  p := s.head; q := s2.head;
  WHILE (p # NIL) & (q # NIL) & (p.from = q.from) & (p.to = q.to) DO p := p.next; q := q.next END;
  RETURN (p = NIL) & (q = NIL)
END Equals;

(* the number of elements *)
PROCEDURE (s: Set) Elements* (): LONGINT;
  VAR r: Range; n: LONGINT;
BEGIN
  n := 0; r := s.head; WHILE r # NIL DO INC(n, r.to - r.from + 1); r := r.next END;
  RETURN n
END Elements;

(* the smallest element, or -1 if s is empty *)
PROCEDURE (s: Set) First* (): LONGINT;
BEGIN
  IF s.head = NIL THEN RETURN -1 ELSE RETURN s.head.from END
END First;

(* s := s + s2 *)
PROCEDURE (s: Set) Or* (s2: Set);
  VAR r: Range;
BEGIN
  r := s2.head; WHILE r # NIL DO s.SetRange(r.from, r.to); r := r.next END
END Or;

(* s := s * s2 *)
PROCEDURE (s: Set) And* (s2: Set);
  VAR p, q, last, n: Range; from, to: LONGINT;
BEGIN
  p := s.head; q := s2.head; s.head := NIL; last := NIL;
  WHILE (p # NIL) & (q # NIL) DO
    from := p.from; IF q.from > from THEN from := q.from END;
    to := p.to; IF q.to < to THEN to := q.to END;
    IF from <= to THEN
      n := NewRange(from, to, NIL);
      IF last = NIL THEN s.head := n ELSE last.next := n END;
      last := n
    END;
    IF p.to < q.to THEN p := p.next ELSE q := q.next END
  END
END And;

(* s := s - s2 *)
PROCEDURE (s: Set) Subtract* (s2: Set);
  VAR p, q, last, n: Range; from: LONGINT;
BEGIN
  p := s.head; q := s2.head; s.head := NIL; last := NIL;
  WHILE p # NIL DO
    from := p.from;  (* what is left of p starts here *)
    WHILE (q # NIL) & (q.to < from) DO q := q.next END;
    WHILE (q # NIL) & (q.from <= p.to) & (from <= p.to) DO  (* q takes a piece out of p *)
      IF q.from > from THEN
        n := NewRange(from, q.from - 1, NIL);
        IF last = NIL THEN s.head := n ELSE last.next := n END;
        last := n
      END;
      IF q.to < p.to THEN from := q.to + 1; q := q.next ELSE from := p.to + 1 END  (* q may reach the next p *)
    END;
    IF from <= p.to THEN
      n := NewRange(from, p.to, NIL);
      IF last = NIL THEN s.head := n ELSE last.next := n END;
      last := n
    END;
    p := p.next
  END
END Subtract;

(* whether every element of s2 is in s *)
PROCEDURE (s: Set) Includes* (s2: Set): BOOLEAN;
  VAR p, q: Range;
BEGIN
  p := s.head; q := s2.head;
  WHILE q # NIL DO
    WHILE (p # NIL) & (p.to < q.from) DO p := p.next END;
    IF (p = NIL) OR (p.from > q.from) OR (p.to < q.to) THEN RETURN FALSE END;
    q := q.next
  END;
  RETURN TRUE
END Includes;

(* whether s and s2 have an element in common *)
PROCEDURE (s: Set) Intersects* (s2: Set): BOOLEAN;
  VAR p, q: Range;
BEGIN
  p := s.head; q := s2.head;
  WHILE (p # NIL) & (q # NIL) DO
    IF p.to < q.from THEN p := p.next
    ELSIF q.to < p.from THEN q := q.next
    ELSE RETURN TRUE
    END
  END;
  RETURN FALSE
END Intersects;

(* make s every character, 0 .. maxChar *)
PROCEDURE (s: Set) Fill*;
BEGIN
  s.head := NewRange(0, maxChar, NIL)
END Fill;

END CharSet.
