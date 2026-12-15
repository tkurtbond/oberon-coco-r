(* TwiceTest: compiles several grammars in one process with
   Coco.Compile (PLAN.md D4.6), some with errors, into the directories
   dir/1 and dir/2, where dir is its argument. The GNUmakefile checks
   that the modules are those that build/pococo writes, one grammar
   per process, and that a run with errors writes none.

   Part of the Oberon port of Coco/R; GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md. *)
MODULE TwiceTest;

IMPORT Args, Oberon, Texts, Coco, Tab;

VAR
  w: Texts.Writer;
  dir: ARRAY 256 OF CHAR;

PROCEDURE Run (srcName, frameDir, sub: ARRAY OF CHAR);
  VAR out: ARRAY 256 OF CHAR; ok: BOOLEAN;
BEGIN
  COPY(dir, out); Tab.Append(out, "/"); Tab.Append(out, sub);
  Texts.WriteString(w, "-- "); Texts.WriteString(w, srcName); Texts.WriteLn(w);
  Texts.Append(Oberon.Log, w.buf);
  ok := Coco.Compile(srcName, frameDir, "", out, "", "", "", "", NIL);
  Tab.BeginLine(w, Oberon.Log);
  IF ok THEN Texts.WriteString(w, "ok") ELSE Texts.WriteString(w, "failed") END;
  Texts.WriteLn(w); Texts.Append(Oberon.Log, w.buf)
END Run;

BEGIN
  Texts.OpenWriter(w);
  Args.Get(1, dir);
  Run("examples/calc/Calc.ATG", "frames", "1");
  Run("tests/syntax.ATG", "frames", "2");
  Run("tests/parser.ATG", "tests/nowhere", "2");
  Run("tests/nowhere.ATG", "frames", "2");
  Run("src/Coco.ATG", "frames", "2");
  Run("examples/calc/Calc.ATG", "frames", "2")
END TwiceTest.
