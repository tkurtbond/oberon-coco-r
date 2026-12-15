(* CocoMap: pococo -map, which reads a compiler's messages on standard
   input and writes them to standard output, each that names a place in
   grammar text that pococo -lines copied into a parser naming that
   place in the grammar instead (PLAN.md E18). It stands in for C#'s
   -lines, which writes #line directives, as Oberon has none.

   A message names a place as "file:line:col:", at its start, as poc's
   do. With -lines, ParserGen.CopySourcePart writes the comment
   (*@grammar:line:col*) before each piece of the grammar's text it
   copies, and (*@*) after it. A place in file between the two is in
   that piece: on its first line, col counts from the grammar's col; on
   the lines after, the blanks that start the line in the grammar
   replace those that start it in file, which hold the parser's indent
   instead. The files are opened as the messages and the comments name
   them, so run it where the compiler ran, with pococo run there too or
   given the grammar's full path. A message about any other place, or
   about a file it cannot read, is written as it came.

   GPL v2 or later: see COPYING and README.md. *)
MODULE CocoMap;

IMPORT Files, In, Out, Tab;

CONST
  CR = 0DX; LF = 0AX;

TYPE
  String = POINTER TO ARRAY OF CHAR;
  Lines = POINTER TO ARRAY OF LONGINT;

  (* a piece of grammar text in a generated file, from (line, col) up
     to (endLine, endCol), which is (gLine, gCol) in the grammar gName *)
  Piece = POINTER TO PieceDesc;
  PieceDesc = RECORD
    line, col, endLine, endCol: LONGINT;
    gName: String;
    gLine, gCol: LONGINT;
    next: Piece
  END;

  (* a file read whole, its lines and the pieces marked in it; text is
     NIL if it could not be read *)
  File = POINTER TO FileDesc;
  FileDesc = RECORD
    name: String;
    text: String;
    start: Lines;  (* start[i] is where line i begins, from 1 *)
    nLines: LONGINT;
    pieces: Piece;
    next: File
  END;

VAR
  files: File;  (* those read so far *)

