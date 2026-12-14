MODULE CalcMain;
IMPORT Args, Out, CalcS, CalcP;
VAR b: CalcS.Buffer; name: ARRAY 256 OF CHAR;
PROCEDURE Error (n: INTEGER; pos: LONGINT);
BEGIN INC(CalcS.errors); Out.String("error "); Out.Int(n, 0); Out.String(" at "); Out.Int(pos, 0); Out.Ln
END Error;
BEGIN
  Args.Get(1, name); b := CalcS.OpenFile(name);
  IF b = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln; HALT(2) END;
  CalcS.Reset(b, Error); CalcP.Parse
END CalcMain.
