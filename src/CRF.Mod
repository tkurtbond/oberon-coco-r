MODULE CRF;  (* plain text files for Coco/R built with poc *)

(* Under the Oberon system Coco/R read and wrote Oberon texts, whose
   lines end in CR (0DX). Built with poc it reads and writes plain text
   files, whose lines end in LF (0AX) or CR LF. A file is read into a
   text with every line end made a CR, so the scanners, which take EOL
   to be 0DX, and the code generators see what they saw in the Oberon
   system; a text is written out with every CR made an LF.

   Open and Store are for any program; a compiler that Coco/R generated
   may use Open to read its source. OpenFrame, StoreOutput and
   WriteOutputs are Coco/R's own: they find the frame files in frameDir
   and write the generated modules in outDir, all at the end, so that a
   run that fails writes none of them (B2). *)

IMPORT Files, Texts, Oberon;

CONST
	CR = 0DX; LF = 0AX;
	pathLength* = 256;

TYPE
	Output = POINTER TO OutputDesc;  (* a generated module, not yet written *)
	OutputDesc = RECORD
		next: Output;
		t: Texts.Text;
		path: ARRAY pathLength OF CHAR
	END;

VAR
	outputs, lastOutput: Output;  (* in the order StoreOutput was called *)
	frameDir*: ARRAY pathLength OF CHAR;  (* where Parser.FRM and Scanner.FRM are; "" for the current directory *)
	outDir*: ARRAY pathLength OF CHAR;  (* where the generated modules go; "" for the current directory *)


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
BEGIN
	f := Files.New(name); ok := f # NIL;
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

(* Opens t as the frame file name, from frameDir. If the file is not
   there, or is empty, says so, naming the path tried, and stops the
   program with status 1. *)
PROCEDURE OpenFrame* (t: Texts.Text; name: ARRAY OF CHAR);
	VAR path: ARRAY pathLength OF CHAR; ok: BOOLEAN; w: Texts.Writer;
BEGIN
	Join(frameDir, name, path); Open(t, path, ok);
	IF ~ok OR (t.len = 0) THEN
		Texts.OpenWriter(w); Texts.WriteLn(w);
		Texts.WriteString(w, "coco: frame file "); Texts.WriteString(w, path);
		IF ok THEN Texts.WriteString(w, " is empty")
		ELSE Texts.WriteString(w, " not found; give the frame files' directory with -frames")
		END;
		Texts.WriteLn(w); Texts.Append(Oberon.Log, w.buf);
		HALT(1)
	END
END OpenFrame;

(* Keeps t, to be written as the generated module name, in outDir, by
   WriteOutputs. *)
PROCEDURE StoreOutput* (t: Texts.Text; name: ARRAY OF CHAR);
	VAR o: Output;
BEGIN
	NEW(o); o.next := NIL; o.t := t; Join(outDir, name, o.path);
	IF outputs = NIL THEN outputs := o ELSE lastOutput.next := o END;
	lastOutput := o
END StoreOutput;

(* Writes the modules StoreOutput kept, and forgets them. If one cannot
   be written, says so, and ok is FALSE. *)
PROCEDURE WriteOutputs* (VAR ok: BOOLEAN);
	VAR o: Output; stored: BOOLEAN; w: Texts.Writer;
BEGIN
	ok := TRUE; o := outputs;
	WHILE o # NIL DO
		Store(o.t, o.path, stored);
		IF ~stored THEN
			Texts.OpenWriter(w);
			Texts.WriteString(w, "coco: cannot write "); Texts.WriteString(w, o.path);
			Texts.WriteLn(w); Texts.Append(Oberon.Log, w.buf);
			ok := FALSE
		END;
		o := o.next
	END;
	outputs := NIL; lastOutput := NIL
END WriteOutputs;

BEGIN
	frameDir := ""; outDir := ""; outputs := NIL; lastOutput := NIL
END CRF.
