MODULE ConfMain;
(* confmain file: reads the settings in file, and reports errors and
   warnings on standard output, as "line L, column C: message", with a
   count at the end. A program that reports errors its own way extends
   the parser's Errors. *)
IMPORT Args, Out, Err, ConfS, ConfP;

TYPE
  Errors = POINTER TO ErrorsDesc;
  ErrorsDesc = RECORD (ConfP.ErrorsDesc)
    warnings: LONGINT
  END;

VAR
  name: ARRAY 256 OF CHAR; b: ConfS.Buffer; p: ConfP.Parser; e: Errors;

PROCEDURE Report(line, col: LONGINT; kind, msg: ARRAY OF CHAR);
BEGIN
  Out.String("line "); Out.Int(line, 0); Out.String(", column ");
  Out.Int(col, 0); Out.String(": "); Out.String(kind); Out.String(msg); Out.Ln
END Report;

PROCEDURE (e: Errors) Error*(line, col, pos: LONGINT; msg: ARRAY OF CHAR);
BEGIN
  Report(line, col, "", msg); INC(e.count)
END Error;

PROCEDURE (e: Errors) Warning*(line, col, pos: LONGINT; msg: ARRAY OF CHAR);
BEGIN
  Report(line, col, "warning: ", msg); INC(e.warnings)
END Warning;

BEGIN
  Args.Get(1, name); b := ConfS.OpenFile(name);
  IF b = NIL THEN Err.String("cannot read "); Err.String(name); Err.Ln; HALT(2) END;
  p := ConfP.NewParser(ConfS.NewScanner(b));
  NEW(e); e.count := 0; e.warnings := 0; e.fileName := NIL;
  p.errors := e; p.scanner.errors := e;
  p.Parse;
  Out.Int(p.settings, 0); Out.String(" settings, ");
  Out.Int(e.count, 0); Out.String(" errors, ");
  Out.Int(e.warnings, 0); Out.String(" warnings"); Out.Ln;
  IF e.count > 0 THEN HALT(1) END
END ConfMain.
