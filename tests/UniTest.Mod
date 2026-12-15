(* UniTest: runs the scanner that build/pococo generates from
   uni.ATG on uni.txt, and prints each token's line, column, byte
   position, kind and text (PLAN.md D8).

   unitest file: reads the file with OpenFile.
   unitest file n: reads it through a Source that gives at most n bytes
     at a time, so that characters, line ends and tokens are split
     between reads (PLAN.md E12).
   unitest -: reads standard input with OpenInput (PLAN.md E12).

   Part of the Oberon port of Coco/R; GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md. *)
MODULE UniTest;

IMPORT Out, Args, Files, UniS;

TYPE
  (* a file, at most n bytes at a time *)
  Chunks = POINTER TO ChunksDesc;
  ChunksDesc = RECORD (UniS.SourceDesc)
    r: Files.Rider;
    n: LONGINT
  END;

PROCEDURE (src: Chunks) Read*(VAR buf: ARRAY OF CHAR; beg, max: LONGINT): LONGINT;
  VAR i: LONGINT; ch: CHAR;
BEGIN
  IF max > src.n THEN max := src.n END;
  i := 0;
  WHILE i < max DO
    Files.Read(src.r, ch);
    IF src.r.eof THEN RETURN i END;
    buf[beg + i] := ch; INC(i)
  END;
  RETURN i
END Read;

PROCEDURE Run;
  VAR b: UniS.Buffer; s: UniS.Scanner; t: UniS.Token; name, arg: ARRAY 256 OF CHAR;
    src: Chunks; f: Files.File; i: INTEGER;
BEGIN
  Args.Get(1, name);
  IF name = "-" THEN b := UniS.OpenInput()
  ELSIF Args.argc > 2 THEN
    f := Files.Old(name);
    IF f = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln; HALT(1) END;
    NEW(src); Files.Set(src.r, f, 0);
    Args.Get(2, arg); src.n := 0; i := 0;
    WHILE arg[i] # 0X DO src.n := src.n * 10 + ORD(arg[i]) - ORD("0"); INC(i) END;
    b := UniS.OpenSource(src)
  ELSE
    b := UniS.OpenFile(name);
    IF b = NIL THEN Out.String("cannot read "); Out.String(name); Out.Ln; HALT(1) END
  END;
  s := UniS.NewScanner(b);
  REPEAT
    t := s.Scan();
    Out.Int(t.line, 3); Out.Char(":"); Out.Int(t.col, 0); Out.Char(" "); Out.Int(t.pos, 0); Out.Char(" ");
    Out.Int(t.kind, 2); Out.String(" ["); Out.String(t.val^); Out.Char("]"); Out.Ln
  UNTIL t.kind = UniS.EOFSym
END Run;

BEGIN
  Run
END UniTest.
