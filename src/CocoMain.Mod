(* CocoMain: Coco/R's command line, as in Coco/R for C# (Coco.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

     pococo [-x] [-s] [-trace letters] [-frames dir] [-o dir] [-module prefix]
            [-input bytes|utf8|detect] [-encoding latin1|utf8] [-lines] grammar.ATG
     pococo -map

   -trace letters switches on C#'s traces (Tab.SetDDT), which go to
   GrammarTrace.txt (or prefixTrace.txt) in the output directory
   (PLAN.md D7.6); a letter it does not know is a usage error. -x is
   -trace X, the cross reference, and -s -trace F, the first and follow
   sets, as V2.2's (src/Coco.Mod at the v2.2-poc tag). Each frame
   is looked for in the -frames directory, if given, then in the
   grammar's (PLAN.md D7.4b), and then in the installed frames
   directory, $POCOCO_FRAMES if it is set ("" for none) or else
   PococoConfig.framesDir, which make writes (PLAN.md D9.6); the modules are written to the
   grammar's directory unless -o says otherwise; -module prefix names
   them prefixScanner and prefixParser, as the grammar's $module=prefix
   does, which it overrides (PLAN.md D7.5). -input says what the
   generated scanner reads, overriding the grammar's $input (PLAN.md
   D8.1), and -encoding how the grammar is read, whatever its start
   (D8.4). It runs Coco.Compile, ends with
   "N errors detected" on standard error, as C# does on standard output
   (PLAN.md D6.3), and exits with status 1 if the grammar has errors, 2
   if the command line is wrong. Errors go to standard error, and the
   usage after them; -h writes the usage to standard output.

   -lines marks the grammar's text copied into the parser with the
   grammar lines it came from, and pococo -map, given no grammar, reads
   a compiler's messages on standard input and writes them with the
   places they name in that text mapped back to the grammar (CocoMap,
   PLAN.md E18). *)
MODULE CocoMain;

IMPORT Args, Oberon, Texts, Err, Tab, Coco, CocoMap, CRF, PococoConfig;

VAR
  w: Texts.Writer;

CONST usage = "usage: pococo [-x] [-s] [-trace letters] [-frames dir] [-o dir] [-module prefix] [-input bytes|utf8|detect] [-encoding latin1|utf8] [-lines] grammar.ATG";
  usage2 = "       pococo -map";

PROCEDURE Fail (s1, s2: ARRAY OF CHAR);
BEGIN
  Err.String("pococo: "); Err.String(s1); Err.String(s2); Err.Ln;
  Err.String(usage); Err.Ln; Err.String(usage2); Err.Ln; HALT(2)
END Fail;

PROCEDURE Run;
  VAR i, j, in: INTEGER; arg, srcName, frameDir, outDir, module: ARRAY CRF.pathLength OF CHAR;
    ddt, input, encoding, lastFrameDir: ARRAY CRF.pathLength OF CHAR; letter: ARRAY 2 OF CHAR;
    e: Coco.Errors; ok, lines, map: BOOLEAN;
BEGIN
  lines := FALSE; map := FALSE;
  srcName := ""; frameDir := ""; outDir := ""; module := ""; ddt := ""; letter := " ";
  input := ""; encoding := "";
  i := 1;
  WHILE i < Args.argc DO
    Args.Get(i, arg);
    IF (arg = "-h") OR (arg = "-help") OR (arg = "--help") THEN
      Texts.WriteString(w, usage); Texts.WriteLn(w);
      Texts.WriteString(w, usage2); Texts.WriteLn(w); Texts.Append(Oberon.Log, w.buf); RETURN
    ELSIF arg = "-frames" THEN
      INC(i); IF i >= Args.argc THEN Fail("-frames needs a directory", "") END;
      Args.Get(i, frameDir)
    ELSIF arg = "-o" THEN
      INC(i); IF i >= Args.argc THEN Fail("-o needs a directory", "") END;
      Args.Get(i, outDir)
    ELSIF arg = "-trace" THEN
      INC(i); IF i >= Args.argc THEN Fail("-trace needs letters", "") END;
      Args.Get(i, arg); j := 0;
      WHILE arg[j] # 0X DO
        CASE CAP(arg[j]) OF
        "0" .. "9", "A", "F", "G", "I", "J", "P", "S", "X": letter[0] := arg[j]; Tab.Append(ddt, letter)
        ELSE Fail("unknown trace letter in -trace ", arg)
        END;
        INC(j)
      END
    ELSIF arg = "-module" THEN
      INC(i); IF i >= Args.argc THEN Fail("-module needs a prefix", "") END;
      Args.Get(i, module)
    ELSIF arg = "-input" THEN
      INC(i); IF i >= Args.argc THEN Fail("-input needs bytes, utf8 or detect", "") END;
      Args.Get(i, input);
      IF ~Tab.InputSetting(input, in) THEN Fail("-input takes bytes, utf8 or detect: ", input) END
    ELSIF arg = "-encoding" THEN
      INC(i); IF i >= Args.argc THEN Fail("-encoding needs latin1 or utf8", "") END;
      Args.Get(i, encoding);
      IF (encoding # "latin1") & (encoding # "utf8") THEN Fail("-encoding takes latin1 or utf8: ", encoding) END
    ELSIF arg = "-lines" THEN lines := TRUE
    ELSIF arg = "-map" THEN map := TRUE
    ELSIF (arg[0] = "-") & (arg[1] # 0X) THEN
      j := 1;
      WHILE arg[j] # 0X DO
        IF CAP(arg[j]) = "X" THEN Tab.Append(ddt, "X")
        ELSIF CAP(arg[j]) = "S" THEN Tab.Append(ddt, "F")
        ELSE Fail("unknown option ", arg)
        END;
        INC(j)
      END
    ELSIF srcName # "" THEN Fail("more than one grammar: ", arg)
    ELSE COPY(arg, srcName)
    END;
    INC(i)
  END;
  IF map THEN
    IF i > 2 THEN Fail("-map takes nothing else", "") END;
    CocoMap.Run; RETURN
  END;
  IF srcName = "" THEN Fail("no grammar given", "") END;
  Texts.WriteString(w, "Coco/R - Compiler-Compiler (Oberon, after the C# version)"); Texts.WriteLn(w);
  Texts.Append(Oberon.Log, w.buf);
  IF ~Args.getEnv("POCOCO_FRAMES", lastFrameDir) THEN COPY(PococoConfig.framesDir, lastFrameDir) END;
  e := Coco.NewErrors(srcName);
  ok := Coco.CompileLines(srcName, frameDir, lastFrameDir, outDir, module, ddt, input, encoding, lines, e);
  Coco.EndLogLine;
  Err.Int(e.count, 0);
  IF e.count = 1 THEN Err.String(" error detected") ELSE Err.String(" errors detected") END;
  Err.Ln;
  IF ~ok THEN HALT(1) END
END Run;

BEGIN
  Texts.OpenWriter(w);
  Run
END CocoMain.
