(* ParserGen: the parser generator, as in Coco/R for C# (ParserGen.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   PLAN.md D4.5. It writes the parser <grammar>P.Mod from the frame
   Parser.FRM, in the form V2.2's CRX writes it, so that for the same
   grammar the two write the same parser but where C#'s ParserGen
   generates differently:
   - The productions come in C#'s order, that in which the grammar
     first names the nonterminals; V2.2's are in the reverse.
   - The set of an ANY holds terminals only; V2.2's has bits set above
     maxT.
   - An ANY that does not stand for every terminal, or for exactly
     those already checked, is tested, with an error message of its
     own (C#); V2.2's takes any token.
   - A choice becomes a CASE when it has more than 5 alternatives and
     their first sets do not overlap and none starts with a resolver
     (C#'s UseSwitch, PLAN.md D7.2); V2.2's makes one of any choice of
     more than 5.
   Where it keeps V2.2's ways and C#'s differ:
   - The productions and the parser's procedures are nested in Parse
     (PLAN.md D3.5c), with forward declarations of the productions,
     which Oberon needs, unless $5 is given.
   - The error messages are the cases of Errors.SynErr, and a terminal
     named by a string has its double quotes as single ones.
   - An option whose first set is what is already checked has no test.
   - The code is indented with spaces, as V2.2's is; actions keep their
     indentation, less the column they start at.
   - Parse expects EOF after the start symbol unless $checkEOF=false
     (PLAN.md D7.1), as C#'s does.
   - The token constants (PLAN.md D7.3) are C#'s, with Oberon names:
     nameSym for _name, written by Tab.WriteTokenConsts; the scanner
     declares them too, with the same numbers.
   The statistics ($8) are C#'s, and go to tab.trace. *)
MODULE ParserGen;

IMPORT Texts, CocoS, Tab, DFA, BitSet, CRF;

CONST
  maxTerm = 3;  (* sets of up to maxTerm terminals are enumerated *)
  setSize = 32;  (* the bits in a SET, as in Parser.FRM *)
  nest = 2;  (* the indentation of the productions, nested in Parse *)
  maxAlts = 5;  (* a choice of more alternatives may become a CASE *)

  (* error message kinds *)
  tErr = 0; altErr = 1; syncErr = 2;

  EOL = 0AX; CR = 0DX;

TYPE
  Sets = POINTER TO ARRAY OF BitSet.Set;

  ParserGen* = POINTER TO ParserGenDesc;
  ParserGenDesc* = RECORD
    tab*: Tab.Tab;
    dfa*: DFA.DFA;
    errors*: CocoS.Errors;
    src*: CocoS.Buffer;  (* the grammar, which the actions are copied from *)
    importPos*: Tab.Position;  (* the grammar's IMPORT list, or NIL *)
    globalPos*: Tab.Position;  (* its GLOBAL declarations, or NIL *)
    fieldsPos*: Tab.Position;  (* its FIELDS, or NIL *)
    errorNr: LONGINT;  (* the highest error number *)
    curSy: Tab.Symbol;  (* the symbol whose production is being written *)
    symSet: Sets;  (* the sets that StartOf tests, 0 .. nSets-1 *)
    nSets: LONGINT;  (* set 0 is the union of the SYNC sets *)
    fram: Tab.Frame;  (* the frame *)
    gen: Texts.Writer;  (* the parser *)
    err: Texts.Writer;  (* the error messages *)
    w: Texts.Writer  (* the statistics *)
  END;

(* whether name is used by the generated parser, so that a production
   must not have it *)
PROCEDURE Reserved* (name: ARRAY OF CHAR): BOOLEAN;
BEGIN
  RETURN (name = "p") OR (name = "t") OR (name = "la") OR (name = "errDist")
    OR (name = "scanner") OR (name = "SynErr") OR (name = "SemErr")
    OR (name = "Warning") OR (name = "Get") OR (name = "Expect")
    OR (name = "StartOf") OR (name = "ExpectWeak") OR (name = "WeakSeparator")
    OR (name = "Parse") OR (name = "symSet") OR (name = "setSize")
    OR (name = "maxT") OR (name = "minErrDist")
END Reserved;

(* ---------- Output ---------- *)

(* s, with $ for a line end *)
PROCEDURE (pgen: ParserGen) PutS (s: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO
    IF s[i] = "$" THEN Texts.WriteLn(pgen.gen) ELSE Texts.Write(pgen.gen, s[i]) END;
    INC(i)
  END
END PutS;

PROCEDURE (pgen: ParserGen) PutI (i: LONGINT);
BEGIN Texts.WriteInt(pgen.gen, i, 0)
END PutI;

PROCEDURE (pgen: ParserGen) Indent (n: LONGINT);
BEGIN
  WHILE n > 0 DO Texts.Write(pgen.gen, " "); DEC(n) END
END Indent;

PROCEDURE Length (s: ARRAY OF CHAR): LONGINT;
  VAR i: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(s)) & (s[i] # 0X) DO INC(i) END;
  RETURN i
END Length;

PROCEDURE Append (VAR d: ARRAY OF CHAR; s: ARRAY OF CHAR);
  VAR i, j: LONGINT;
BEGIN
  i := Length(d); j := 0;
  WHILE (j < LEN(s)) & (s[j] # 0X) & (i < LEN(d) - 1) DO d[i] := s[j]; INC(i); INC(j) END;
  d[i] := 0X
END Append;

(* copy the frame up to stop, which is not copied; to its end if stop
   is "" (an error if stop is not there: Tab.CopyFramePart) *)
PROCEDURE (pgen: ParserGen) CopyFramePart (stop: ARRAY OF CHAR);
BEGIN pgen.tab.CopyFramePart(pgen.fram, pgen.gen, stop, TRUE)
END CopyFramePart;

(* copy the text at pos from the grammar, its lines after the first
   indented by indent, less the blanks up to the column it starts at;
   nothing if pos is NIL. With -lines, a comment (*@file:line:col*)
   before it gives where it starts in the grammar, and (*@*) ends it,
   for pococo -map (CocoMap, PLAN.md E18). *)
PROCEDURE (pgen: ParserGen) CopySourcePart (pos: Tab.Position; indent: LONGINT);
  VAR ch: CHAR; i, k, nChars: LONGINT; s: CocoS.String;

  (* the next character in ch, a CR LF or a lone CR as EOL *)
  PROCEDURE Read;
  BEGIN
    ch := s[k]; INC(k); DEC(nChars);
    IF ch = CR THEN
      IF (nChars > 0) & (s[k] = EOL) THEN INC(k); DEC(nChars) END;
      ch := EOL
    END
  END Read;

BEGIN
  IF (pos # NIL) & (pos.end > pos.beg) THEN
    s := pgen.src.GetString(pos.beg, pos.end); k := 0;
    nChars := pos.end - pos.beg; Read;
    pgen.Indent(indent);
    IF pgen.tab.lines THEN
      pgen.PutS("(*@"); Texts.WriteString(pgen.gen, pgen.tab.srcName); pgen.PutS(":"); pgen.PutI(pos.line);
      pgen.PutS(":"); pgen.PutI(pos.col); pgen.PutS("*)")
    END;
    LOOP
      WHILE ch = EOL DO
        Texts.WriteLn(pgen.gen); pgen.Indent(indent);
        IF nChars > 0 THEN Read ELSE EXIT END;
        i := pos.col - 1;
        WHILE (ch = " ") & (i > 0) DO  (* skip blanks at the start of the line *)
          IF nChars > 0 THEN Read ELSE EXIT END;
          DEC(i)
        END
      END;
      Texts.Write(pgen.gen, ch);
      IF nChars > 0 THEN Read ELSE EXIT END
    END;
    IF pgen.tab.lines THEN pgen.PutS("(*@*)") END
  END
END CopySourcePart;

(* a GLOBAL or FIELDS section, on lines of its own, after a blank line
   if blank; if the grammar has none, drop the line end after the
   frame's marker *)
PROCEDURE (pgen: ParserGen) CopySection (pos: Tab.Position; indent: LONGINT; blank: BOOLEAN);
  VAR ch: CHAR;
BEGIN
  IF (pos # NIL) & (pos.end > pos.beg) THEN
    IF blank THEN Texts.WriteLn(pgen.gen) END;
    pgen.CopySourcePart(pos, indent)
  ELSE pgen.fram.Read(ch)
  END
END CopySection;

(* ---------- Error messages ---------- *)

(* the next error message, of kind errTyp about sym, as a case of
   SynErr; its number is pgen.errorNr. A literal's name, which Tab.Escape
   made, is in single quotes, and a double quote in it is \u0022, so
   that the message fits in an Oberon string (C# shows the name in
   double quotes) *)
PROCEDURE (pgen: ParserGen) GenErrorMsg (errTyp: INTEGER; sym: Tab.Symbol);
  VAR i, j: LONGINT; name: ARRAY 256 OF CHAR;

  PROCEDURE Put (ch: CHAR);
  BEGIN
    IF j < LEN(name) - 1 THEN name[j] := ch; INC(j) END
  END Put;

BEGIN
  INC(pgen.errorNr);
  i := 0; j := 0;
  WHILE sym.name[i] # 0X DO
    IF (sym.name[i] = "\") & (sym.name[i+1] = 22X) THEN
      Put("\"); Put("u"); Put("0"); Put("0"); Put("2"); Put("2"); INC(i)
    ELSIF sym.name[i] = 22X THEN Put("'")
    ELSIF sym.name[i] = "\" THEN Put("\"); INC(i); Put(sym.name[i])
    ELSE Put(sym.name[i])
    END;
    INC(i)
  END;
  name[j] := 0X;
  IF pgen.errorNr > 0 THEN Texts.WriteLn(pgen.err) END;  (* the frame ends the last line *)
  Texts.WriteString(pgen.err, "  "); Texts.WriteString(pgen.err, "| ");
  Texts.WriteInt(pgen.err, pgen.errorNr, 0);
  Texts.WriteString(pgen.err, ": e.Error(line, col, pos, "); Texts.Write(pgen.err, 22X);
  CASE errTyp OF
  | tErr: Texts.WriteString(pgen.err, name); Texts.WriteString(pgen.err, " expected")
  | altErr: Texts.WriteString(pgen.err, "invalid "); Texts.WriteString(pgen.err, name)
  | syncErr: Texts.WriteString(pgen.err, "this symbol not expected in "); Texts.WriteString(pgen.err, name)
  END;
  Texts.Write(pgen.err, 22X); Texts.Write(pgen.err, ")")
END GenErrorMsg;

(* ---------- Conditions ---------- *)

(* the number of the set s in symSet, added if it is new *)
PROCEDURE (pgen: ParserGen) NewCondSet (s: BitSet.Set): LONGINT;
  VAR i: LONGINT; new: Sets;
BEGIN
  FOR i := 1 TO pgen.nSets - 1 DO  (* not set 0, the SYNC sets *)
    IF s.Equals(pgen.symSet[i]) THEN RETURN i END
  END;
  IF pgen.nSets = LEN(pgen.symSet^) THEN
    NEW(new, 2 * LEN(pgen.symSet^));
    FOR i := 0 TO pgen.nSets - 1 DO new[i] := pgen.symSet[i] END;
    pgen.symSet := new
  END;
  pgen.symSet[pgen.nSets] := s.Clone(); INC(pgen.nSets);
  RETURN pgen.nSets - 1
END NewCondSet;

(* the condition that la is in s, after a blank; for a resolver p, its
   condition *)
PROCEDURE (pgen: ParserGen) GenCond (s: BitSet.Set; p: Tab.Node);
  VAR n, i: LONGINT;
BEGIN
  IF p.typ = Tab.rslv THEN pgen.PutS(" "); pgen.CopySourcePart(p.pos, 0)
  ELSE
    n := s.Elements();
    IF n = 0 THEN pgen.PutS(" FALSE")  (* an ANY that matches no symbol *)
    ELSIF n <= maxTerm THEN
      FOR i := 0 TO pgen.tab.terminals.count - 1 DO
        IF s.Get(i) THEN
          pgen.PutS(" (la.kind = "); pgen.PutI(i); pgen.PutS(")");
          DEC(n); IF n > 0 THEN pgen.PutS(" OR") END
        END
      END
    ELSE pgen.PutS(" StartOf("); pgen.PutI(pgen.NewCondSet(s)); pgen.PutS(") ")
    END
  END
END GenCond;

(* the elements of s, as CASE labels *)
PROCEDURE (pgen: ParserGen) PutCaseLabels (s: BitSet.Set);
  VAR i: LONGINT; first: BOOLEAN;
BEGIN
  first := TRUE;
  FOR i := 0 TO pgen.tab.terminals.count - 1 DO
    IF s.Get(i) THEN
      IF first THEN first := FALSE ELSE pgen.PutS(",") END;
      pgen.PutI(i)
    END
  END
END PutCaseLabels;

(* whether the choice p is written as a CASE: it has more than maxAlts
   alternatives, none starts with a resolver, and their first sets do
   not overlap (no LL(1) warning) *)
PROCEDURE (pgen: ParserGen) UseCase (p: Tab.Node): BOOLEAN;
  VAR s1, s2: BitSet.Set; nAlts: LONGINT;
BEGIN
  IF p.typ # Tab.alt THEN RETURN FALSE END;
  nAlts := 0; s1 := BitSet.New(pgen.tab.terminals.count);
  WHILE p # NIL DO
    s2 := pgen.tab.Expected0(p.sub, pgen.curSy);
    IF s1.Intersects(s2) THEN RETURN FALSE END;
    s1.Or(s2); INC(nAlts);
    IF p.sub.typ = Tab.rslv THEN RETURN FALSE END;
    p := p.down
  END;
  RETURN nAlts > maxAlts
END UseCase;

(* ---------- Productions ---------- *)

(* the code for the graph from p, indented by indent; la is known to be
   in isChecked, which GenCode empties when it is no longer *)
PROCEDURE (pgen: ParserGen) GenCode (p: Tab.Node; indent: LONGINT; isChecked: BitSet.Set);
  VAR p2: Tab.Node; s1, s2: BitSet.Set; acc: LONGINT; equal, useCase: BOOLEAN;
BEGIN
  WHILE p # NIL DO
    CASE p.typ OF
    | Tab.nt:
      pgen.Indent(indent); pgen.PutS(p.sym.name^);
      IF p.pos # NIL THEN
        pgen.PutS("("); pgen.CopySourcePart(p.pos, 0); pgen.PutS(")")
      END;
      pgen.PutS(";$")
    | Tab.t:
      pgen.Indent(indent);
      IF isChecked.Get(p.sym.n) THEN pgen.PutS("Get;$")
      ELSE pgen.PutS("Expect("); pgen.PutI(p.sym.n); pgen.PutS(");$")
      END
    | Tab.wt:
      s1 := pgen.tab.Expected(p.next, pgen.curSy); s1.Or(pgen.tab.allSyncSets);
      pgen.Indent(indent);
      pgen.PutS("ExpectWeak("); pgen.PutI(p.sym.n); pgen.PutS(", ");
      pgen.PutI(pgen.NewCondSet(s1)); pgen.PutS(");$")
    | Tab.any:
      pgen.Indent(indent);
      acc := p.set.Elements();
      IF (pgen.tab.terminals.count = acc + 1)
        OR (acc > 0) & p.set.Equals(isChecked) THEN
        (* any terminal (the 1 is EOF), or exactly those allowed here *)
        pgen.PutS("Get;$")
      ELSE
        pgen.GenErrorMsg(altErr, pgen.curSy);
        IF acc > 0 THEN
          pgen.PutS("IF"); pgen.GenCond(p.set, p); pgen.PutS(" THEN Get ELSE SynErr(");
          pgen.PutI(pgen.errorNr); pgen.PutS(") END ;$")
        ELSE
          pgen.PutS("SynErr("); pgen.PutI(pgen.errorNr);
          pgen.PutS(");  (* ANY node that matches no symbol *)$")
        END
      END
    | Tab.eps, Tab.rslv:  (* nothing *)
    | Tab.sem:
      pgen.CopySourcePart(p.pos, indent); pgen.PutS(";$")
    | Tab.sync:
      pgen.GenErrorMsg(syncErr, pgen.curSy);
      pgen.Indent(indent);
      pgen.PutS("WHILE ~("); pgen.GenCond(p.set, p); pgen.PutS(") DO SynErr(");
      pgen.PutI(pgen.errorNr); pgen.PutS("); Get END ;$")
    | Tab.alt:
      s1 := pgen.tab.First(p); equal := s1.Equals(isChecked);
      useCase := pgen.UseCase(p);
      IF useCase THEN pgen.Indent(indent); pgen.PutS("CASE la.kind OF$") END;
      p2 := p;
      WHILE p2 # NIL DO
        s1 := pgen.tab.Expected(p2.sub, pgen.curSy);
        pgen.Indent(indent);
        IF useCase THEN pgen.PutS("| "); pgen.PutCaseLabels(s1); pgen.PutS(": ")
        ELSIF p2 = p THEN pgen.PutS("IF"); pgen.GenCond(s1, p2.sub); pgen.PutS(" THEN$")
        ELSIF (p2.down = NIL) & equal THEN pgen.PutS("ELSE$")
        ELSE pgen.PutS("ELSIF"); pgen.GenCond(s1, p2.sub); pgen.PutS(" THEN$")
        END;
        pgen.GenCode(p2.sub, indent + 2, s1);
        p2 := p2.down
      END;
      IF ~equal THEN
        pgen.GenErrorMsg(altErr, pgen.curSy);
        pgen.Indent(indent); pgen.PutS("ELSE SynErr("); pgen.PutI(pgen.errorNr); pgen.PutS(")$")
      END;
      pgen.Indent(indent); pgen.PutS("END ;$")
    | Tab.iter:
      pgen.Indent(indent); pgen.PutS("WHILE");
      p2 := p.sub;
      IF p2.typ = Tab.wt THEN
        s1 := pgen.tab.Expected(p2.next, pgen.curSy);
        s2 := pgen.tab.Expected(p.next, pgen.curSy);
        pgen.PutS(" WeakSeparator("); pgen.PutI(p2.sym.n); pgen.PutS(", ");
        pgen.PutI(pgen.NewCondSet(s1)); pgen.PutS(", ");
        pgen.PutI(pgen.NewCondSet(s2)); pgen.PutS(") ");
        s1 := BitSet.New(pgen.tab.terminals.count);  (* for the body *)
        IF p2.up OR (p2.next = NIL) THEN p2 := NIL ELSE p2 := p2.next END
      ELSE
        s1 := pgen.tab.First(p2); pgen.GenCond(s1, p2)
      END;
      pgen.PutS(" DO$");
      pgen.GenCode(p2, indent + 2, s1);
      pgen.Indent(indent); pgen.PutS("END ;$")
    | Tab.opt:
      s1 := pgen.tab.First(p.sub);
      IF ~isChecked.Equals(s1) THEN
        pgen.Indent(indent); pgen.PutS("IF"); pgen.GenCond(s1, p.sub); pgen.PutS(" THEN$");
        pgen.GenCode(p.sub, indent + 2, s1);
        pgen.Indent(indent); pgen.PutS("END ;$")
      ELSE pgen.GenCode(p.sub, indent, isChecked)
      END
    ELSE  (* chr, clas: only in tokens *)
    END;
    IF (p.typ # Tab.eps) & (p.typ # Tab.sem) & (p.typ # Tab.sync) THEN isChecked.Clear END;
    IF p.up THEN p := NIL ELSE p := p.next END
  END
END GenCode;

(* the pragmas' actions, in Get *)
PROCEDURE (pgen: ParserGen) GenCodePragmas;
  VAR i: LONGINT; sym: Tab.Symbol;
BEGIN
  FOR i := 0 TO pgen.tab.pragmas.count - 1 DO
    sym := pgen.tab.pragmas.Get(i);
    pgen.PutS("      IF la.kind = "); pgen.PutI(sym.n); pgen.PutS(" THEN$");
    pgen.CopySourcePart(sym.semPos, 9); pgen.PutS("$      END ;$")
  END
END GenCodePragmas;

PROCEDURE (pgen: ParserGen) GenProcedureHeading (sym: Tab.Symbol; forward: BOOLEAN);
BEGIN
  pgen.Indent(nest); pgen.PutS("PROCEDURE ");
  IF forward THEN pgen.PutS("^") END;
  pgen.PutS(sym.name^);
  IF sym.attrPos # NIL THEN
    pgen.PutS("("); pgen.CopySourcePart(sym.attrPos, 0); pgen.PutS(")")
  END;
  pgen.PutS(";$")
END GenProcedureHeading;

(* forward declarations of the productions, so that they can call each
   other in any order; not with $5 *)
PROCEDURE (pgen: ParserGen) GenForwardRefs;
  VAR i: LONGINT;
BEGIN
  IF ~pgen.tab.ddt[5] THEN
    FOR i := 0 TO pgen.tab.nonterminals.count - 1 DO
      pgen.GenProcedureHeading(pgen.tab.nonterminals.Get(i), TRUE)
    END;
    Texts.WriteLn(pgen.gen)
  END
END GenForwardRefs;

PROCEDURE (pgen: ParserGen) GenProductions;
  VAR i: LONGINT; sym: Tab.Symbol;
BEGIN
  FOR i := 0 TO pgen.tab.nonterminals.count - 1 DO
    sym := pgen.tab.nonterminals.Get(i); pgen.curSy := sym;
    pgen.GenProcedureHeading(sym, FALSE);
    IF sym.semPos # NIL THEN pgen.CopySourcePart(sym.semPos, nest + 2); pgen.PutS(" $") END;
    pgen.Indent(nest); pgen.PutS("BEGIN$");
    pgen.GenCode(sym.graph, nest + 2, BitSet.New(pgen.tab.terminals.count));
    pgen.Indent(nest); pgen.PutS("END "); pgen.PutS(sym.name^); pgen.PutS(";$$")
  END
END GenProductions;

(* the statements that fill symSet *)
PROCEDURE (pgen: ParserGen) InitSets;
  VAR i, j, k: LONGINT; s: BitSet.Set; first: BOOLEAN;
BEGIN
  FOR i := 0 TO pgen.nSets - 1 DO
    s := pgen.symSet[i];
    FOR j := 0 TO (pgen.tab.terminals.count - 1) DIV setSize DO
      pgen.PutS("  symSet["); pgen.PutI(i); pgen.PutS(", "); pgen.PutI(j);
      pgen.PutS("] := {");
      first := TRUE;
      FOR k := 0 TO setSize - 1 DO
        IF s.Get(j * setSize + k) THEN
          IF first THEN first := FALSE ELSE pgen.PutS(",") END;
          pgen.PutI(k)
        END
      END;
      pgen.PutS("};$")
    END
  END
END InitSets;

PROCEDURE Show (t: Texts.Text; op: INTEGER; beg, end: LONGINT);
END Show;

(* the parser, from the frame Parser.FRM, kept for tab.WriteOutputs;
   nothing, with an error, if there is no frame *)
PROCEDURE (pgen: ParserGen) WriteParser*;
  VAR t: Texts.Text; i: LONGINT; nSetsPos, msgPos: LONGINT;
    parser, scanner: ARRAY CRF.pathLength OF CHAR;
BEGIN
  pgen.errorNr := -1; pgen.curSy := NIL;
  NEW(pgen.symSet, 16); pgen.symSet[0] := pgen.tab.allSyncSets; pgen.nSets := 1;
  pgen.tab.ModuleNames(scanner, parser);  (* PLAN.md D7.5 *)

  pgen.fram := pgen.tab.OpenFrame("Parser.FRM");
  IF pgen.fram = NIL THEN RETURN END;
  Texts.OpenWriter(pgen.err);
  FOR i := 0 TO pgen.tab.terminals.count - 1 DO pgen.GenErrorMsg(tErr, pgen.tab.terminals.Get(i)) END;

  Texts.OpenWriter(pgen.gen);
  pgen.tab.CopyCopyright(pgen.gen);  (* PLAN.md D7.4a *)
  NEW(t); t.notify := Show; Texts.Open(t, "");
  pgen.CopyFramePart("-->modulename"); pgen.PutS(parser);
  pgen.CopyFramePart("-->scanner"); pgen.PutS(scanner);
  IF pgen.importPos # NIL THEN pgen.PutS(", "); pgen.CopySourcePart(pgen.importPos, 0) END;
  pgen.CopyFramePart("-->constants");
  pgen.tab.WriteTokenConsts(pgen.gen);  (* PLAN.md D7.3 *)
  pgen.PutS("  maxT* = "); pgen.PutI(pgen.tab.terminals.count - 1);
  pgen.PutS(";$  maxP = "); pgen.PutI(pgen.tab.terminals.count + pgen.tab.pragmas.count - 1);
  pgen.PutS(";$  nrSets = ;$");
  Texts.Append(t, pgen.gen.buf); nSetsPos := t.len - 2;  (* before ";", where nrSets goes *)
  pgen.CopyFramePart("-->scanner"); pgen.PutS(scanner);
  pgen.CopyFramePart("-->globals"); pgen.CopySection(pgen.globalPos, 0, TRUE);
  pgen.CopyFramePart("-->scanner"); pgen.PutS(scanner);
  pgen.CopyFramePart("-->fields"); pgen.CopySection(pgen.fieldsPos, 4, FALSE);
  pgen.CopyFramePart("-->messages"); Texts.Append(t, pgen.gen.buf); msgPos := t.len;
  pgen.CopyFramePart("-->scanner"); pgen.PutS(scanner);  (* NewParser *)
  pgen.CopyFramePart("-->scanner"); pgen.PutS(scanner);  (* Parse's t, la, scanner *)
  pgen.CopyFramePart("-->scanner"); pgen.PutS(scanner);
  pgen.CopyFramePart("-->scanner"); pgen.PutS(scanner);
  pgen.CopyFramePart("-->declarations"); pgen.CopySourcePart(pgen.tab.semDeclPos, 0);
  pgen.CopyFramePart("-->pragmas"); pgen.GenCodePragmas;
  pgen.CopyFramePart("-->productions"); pgen.GenForwardRefs; pgen.GenProductions;
  pgen.CopyFramePart("-->parseRoot");
  pgen.Indent(2); pgen.PutS(pgen.tab.gramSy.name^); pgen.PutS(";$");
  IF pgen.tab.checkEOF THEN pgen.Indent(2); pgen.PutS("Expect(0);$") END;
  pgen.CopyFramePart("-->initialization"); pgen.InitSets;
  pgen.CopyFramePart("-->modulename"); pgen.PutS(parser);
  pgen.CopyFramePart("");  (* the rest of the frame *)
  Texts.Append(t, pgen.gen.buf); Texts.Insert(t, msgPos, pgen.err.buf);
  pgen.PutI(pgen.nSets); Texts.Insert(t, nSetsPos, pgen.gen.buf);
  Append(parser, ".Mod");
  pgen.tab.StoreOutput(t, parser)
END WriteParser;

(* C#'s statistics, to tab.trace *)
PROCEDURE (pgen: ParserGen) WriteStatistics*;
BEGIN
  Tab.BeginLine(pgen.w, pgen.tab.trace); Texts.WriteLn(pgen.w);
  Texts.WriteInt(pgen.w, pgen.tab.terminals.count, 0); Texts.WriteString(pgen.w, " terminals");
  Texts.WriteLn(pgen.w);
  Texts.WriteInt(pgen.w, pgen.tab.terminals.count + pgen.tab.pragmas.count
    + pgen.tab.nonterminals.count, 0);
  Texts.WriteString(pgen.w, " symbols"); Texts.WriteLn(pgen.w);
  Texts.WriteInt(pgen.w, pgen.tab.nodes.count, 0); Texts.WriteString(pgen.w, " nodes");
  Texts.WriteLn(pgen.w);
  Texts.WriteInt(pgen.w, pgen.nSets, 0); Texts.WriteString(pgen.w, " sets"); Texts.WriteLn(pgen.w);
  Texts.Append(pgen.tab.trace, pgen.w.buf)
END WriteStatistics;

PROCEDURE New* (tab: Tab.Tab; dfa: DFA.DFA; src: CocoS.Buffer; errors: CocoS.Errors): ParserGen;
  VAR pgen: ParserGen;
BEGIN
  NEW(pgen); pgen.tab := tab; pgen.dfa := dfa; pgen.src := src; pgen.errors := errors;
  pgen.importPos := NIL; pgen.globalPos := NIL; pgen.fieldsPos := NIL;
  pgen.errorNr := -1; pgen.curSy := NIL; pgen.symSet := NIL; pgen.nSets := 0;
  Texts.OpenWriter(pgen.w);
  RETURN pgen
END New;

END ParserGen.
