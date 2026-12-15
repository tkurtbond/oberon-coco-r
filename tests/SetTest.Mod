(* SetTest: tests of BitSet, CharSet and Tab's lists (PLAN.md D4.2).
   It prints a few sets made by each operation, then checks every
   operation against a plain array of BOOLEAN on random sets, and the
   lists' numbering as they grow, and prints how many checks failed.

   Part of the Oberon port of Coco/R; GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md. *)
MODULE SetTest;

IMPORT Out, BitSet, CharSet, Tab;

CONST
  max = 300;  (* the random tests use elements 0 .. max-1 *)
  rounds = 2000;

TYPE
  Bools = ARRAY max OF BOOLEAN;

VAR
  seed: LONGINT;
  failed, checks: LONGINT;

(* a pseudo-random number in 0 .. n-1 *)
PROCEDURE Random (n: LONGINT): LONGINT;
BEGIN
  (* Park and Miller's minimal standard, by Schrage's method so as not to overflow *)
  seed := 16807 * (seed MOD 127773) - 2836 * (seed DIV 127773);
  IF seed <= 0 THEN INC(seed, 2147483647) END;
  RETURN seed MOD n
END Random;

PROCEDURE Check (ok: BOOLEAN; what: ARRAY OF CHAR);
BEGIN
  INC(checks);
  IF ~ok THEN
    INC(failed);
    IF failed <= 10 THEN Out.String("failed: "); Out.String(what); Out.Ln END
  END
END Check;

PROCEDURE Bool (b: BOOLEAN);
BEGIN
  IF b THEN Out.String("TRUE") ELSE Out.String("FALSE") END
END Bool;

PROCEDURE WriteChars (name: ARRAY OF CHAR; s: CharSet.Set);
  VAR r: CharSet.Range;
BEGIN
  Out.String(name); Out.String(" = {");
  r := s.head;
  WHILE r # NIL DO
    Out.Int(r.from, 0);
    IF r.to > r.from THEN Out.String(".."); Out.Int(r.to, 0) END;
    r := r.next;
    IF r # NIL THEN Out.String(", ") END
  END;
  Out.String("} elements "); Out.Int(s.Elements(), 0);
  Out.String(" first "); Out.Int(s.First(), 0); Out.Ln
END WriteChars;

PROCEDURE WriteBits (name: ARRAY OF CHAR; s: BitSet.Set);
  VAR i: LONGINT; first: BOOLEAN;
BEGIN
  Out.String(name); Out.String(" = {"); first := TRUE;
  FOR i := 0 TO s.Count() - 1 DO
    IF s.Get(i) THEN
      IF ~first THEN Out.String(", ") END;
      Out.Int(i, 0); first := FALSE
    END
  END;
  Out.String("} count "); Out.Int(s.Count(), 0);
  Out.String(" elements "); Out.Int(s.Elements(), 0); Out.Ln
END WriteBits;

PROCEDURE Chars (from, to: LONGINT): CharSet.Set;
  VAR s: CharSet.Set;
BEGIN
  s := CharSet.New(); s.SetRange(from, to); RETURN s
END Chars;

PROCEDURE FixedChars;
  VAR a, b, c: CharSet.Set;
BEGIN
  Out.String("CharSet"); Out.Ln;
  a := CharSet.New(); WriteChars("empty", a);
  a.Set(5); a.Set(7); a.Set(6); WriteChars("5, 7, 6", a);
  a.SetRange(10, 20); a.Set(9); a.SetRange(30, 40); WriteChars("+ 10..20, 9, 30..40", a);
  a.SetRange(15, 35); WriteChars("+ 15..35", a);
  a.SetRange(0, 3); WriteChars("+ 0..3", a);
  b := Chars(2, 100); b.Subtract(Chars(10, 19)); b.Subtract(Chars(50, 50)); b.Subtract(Chars(90, 200));
  WriteChars("2..100 - 10..19 - 50 - 90..200", b);
  c := a.Clone(); c.And(b); WriteChars("a * b", c);
  c := a.Clone(); c.Or(b); WriteChars("a + b", c);
  c := a.Clone(); c.Subtract(b); WriteChars("a - b", c);
  c := CharSet.New(); c.Fill; WriteChars("ANY", c);
  c.Subtract(Chars(1, 10FFFEH)); WriteChars("ANY - 1..10FFFEH", c);
  c := Chars(0, CharSet.maxChar + 10); WriteChars("0..maxChar+10", c);
  Out.String("a includes 10..40: "); Bool(a.Includes(Chars(10, 40)));
  Out.String(", 4..10: "); Bool(a.Includes(Chars(4, 10)));
  Out.String("; a intersects 41..100: "); Bool(a.Intersects(Chars(41, 100)));
  Out.String(", 40..41: "); Bool(a.Intersects(Chars(40, 41))); Out.Ln
END FixedChars;

PROCEDURE FixedBits;
  VAR a, b, c: BitSet.Set;
