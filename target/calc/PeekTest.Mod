MODULE PeekTest;
IMPORT Out, CalcS;
VAR s: CalcS.Scanner; t: CalcS.Token;
PROCEDURE Show(what: ARRAY OF CHAR; t: CalcS.Token);
BEGIN Out.String(what); Out.Char(" "); Out.Int(t.kind, 0); Out.Char(" "); Out.String(t.val^);
  Out.Char(" "); Out.Int(t.line, 0); Out.Char(":"); Out.Int(t.col, 0); Out.Ln
END Show;
BEGIN
  s := CalcS.NewScanner(CalcS.OpenString("12 + (3)"));
  Show("scan", s.Scan());
  Show("peek", s.Peek()); Show("peek", s.Peek());
  s.ResetPeek; Show("peek", s.Peek());
  Show("scan", s.Scan()); Show("scan", s.Scan()); Show("peek", s.Peek());
  REPEAT t := s.Scan(); Show("scan", t) UNTIL t.kind = 0
END PeekTest.