PROCEDURE Length (s: ARRAY OF CHAR): LONGINT;
  VAR i: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(s)) & (s[i] # 0X) DO INC(i) END;
  RETURN i
END Length;

(* s[beg .. end-1] as a String *)
PROCEDURE Sub (s: ARRAY OF CHAR; beg, end: LONGINT): String;
  VAR r: String; i: LONGINT;
BEGIN
  NEW(r, end - beg + 1);
  FOR i := beg TO end - 1 DO r[i - beg] := s[i] END;
  r[end - beg] := 0X;
  RETURN r
END Sub;

(* the digits at s[i] as n, i after them; FALSE if there are none *)
PROCEDURE Number (s: ARRAY OF CHAR; VAR i, n: LONGINT): BOOLEAN;
  VAR j: LONGINT;
BEGIN
  j := i; n := 0;
  WHILE (i < LEN(s)) & (s[i] >= "0") & (s[i] <= "9") & (n < 100000000) DO
    n := n * 10 + ORD(s[i]) - ORD("0"); INC(i)
  END;
  RETURN i > j
END Number;

(* the lines of f.text, each ended by CR LF, LF or CR *)
PROCEDURE SplitLines (f: File);
  VAR i, n: LONGINT; new: Lines;

  PROCEDURE Add (pos: LONGINT);
    VAR k: LONGINT;
  BEGIN
    INC(f.nLines);
    IF f.nLines >= LEN(f.start^) THEN
      NEW(new, 2 * LEN(f.start^));
      FOR k := 0 TO LEN(f.start^) - 1 DO new[k] := f.start[k] END;
      f.start := new
    END;
    f.start[f.nLines] := pos
  END Add;

BEGIN
  NEW(f.start, 64); f.nLines := 0; Add(0);
  n := LEN(f.text^) - 1; i := 0;
  WHILE i < n DO
    IF f.text[i] = CR THEN
      IF (i + 1 < n) & (f.text[i + 1] = LF) THEN INC(i) END;
      Add(i + 1)
    ELSIF f.text[i] = LF THEN Add(i + 1)
    END;
    INC(i)
  END
END SplitLines;

(* the pieces marked in f, in the order they come *)
PROCEDURE FindPieces (f: File);
  VAR i, j, k, n, line, col, gLine, gCol: LONGINT; open, last: Piece;
BEGIN
  n := LEN(f.text^) - 1; i := 0; line := 1; col := 1; open := NIL; last := NIL;
  WHILE i < n DO
    IF (f.text[i] = "(") & (i + 3 < n) & (f.text[i + 1] = "*") & (f.text[i + 2] = "@") THEN
      j := i + 3;  (* the comment's end *)
      WHILE (j + 1 < n) & ((f.text[j] # "*") OR (f.text[j + 1] # ")")) & (f.text[j] # LF) DO INC(j) END;
      IF (j + 1 < n) & (f.text[j] = "*") & (f.text[j + 1] = ")") THEN
        IF j = i + 3 THEN  (* (*@*): the piece open ends here *)
          IF open # NIL THEN
            open.endLine := line; open.endCol := col;
            IF last = NIL THEN f.pieces := open ELSE last.next := open END;
            last := open; open := NIL
          END
        ELSE  (* (*@grammar:line:col*) *)
          k := j - 1; WHILE (k > i + 3) & (f.text[k] # ":") DO DEC(k) END;
          DEC(k); WHILE (k > i + 3) & (f.text[k] # ":") DO DEC(k) END;
          gLine := 0; gCol := 0;
          IF k > i + 3 THEN
            INC(k);
            IF Number(f.text^, k, gLine) & (f.text[k] = ":") THEN
              INC(k); IF ~Number(f.text^, k, gCol) OR (k # j) THEN gLine := 0 END
            ELSE gLine := 0
            END
          END;
          IF gLine > 0 THEN
            k := j - 1; WHILE f.text[k] # ":" DO DEC(k) END;
            DEC(k); WHILE f.text[k] # ":" DO DEC(k) END;
            NEW(open); open.gName := Sub(f.text^, i + 3, k);
            open.gLine := gLine; open.gCol := gCol; open.next := NIL;
            open.line := line; open.col := col + (j + 2 - i)
          END
        END;
        INC(col, j + 2 - i); i := j + 2
      ELSE INC(col); INC(i)
      END
    ELSE
      IF f.text[i] = LF THEN INC(line); col := 1 ELSE INC(col) END;
      INC(i)
    END
  END
END FindPieces;

(* the file called name, read once *)
PROCEDURE Get (name: ARRAY OF CHAR): File;
  VAR f: File; h: Files.File; r: Files.Rider; len: LONGINT;
BEGIN
  f := files; WHILE (f # NIL) & (f.name^ # name) DO f := f.next END;
  IF f = NIL THEN
    NEW(f); f.name := Sub(name, 0, Length(name)); f.text := NIL; f.pieces := NIL;
    f.next := files; files := f;
    h := Files.Old(name);
    IF h # NIL THEN
      len := Files.Length(h); NEW(f.text, len + 1);
      Files.Set(r, h, 0); Files.ReadBytes(r, f.text^, len); Files.Close(h);
      IF r.res # 0 THEN f.text := NIL
      ELSE f.text[len] := 0X; SplitLines(f); FindPieces(f)
      END
    END
  END;
  RETURN f
END Get;

(* the blanks that start line n of f; 0 if f has no such line *)
PROCEDURE Lead (f: File; n: LONGINT): LONGINT;
  VAR i, k: LONGINT;
BEGIN
  k := 0;
  IF (f.text # NIL) & (n >= 1) & (n <= f.nLines) THEN
    i := f.start[n]; WHILE f.text[i + k] = " " DO INC(k) END
  END;
  RETURN k
END Lead;

(* (line, col) is before (line2, col2) *)
PROCEDURE Before (line, col, line2, col2: LONGINT): BOOLEAN;
BEGIN RETURN (line < line2) OR (line = line2) & (col < col2)
END Before;

(* write s, with its place mapped if it is in a piece *)
PROCEDURE MapLine (s: ARRAY OF CHAR);
  VAR i, j, n, line, col, gLine, gCol: LONGINT; f: File; p: Piece; t: String;
BEGIN
  n := Length(s); i := 1;
  (* the first "file:line:col:" *)
  LOOP
    WHILE (i < n) & (s[i] # ":") DO INC(i) END;
    IF i >= n THEN EXIT END;
    j := i + 1;
    IF Number(s, j, line) & (j < n) & (s[j] = ":") THEN
      INC(j); IF Number(s, j, col) & (j < n) & (s[j] = ":") THEN EXIT END
    END;
    INC(i)
  END;
  p := NIL;
  IF i < n THEN
    t := Sub(s, 0, i); f := Get(t^);
    p := f.pieces;
    WHILE (p # NIL) & ~(~Before(line, col, p.line, p.col) & Before(line, col, p.endLine, p.endCol)) DO
      p := p.next
    END
  END;
  IF p = NIL THEN Out.String(s)
  ELSE
    IF line = p.line THEN gLine := p.gLine; gCol := p.gCol + col - p.col
    ELSE
      gLine := p.gLine + line - p.line;
      gCol := col - Lead(f, line) + Lead(Get(p.gName^), gLine)
    END;
    Out.String(p.gName^); Out.Char(":"); Out.Int(gLine, 0); Out.Char(":"); Out.Int(gCol, 0);
    t := Sub(s, j, n); Out.String(t^)
  END;
  Out.Ln
END MapLine;

(* read the messages on standard input, a line at a time, and write
   them mapped *)
PROCEDURE Run*;
  VAR s, new: String; n, k: LONGINT; ch: CHAR;
BEGIN
  files := NIL; NEW(s, 256); n := 0;
  LOOP
    In.Char(ch);
    IF ~In.Done OR (ch = LF) THEN
      IF (n > 0) & (s[n - 1] = CR) THEN DEC(n) END;
      s[n] := 0X;
      IF In.Done OR (n > 0) THEN MapLine(s^) END;
      IF ~In.Done THEN EXIT END;
      n := 0
    ELSE
      IF n + 1 >= LEN(s^) THEN
        NEW(new, 2 * LEN(s^));
        FOR k := 0 TO n - 1 DO new[k] := s[k] END;
        s := new
      END;
      s[n] := ch; INC(n)
    END
  END;
  files := NIL
END Run;

END CocoMap.