BEGIN
  Out.String("BitSet"); Out.Ln;
  a := BitSet.New(10); WriteBits("New(10)", a);
  a.Fill; WriteBits("Fill", a);
  a.Set(3, FALSE); a.Set(40, TRUE); WriteBits("- 3 + 40", a);
  a.Not; WriteBits("Not", a);
  b := BitSet.New(5); b.Set(3, TRUE); b.Set(100, TRUE); WriteBits("b", b);
  c := a.Clone(); c.Or(b); WriteBits("a + b", c);
  c := a.Clone(); c.And(b); WriteBits("a * b", c);
  c := b.Clone(); c.Subtract(a); WriteBits("b - a", c);
  c.Clear; WriteBits("Clear", c);
  Out.String("Get(1000): "); Bool(c.Get(1000));
  Out.String("; a includes b: "); Bool(a.Includes(b));
  Out.String("; a intersects b: "); Bool(a.Intersects(b));
  c := BitSet.New(200); c.Set(3, TRUE); c.Set(100, TRUE);
  Out.String("; b equals {3, 100} of size 200: "); Bool(b.Equals(c)); Out.Ln
END FixedBits;

(* a random char set and its array: a few ranges *)
PROCEDURE RandomChars (VAR s: CharSet.Set; VAR v: Bools);
  VAR i, n, from, to, k: LONGINT;
BEGIN
  s := CharSet.New(); FOR i := 0 TO max - 1 DO v[i] := FALSE END;
  n := Random(6);
  FOR k := 1 TO n DO
    from := Random(max); to := from + Random(40) - 5; IF to >= max THEN to := max - 1 END;
    s.SetRange(from, to);
    FOR i := from TO to DO v[i] := TRUE END
  END
END RandomChars;

PROCEDURE RandomBits (VAR s: BitSet.Set; VAR v: Bools);
  VAR i, n, k: LONGINT;
BEGIN
  s := BitSet.New(Random(max)); FOR i := 0 TO max - 1 DO v[i] := FALSE END;
  n := Random(30);
  FOR k := 1 TO n DO i := Random(max); s.Set(i, TRUE); v[i] := TRUE END
END RandomBits;

PROCEDURE SameChars (s: CharSet.Set; VAR v: Bools): BOOLEAN;
  VAR i, n, first: LONGINT; r, prev: CharSet.Range;
