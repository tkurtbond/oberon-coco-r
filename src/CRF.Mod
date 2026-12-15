MODULE CRF;  (* plain text files for Coco/R built with poc *)

(* Part of the Oberon port of Coco/R. GPL v2 or later, with the Coco/R
   exceptions: see COPYING and README.md.

   Under the Oberon system Coco/R read and wrote Oberon texts, whose
   lines end in CR (0DX). Built with poc it reads and writes plain text
   files, whose lines end in LF (0AX) or CR LF. Open reads a file into a
   text with every line end made a CR, as the code generators expect of
   the frames; Store writes a text out with every CR made an LF.

   Open and Store are for any program; a compiler that Coco/R generated
   may use Open to read its source. Coco's Tab finds the frames and
   writes the generated modules with them (PLAN.md D4.6). *)

IMPORT Files, Texts, Platform;

CONST
  CR = 0DX; LF = 0AX;
  pathLength* = 256;


(* path := dir/name, or name when dir is "". *)
PROCEDURE Join* (dir, name: ARRAY OF CHAR; VAR path: ARRAY OF CHAR);
  VAR i, j: INTEGER;
BEGIN
  i := 0;
  WHILE (dir[i] # 0X) & (i < LEN(path) - 1) DO path[i] := dir[i]; INC(i) END;
  IF (i > 0) & (path[i-1] # "/") & (i < LEN(path) - 1) THEN path[i] := "/"; INC(i) END;
  j := 0;
  WHILE (name[j] # 0X) & (i < LEN(path) - 1) DO path[i] := name[j]; INC(i); INC(j) END;
  path[i] := 0X
END Join;

(* dir := the directory part of path, without its last "/"; "" if none. *)
PROCEDURE Dir* (path: ARRAY OF CHAR; VAR dir: ARRAY OF CHAR);
  VAR i, last: INTEGER;
BEGIN
  i := 0; last := -1;
  WHILE path[i] # 0X DO
    IF path[i] = "/" THEN last := i END;
    INC(i)
  END;
  IF last = 0 THEN last := 1 END;  (* "/name": the root *)
  i := 0;
  WHILE (i < last) & (i < LEN(dir) - 1) DO dir[i] := path[i]; INC(i) END;
  dir[i] := 0X
END Dir;

(* Opens t as the text of the file name, its line ends made CRs.
   ok is FALSE, and t empty, if there is no such file. *)
PROCEDURE Open* (t: Texts.Text; name: ARRAY OF CHAR; VAR ok: BOOLEAN);
  VAR f: Files.File; r: Files.Rider; w: Texts.Writer; ch: CHAR; afterCR: BOOLEAN;
BEGIN
  Texts.Open(t, "");
  f := Files.Old(name); ok := f # NIL;
  IF ok THEN
    Texts.OpenWriter(w); afterCR := FALSE;
    Files.Set(r, f, 0); Files.Read(r, ch);
    WHILE ~r.eof DO
      IF ch = CR THEN Texts.Write(w, CR); afterCR := TRUE
      ELSIF ch = LF THEN
        IF ~afterCR THEN Texts.Write(w, CR) END;
        afterCR := FALSE
      ELSE Texts.Write(w, ch); afterCR := FALSE
      END;
      Files.Read(r, ch)
    END;
    Texts.Append(t, w.buf);
    Files.Close(f)
  END
END Open;

(* Writes t to the file name, its CRs made LFs, ending in a line end.
   ok is FALSE if the file cannot be made. *)
PROCEDURE Store* (t: Texts.Text; name: ARRAY OF CHAR; VAR ok: BOOLEAN);
  VAR f: Files.File; r: Files.Rider; tr: Texts.Reader; ch, last: CHAR;
    h: Platform.FileHandle;
BEGIN
  (* poc's Files.New makes nothing on disk, and stops the program if the
     file cannot be made when first written to: make name here first,
     so that ok tells whether it can be (PLAN.md B4) *)
  ok := Platform.New(name, h) = 0;
  IF ok THEN ok := Platform.Close(h) = 0 END;
  IF ok THEN f := Files.New(name); ok := f # NIL END;
  IF ok THEN
    Files.Set(r, f, 0); last := CR;
    Texts.OpenReader(tr, t, 0); Texts.Read(tr, ch);
    WHILE ~tr.eot DO
      IF ch = CR THEN Files.Write(r, LF) ELSE Files.Write(r, ch) END;
      last := ch; Texts.Read(tr, ch)
    END;
    IF last # CR THEN Files.Write(r, LF) END;
    Files.Register(f)
  END
END Store;

(* Renames the file name, if there is one, to name.old, replacing any
   name.old there was. *)
PROCEDURE KeepOld* (name: ARRAY OF CHAR);
  VAR f: Files.File; old: ARRAY 2 * pathLength OF CHAR; i, res: INTEGER;
BEGIN
  f := Files.Old(name);
  IF f # NIL THEN
    Files.Close(f); COPY(name, old); i := 0; WHILE old[i] # 0X DO INC(i) END;
    IF i + 4 < LEN(old) THEN
      old[i] := "."; old[i+1] := "o"; old[i+2] := "l"; old[i+3] := "d"; old[i+4] := 0X;
      Files.Rename(name, old, res)
    END
  END
END KeepOld;

END CRF.
