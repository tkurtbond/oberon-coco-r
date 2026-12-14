MODULE CalcMain;
IMPORT Args, Out, Texts, CRF, CalcS, CalcP;
VAR t: Texts.Text; name: ARRAY 256 OF CHAR; ok: BOOLEAN;
PROCEDURE Error (n: INTEGER; pos: LONGINT);
BEGIN INC(CalcS.errors); Out.String("error "); Out.Int(n, 0); Out.String(" at "); Out.Int(pos, 0); Out.Ln
END Error;
BEGIN
  Args.Get(1, name); NEW(t); CRF.Open(t, name, ok);
  CalcS.Reset(t, 0, Error); CalcP.Parse
END CalcMain.
