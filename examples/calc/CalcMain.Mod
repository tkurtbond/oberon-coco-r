MODULE CalcMain;
IMPORT Args, Out, CalcS, CalcP;
VAR b: CalcS.Buffer; name: ARRAY 256 OF CHAR; errors: CalcP.Errors;

(* V2.2's error procedure, until PLAN.md D3.5 gives the parser its own
   Errors. A syntax error is at the lookahead token, whose column
   CalcS.nextCol counts from 0; an unclosed comment comes with its
   position only. *)
PROCEDURE Error (n: INTEGER; pos: LONGINT);
BEGIN
  INC(CalcS.errors);
  IF n = CalcS.commentNotClosed THEN errors.Error(0, 0, "comment not closed")
  ELSE errors.SynErr(CalcS.nextLine, CalcS.nextCol + 1, n)
  END
END Error;

BEGIN
  Args.Get(1, name); b := CalcS.OpenFile(name);
  IF b = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln; HALT(2) END;
  errors := CalcP.NewErrors(); errors.fileName := CalcS.NewString(name);
  CalcS.Reset(b, Error); CalcP.Parse;
  IF CalcS.errors > 0 THEN HALT(1) END
END CalcMain.