BEGIN
  (* the ranges are ascending, neither overlap nor touch *)
  r := s.head; prev := NIL;
  WHILE r # NIL DO
    IF (r.from > r.to) OR (prev # NIL) & (prev.to + 1 >= r.from) THEN RETURN FALSE END;
    prev := r; r := r.next
  END;
  n := 0; first := -1;
  FOR i := 0 TO max - 1 DO
    IF s.Get(i) # v[i] THEN RETURN FALSE END;
    IF v[i] THEN INC(n); IF first < 0 THEN first := i END END
  END;
  RETURN (s.Elements() = n) & (s.First() = first)
END SameChars;

PROCEDURE SameBits (s: BitSet.Set; VAR v: Bools): BOOLEAN;
  VAR i, n: LONGINT;
BEGIN
  n := 0;
  FOR i := 0 TO max - 1 DO
    IF s.Get(i) # v[i] THEN RETURN FALSE END;
    IF v[i] THEN INC(n) END
  END;
  RETURN s.Elements() = n
END SameBits;

PROCEDURE RandomCharTests;
  VAR a, b, c: CharSet.Set; va, vb, vc: Bools; i, k: LONGINT; incl, inter, eq: BOOLEAN;
BEGIN
  FOR k := 1 TO rounds DO
    RandomChars(a, va); RandomChars(b, vb);
    IF Random(4) = 0 THEN b := a.Clone(); vb := va END;
    Check(SameChars(a, va), "CharSet ranges");
    incl := TRUE; inter := FALSE; eq := TRUE;
    FOR i := 0 TO max - 1 DO
      IF vb[i] & ~va[i] THEN incl := FALSE END;
      IF va[i] & vb[i] THEN inter := TRUE END;
      IF va[i] # vb[i] THEN eq := FALSE END
    END;
    Check(a.Includes(b) = incl, "CharSet Includes");
    Check(a.Intersects(b) = inter, "CharSet Intersects");
    Check(a.Equals(b) = eq, "CharSet Equals");
    c := a.Clone(); c.Or(b); FOR i := 0 TO max - 1 DO vc[i] := va[i] OR vb[i] END;
    Check(SameChars(c, vc), "CharSet Or");
    c := a.Clone(); c.And(b); FOR i := 0 TO max - 1 DO vc[i] := va[i] & vb[i] END;
    Check(SameChars(c, vc), "CharSet And");
    c := a.Clone(); c.Subtract(b); FOR i := 0 TO max - 1 DO vc[i] := va[i] & ~vb[i] END;
    Check(SameChars(c, vc), "CharSet Subtract");
    Check(SameChars(a, va), "CharSet Clone shares nothing")
  END
END RandomCharTests;

PROCEDURE RandomBitTests;
  VAR a, b, c: BitSet.Set; va, vb, vc: Bools; i, k, n: LONGINT; incl, inter, eq: BOOLEAN;
BEGIN
  FOR k := 1 TO rounds DO
    RandomBits(a, va); RandomBits(b, vb);
    IF Random(4) = 0 THEN b := a.Clone(); vb := va END;
    Check(SameBits(a, va), "BitSet Set");
    incl := TRUE; inter := FALSE; eq := TRUE;
    FOR i := 0 TO max - 1 DO
      IF vb[i] & ~va[i] THEN incl := FALSE END;
      IF va[i] & vb[i] THEN inter := TRUE END;
      IF va[i] # vb[i] THEN eq := FALSE END
    END;
    Check(a.Includes(b) = incl, "BitSet Includes");
    Check(a.Intersects(b) = inter, "BitSet Intersects");
    Check(a.Equals(b) = eq, "BitSet Equals");
    c := a.Clone(); c.Or(b); FOR i := 0 TO max - 1 DO vc[i] := va[i] OR vb[i] END;
    Check(SameBits(c, vc), "BitSet Or");
    c := a.Clone(); c.And(b); FOR i := 0 TO max - 1 DO vc[i] := va[i] & vb[i] END;
    Check(SameBits(c, vc), "BitSet And");
    c := a.Clone(); c.Subtract(b); FOR i := 0 TO max - 1 DO vc[i] := va[i] & ~vb[i] END;
    Check(SameBits(c, vc), "BitSet Subtract");
    c := a.Clone(); c.Not; n := c.Count();
    FOR i := 0 TO max - 1 DO vc[i] := (i < n) & ~va[i] END;
    Check(SameBits(c, vc), "BitSet Not");
    c.Fill; FOR i := 0 TO max - 1 DO vc[i] := i < n END;
    Check(SameBits(c, vc), "BitSet Fill");
    Check(SameBits(a, va), "BitSet Clone shares nothing")
  END
END RandomBitTests;

(* Tab's lists number what they hold, and grow past their first array *)
PROCEDURE ListTests;
  VAR tab: Tab.Tab; i: INTEGER; name: ARRAY 8 OF CHAR; sym: Tab.Symbol; n: Tab.Node;
    c: Tab.CharClass;
BEGIN
  tab := Tab.New(NIL);
  FOR i := 0 TO 99 DO
    name[0] := CHR(ORD("a") + i DIV 26); name[1] := CHR(ORD("a") + i MOD 26); name[2] := 0X;
    sym := tab.NewSym(Tab.t, name, i); Check(sym.n = i + 1, "terminal number");  (* EOF is 0 *)
    name[0] := CAP(name[0]);
    sym := tab.NewSym(Tab.nt, name, i); Check(sym.n = i, "nonterminal number");
    name[3] := 0X; name[2] := name[1]; name[1] := CHR(ORD("a") + i DIV 26); name[0] := "$";
    sym := tab.NewSym(Tab.pr, name, i);
    c := tab.NewCharClass(name, CharSet.New()); Check(c.n = i, "class number")
  END;
  FOR i := 0 TO 999 DO n := tab.NewNode(Tab.eps, NIL, i); Check(n.n = i + 1, "node number") END;  (* node 0 is Tab's dummy *)
  Check((tab.terminals.count = 101) & (tab.nonterminals.count = 100) & (tab.pragmas.count = 100)
    & (tab.classes.count = 100) & (tab.nodes.count = 1001), "list counts");
  Check(tab.terminals.Get(0) = tab.eofSy, "EOF is terminal 0");
  FOR i := 0 TO 99 DO
    sym := tab.terminals.Get(i + 1); Check(sym.line = i, "terminal Get");
    sym := tab.nonterminals.Get(i); Check(sym.line = i, "nonterminal Get");
    sym := tab.pragmas.Get(i); Check(sym.line = i, "pragma Get");
    c := tab.classes.Get(i); Check(c.n = i, "class Get")
  END;
  FOR i := 0 TO 999 DO n := tab.nodes.Get(i + 1); Check(n.line = i, "node Get") END;
  sym := tab.FindSym("dv"); Check(sym.n = 100, "FindSym terminal");
  sym := tab.FindSym("Dv"); Check(sym.n = 99, "FindSym nonterminal");
  Check(tab.FindSym("$aa") = NIL, "FindSym skips pragmas");
  Check(tab.FindCharClass("$dv") = tab.classes.Get(99), "FindCharClass");
  tab.DeleteNodes; Check(tab.nodes.count = 1, "DeleteNodes leaves node 0")
END ListTests;

BEGIN
  seed := 1; failed := 0; checks := 0;
  FixedChars; FixedBits;
  RandomCharTests; RandomBitTests; ListTests;
  Out.Int(checks, 0); Out.String(" checks, "); Out.Int(failed, 0); Out.String(" failed"); Out.Ln
END SetTest.
