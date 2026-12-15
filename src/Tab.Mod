(* Tab: the symbol table, the graph of the productions, and the checks
   on the grammar, as in Coco/R for C# (Tab.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   PLAN.md D4.3. Where this differs from Tab.cs:
   - C#'s ArrayLists are growable arrays (D4.2), its BitArrays BitSets,
     and its Hashtable of literals a list, kept in the order declared.
   - Tab cannot reach the parser, so the errors C# reports with
     parser.SemErr ("empty token not allowed") are Coco.ATG's.
   - Symbols and nodes have a column and byte position as well as a
     line (Coco.ATG records them from the tokens), and the checks
     report each message at the symbol or node it is about, where C#'s
     errors.SemErr(msg) gives no position. Their messages lose C#'s
     indentation, and the resolver warnings their "Warning: ", as
     errors.Warning marks every warning.
   - The traces ($ switches) go to the text trace, which WriteTrace
     writes to GrammarTrace.txt in outDir; C# writes them to trace.txt
     beside the grammar (PLAN.md D7.6).
   - Tab also keeps the generated modules until they are all made, and
     writes them only then (WriteOutputs), so that a run that fails
     writes none of them (PLAN.md B2, D4.6).
   - Unescape and Escape (D5.1) work on arrays of character codes
     (Codes), as a CHAR holds only 0X .. 0FFX; Unescape returns FALSE
     for a bad escape and the caller reports it. A literal's name is
     always in the form Escape gives it (Coco.ATG's Literal), so that
     "a", 'a' and "\u0061" are one literal, where C# keeps the
     grammar's spelling; StrToGraph and DFA.MatchLiteral unescape it
     (LiteralValue). The traces and Coco's messages show a symbol's
     text, which for a literal is the grammar's first spelling of it,
     as C# shows it (PLAN.md E9). SetOption waits for D5.4.
   - An empty string gives an eps graph, where C#'s gives one with no
     left end. *)
MODULE Tab;

IMPORT Texts, Oberon, CocoS, BitSet, CharSet, CRF, Utf8;

CONST
  (* node types (Node.typ) *)
  t* = 1; pr* = 2; nt* = 3; clas* = 4; chr* = 5; wt* = 6; any* = 7;
  eps* = 8; sync* = 9; sem* = 10; alt* = 11; iter* = 12; opt* = 13;
  rslv* = 14;

  (* transitions (Node.code) *)
  normalTrans* = 0; contextTrans* = 1;

  (* token kinds (Symbol.tokenKind) *)
  fixedToken* = 0;  (* a token with a fixed spelling but no literal *)
  classToken* = 1;  (* a token class, such as ident *)
  litToken* = 2;  (* a literal that is scanned as a class token *)
  classLitToken* = 3;  (* a token class that may also be a literal *)

  initialSize = 16;  (* of a list's array, which doubles as it fills *)
  hashSize* = 4096;  (* chains in the tables of names and literals (PLAN.md E17) *)

  (* what the scanner reads (Tab.input, PLAN.md D8) *)
  bytesInput* = 0;  (* bytes, as Latin-1 *)
  utf8Input* = 1;  (* UTF-8, as code points *)
  detectInput* = 2;  (* UTF-8 if the input starts with a byte order mark, bytes otherwise *)

TYPE
  String* = CocoS.String;
  Codes* = POINTER TO ARRAY OF LONGINT;  (* the characters of a string, as numbers *)

  (* where an attribute list or an action is in the grammar *)
  Position* = POINTER TO PositionDesc;
  PositionDesc* = RECORD
    beg*: LONGINT;  (* byte position of its first character *)
    end*: LONGINT;  (* byte position after its last character *)
    col*: LONGINT;  (* column of its first character, from 1 *)
    line*: LONGINT  (* line of its first character *)
  END;

  Node* = POINTER TO NodeDesc;

  (* a state of the scanner's automaton: DFA's State extends it *)
  State* = POINTER TO StateDesc;
  StateDesc* = RECORD END;

  Symbol* = POINTER TO SymbolDesc;
  SymbolDesc* = RECORD
    n*: LONGINT;  (* number, in the order of the symbols' kind *)
    typ*: INTEGER;  (* t, nt or pr *)
    name*: String;
    text*: String;  (* as the traces and messages show it: the name, or
                       a literal as the grammar first spells it *)
    graph*: Node;  (* nt: the production's graph *)
    tokenKind*: INTEGER;  (* t: fixedToken, classToken, ... *)
    deletable*: BOOLEAN;  (* nt: it can derive the empty string *)
    firstReady*: BOOLEAN;  (* nt: first is computed *)
    first*: BitSet.Set;  (* nt: the terminals it can start with *)
    follow*: BitSet.Set;  (* nt: the terminals that can follow it *)
    nts*: BitSet.Set;  (* nt: the nonterminals whose followers are its followers too *)
    line*: LONGINT;  (* where the symbol is declared; 0 for a nonterminal used before *)
    col*: LONGINT;  (* the column there, from 1 *)
    beg*: LONGINT;  (* the byte position there, from 0 *)
    attrPos*: Position;  (* nt: its formal attributes, or NIL *)
    semPos*: Position;  (* pr: its action; nt: its local declarations *)
    hnext: Symbol  (* t, nt: the next in its chain of Tab.tHash or Tab.ntHash *)
  END;

  NodeDesc* = RECORD
    n*: LONGINT;  (* number *)
    typ*: INTEGER;  (* t, nt, wt, chr, clas, any, eps, sem, sync, alt, iter, opt, rslv *)
    next*: Node;  (* the next node in the sequence *)
    down*: Node;  (* alt: the next alternative *)
    sub*: Node;  (* alt, iter, opt: the first node of the body *)
    up*: BOOLEAN;  (* next leads up from a body *)
    sym*: Symbol;  (* t, nt, wt: the symbol *)
    val*: LONGINT;  (* chr: the character; clas: the class number *)
    code*: INTEGER;  (* chr, clas: normalTrans or contextTrans *)
    set*: BitSet.Set;  (* any, sync: the terminals it stands for *)
    pos*: Position;  (* nt, t, wt: actual attributes; sem, rslv: the text *)
    line*: LONGINT;  (* where the node is in the grammar; 0 for a node made by Tab *)
    col*: LONGINT;  (* the column there, from 1 *)
    beg*: LONGINT;  (* the byte position there, from 0 *)
    state*: State  (* in a token's graph: the DFA state the node stands for *)
  END;

  (* the start and end of a piece of graph *)
  Graph* = POINTER TO GraphDesc;
  GraphDesc* = RECORD
    l*: Node;  (* left end *)
    r*: Node;  (* right end: the list of nodes to link to what follows *)
    (* where MakeAlternative's walks resumed last time, so a production of
       n alternatives is built in time linear in n (PLAN.md E20): lastAlt
       is on the down list from altHead, lastEnd on the next list from
       endHead; each is used only while g.l and g.r are still those heads *)
    altHead, lastAlt, endHead, lastEnd: Node
  END;

  CharClass* = POINTER TO CharClassDesc;
  CharClassDesc* = RECORD
    n*: LONGINT;  (* number *)
    name*: String;
    set*: CharSet.Set
  END;

  (* growable arrays, as C#'s ArrayLists: Get(i) is element i, 0 .. count-1 *)
  Symbols = POINTER TO ARRAY OF Symbol;
  SymbolList* = POINTER TO SymbolListDesc;
  SymbolListDesc* = RECORD
    count-: LONGINT;
    elem: Symbols
  END;

  Nodes = POINTER TO ARRAY OF Node;
  NodeList* = POINTER TO NodeListDesc;
  NodeListDesc* = RECORD
    count-: LONGINT;
    elem: Nodes
  END;

  CharClasses = POINTER TO ARRAY OF CharClass;
  ClassList* = POINTER TO ClassListDesc;
  ClassListDesc* = RECORD
    count-: LONGINT;
    elem: CharClasses
  END;

  (* a token declared as a literal (C#'s literals Hashtable) *)
  Literal = POINTER TO LiteralDesc;
  LiteralDesc = RECORD
    name: String;  (* the literal, in double quotes *)
    text: String;  (* the literal as the grammar spells it *)
    sym: Symbol;
    next: Literal;
    hnext: Literal  (* the next in its chain of Tab.litHash *)
  END;

  (* NoCircularProductions: left --> right, with nothing else *)
  CNode = POINTER TO CNodeDesc;
  CNodeDesc = RECORD
    left, right: Symbol;
    at: Node;  (* where right is used in left's production *)
    next: CNode
  END;

  (* a generated module, not yet written *)
  Output = POINTER TO OutputDesc;
  OutputDesc = RECORD
    t: Texts.Text;
    path: ARRAY CRF.pathLength OF CHAR;
    next: Output
  END;

  (* a frame being copied (PLAN.md D7.4) *)
  Frame* = POINTER TO FrameDesc;
  FrameDesc* = RECORD
    r: Texts.Reader;
    path: ARRAY 2 * CRF.pathLength OF CHAR;
    ok-: BOOLEAN  (* no marker has been missing *)
  END;

  Tab* = POINTER TO TabDesc;
  TabDesc* = RECORD
    errors*: CocoS.Errors;  (* where the checks report *)
    trace*: Texts.Text;  (* where the traces go *)
    srcName*: ARRAY CRF.pathLength OF CHAR;  (* the grammar's file *)
    srcDir*: ARRAY CRF.pathLength OF CHAR;  (* its directory; "" for the current one *)
    frameDir*: ARRAY CRF.pathLength OF CHAR;  (* where the frames are looked for first; "" for none *)
    lastFrameDir*: ARRAY CRF.pathLength OF CHAR;  (* and last, the installed frames (PLAN.md D9.6); "" for none *)
    outDir*: ARRAY CRF.pathLength OF CHAR;  (* where the generated modules go; "" likewise *)
    semDeclPos*: Position;  (* the grammar's declarations, after COMPILER name *)
    ignored*: CharSet.Set;  (* the characters the scanner skips *)
    ddt*: ARRAY 10 OF BOOLEAN;  (* trace switches, $0 to $9 *)
    checkEOF*: BOOLEAN;  (* the parser expects EOF after the start symbol: $checkEOF *)
    lines*: BOOLEAN;  (* mark the grammar's text in the parser with its lines: -lines (PLAN.md E18) *)
    moduleName*: ARRAY CRF.pathLength OF CHAR;  (* the modules' prefix, -module or $module; "" for none (PLAN.md D7.5) *)
    moduleArg*: BOOLEAN;  (* moduleName came from -module, and $module does not change it *)
    input*: INTEGER;  (* what the scanner reads: bytesInput, utf8Input or detectInput; -input or $input (PLAN.md D8.1) *)
    inputArg*: BOOLEAN;  (* input came from -input, and $input does not change it *)
    gramSy*: Symbol;  (* the start symbol *)
    eofSy*: Symbol;
    noSym*: Symbol;  (* stands for a symbol that is not one *)
    allSyncSets*: BitSet.Set;  (* the union of the SYNC sets *)
    terminals-: SymbolList;  (* terminal n is terminals.Get(n) *)
    pragmas-: SymbolList;
    nonterminals-: SymbolList;  (* nonterminal n is nonterminals.Get(n) *)
    nodes-: NodeList;  (* node n is nodes.Get(n) *)
    classes-: ClassList;  (* class n is classes.Get(n) *)
    literals: Literal;  (* in the order declared *)
    lastLiteral: Literal;
    (* chains of the terminals, nonterminals and literals by Hash of
       their names, each in the order declared (PLAN.md E17) *)
    tHash, ntHash: ARRAY hashSize OF Symbol;
    litHash: ARRAY hashSize OF Literal;
    dummyNode: Node;  (* node 0 *)
    dummyName: INTEGER;  (* the next class "#A", "#B", ... *)
    visited: BitSet.Set;  (* marks for graph walks *)
    (* First's result for each node, by node number, once CompSymbolSets
       has computed everything First depends on: the deletable symbols,
       the first sets and the ANY sets (PLAN.md E21) *)
    firstOf: POINTER TO ARRAY OF BitSet.Set;
    curSy: Symbol;  (* the symbol whose sets are being computed *)
    outputs, lastOutput: Output;  (* in the order StoreOutput was called *)
    w: Texts.Writer  (* traces *)
  END;

  Ints = POINTER TO ARRAY OF LONGINT;
  (* a graph whose nodes are the nonterminals, by number: the edges from
     i are to[k] for k = first[i], next[k], ... up to -1 (PLAN.md E19) *)
  NtGraph = RECORD
    first, next, to: Ints;
    count: LONGINT  (* the edges *)
  END;

(* ---------- Lists ---------- *)

PROCEDURE NewSymbolList* (): SymbolList;
  VAR l: SymbolList;
BEGIN
  NEW(l); l.count := 0; NEW(l.elem, initialSize); RETURN l
END NewSymbolList;

(* append sym to l *)
PROCEDURE (l: SymbolList) Add* (sym: Symbol);
  VAR new: Symbols; i: LONGINT;
BEGIN
  IF l.count = LEN(l.elem^) THEN
    NEW(new, 2 * LEN(l.elem^));
    FOR i := 0 TO l.count - 1 DO new[i] := l.elem[i] END;
    l.elem := new
  END;
  l.elem[l.count] := sym; INC(l.count)
END Add;

(* element i, 0 <= i < count *)
PROCEDURE (l: SymbolList) Get* (i: LONGINT): Symbol;
BEGIN
  ASSERT((i >= 0) & (i < l.count)); RETURN l.elem[i]
END Get;

PROCEDURE NewNodeList* (): NodeList;
  VAR l: NodeList;
BEGIN
  NEW(l); l.count := 0; NEW(l.elem, initialSize); RETURN l
END NewNodeList;

PROCEDURE (l: NodeList) Add* (n: Node);
  VAR new: Nodes; i: LONGINT;
BEGIN
  IF l.count = LEN(l.elem^) THEN
    NEW(new, 2 * LEN(l.elem^));
    FOR i := 0 TO l.count - 1 DO new[i] := l.elem[i] END;
    l.elem := new
  END;
  l.elem[l.count] := n; INC(l.count)
END Add;

PROCEDURE (l: NodeList) Get* (i: LONGINT): Node;
BEGIN
  ASSERT((i >= 0) & (i < l.count)); RETURN l.elem[i]
END Get;

PROCEDURE NewClassList* (): ClassList;
  VAR l: ClassList;
BEGIN
  NEW(l); l.count := 0; NEW(l.elem, initialSize); RETURN l
END NewClassList;

PROCEDURE (l: ClassList) Add* (c: CharClass);
  VAR new: CharClasses; i: LONGINT;
BEGIN
  IF l.count = LEN(l.elem^) THEN
    NEW(new, 2 * LEN(l.elem^));
    FOR i := 0 TO l.count - 1 DO new[i] := l.elem[i] END;
    l.elem := new
  END;
  l.elem[l.count] := c; INC(l.count)
END Add;

PROCEDURE (l: ClassList) Get* (i: LONGINT): CharClass;
BEGIN
  ASSERT((i >= 0) & (i < l.count)); RETURN l.elem[i]
END Get;

(* ---------- Positions and graphs ---------- *)

PROCEDURE NewPosition* (beg, end, col, line: LONGINT): Position;
  VAR pos: Position;
BEGIN
  NEW(pos); pos.beg := beg; pos.end := end; pos.col := col; pos.line := line;
  RETURN pos
END NewPosition;

(* a graph of the one node n *)
PROCEDURE NewGraph* (n: Node): Graph;
  VAR g: Graph;
BEGIN
  NEW(g); g.l := n; g.r := n; RETURN g
END NewGraph;

(* ---------- Trace output ---------- *)

(* a line end in w, unless the text t, which w is to be appended to, is
   empty or ends in one: so that a trace or message starts on a line of
   its own *)
PROCEDURE BeginLine* (VAR w: Texts.Writer; t: Texts.Text);
  VAR r: Texts.Reader; ch: CHAR;
BEGIN
  IF t.len > 0 THEN
    Texts.OpenReader(r, t, t.len - 1); Texts.Read(r, ch);
    IF ch # 0DX THEN Texts.WriteLn(w) END
  END
END BeginLine;

PROCEDURE Flush (tab: Tab);
BEGIN Texts.Append(tab.trace, tab.w.buf)
END Flush;

PROCEDURE Spaces (VAR w: Texts.Writer; n: LONGINT);
BEGIN
  WHILE n > 0 DO Texts.Write(w, " "); DEC(n) END
END Spaces;

(* append s to d, cut to fit *)
PROCEDURE Append* (VAR d: ARRAY OF CHAR; s: ARRAY OF CHAR);
  VAR i, j: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(d)) & (d[i] # 0X) DO INC(i) END;
  j := 0;
  WHILE (i < LEN(d) - 1) & (j < LEN(s)) & (s[j] # 0X) DO d[i] := s[j]; INC(i); INC(j) END;
  IF i < LEN(d) THEN d[i] := 0X END
END Append;

(* s is an Oberon identifier: a letter, then letters and digits *)
PROCEDURE IsIdent* (s: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  IF ~((CAP(s[0]) >= "A") & (CAP(s[0]) <= "Z")) THEN RETURN FALSE END;
  i := 1;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO
    IF ~((CAP(s[i]) >= "A") & (CAP(s[i]) <= "Z") OR (s[i] >= "0") & (s[i] <= "9")) THEN RETURN FALSE END;
    INC(i)
  END;
  RETURN TRUE
END IsIdent;

PROCEDURE Length (s: ARRAY OF CHAR): LONGINT;
  VAR i: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(s)) & (s[i] # 0X) DO INC(i) END;
  RETURN i
END Length;

(* ch continues a character in UTF-8, in which names are kept *)
PROCEDURE Continues (ch: CHAR): BOOLEAN;
BEGIN RETURN (ch >= 80X) & (ch < 0C0X)
END Continues;

(* the columns s takes: its characters, not its bytes (PLAN.md B5) *)
PROCEDURE Width (s: ARRAY OF CHAR): LONGINT;
  VAR i, n: LONGINT;
BEGIN
  i := 0; n := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO
    IF ~Continues(s[i]) THEN INC(n) END;
    INC(i)
  END;
  RETURN n
END Width;

(* s left-justified in n columns, cut to n characters (C#'s Name is n = 12) *)
PROCEDURE WriteName* (VAR w: Texts.Writer; s: ARRAY OF CHAR; n: LONGINT);
  VAR i, col: LONGINT;
BEGIN
  i := 0; col := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) & ((col < n) OR Continues(s[i])) DO
    IF ~Continues(s[i]) THEN INC(col) END;
    Texts.Write(w, s[i]); INC(i)
  END;
  Spaces(w, n - col)
END WriteName;

(* s left-justified in at least n columns *)
PROCEDURE WriteLeft (VAR w: Texts.Writer; s: ARRAY OF CHAR; n: LONGINT);
BEGIN
  Texts.WriteString(w, s); Spaces(w, n - Width(s))
END WriteLeft;

(* the number of p, "-" before it if up, right-justified in 5 columns (C#'s Ptr) *)
PROCEDURE WritePtr (VAR w: Texts.Writer; p: Node; up: BOOLEAN);
  VAR n, digits, x: LONGINT;
BEGIN
  IF p = NIL THEN n := 0 ELSE n := p.n END;
  IF ~up THEN Texts.WriteInt(w, n, 5)
  ELSE
    digits := 1; x := n; WHILE x >= 10 DO x := x DIV 10; INC(digits) END;
    Spaces(w, 5 - digits - 1); Texts.Write(w, "-"); Texts.WriteInt(w, n, 0)
  END
END WritePtr;

(* pos.beg in 5 columns, or blanks (C#'s Pos) *)
PROCEDURE WritePos (VAR w: Texts.Writer; pos: Position);
BEGIN
  IF pos = NIL THEN Spaces(w, 5) ELSE Texts.WriteInt(w, pos.beg, 5) END
END WritePos;

(* the node type in 4 columns (C#'s nTyp) *)
PROCEDURE WriteTyp* (VAR w: Texts.Writer; typ: INTEGER);
BEGIN
  CASE typ OF
  | t: Texts.WriteString(w, "t   ")
  | pr: Texts.WriteString(w, "pr  ")
  | nt: Texts.WriteString(w, "nt  ")
  | clas: Texts.WriteString(w, "clas")
  | chr: Texts.WriteString(w, "chr ")
  | wt: Texts.WriteString(w, "wt  ")
  | any: Texts.WriteString(w, "any ")
  | eps: Texts.WriteString(w, "eps ")
  | sync: Texts.WriteString(w, "sync")
  | sem: Texts.WriteString(w, "sem ")
  | alt: Texts.WriteString(w, "alt ")
  | iter: Texts.WriteString(w, "iter")
  | opt: Texts.WriteString(w, "opt ")
  | rslv: Texts.WriteString(w, "rslv")
  ELSE Texts.WriteString(w, "    ")
  END
END WriteTyp;

(* the terminals in s, from column indent, in lines of less than 80 *)
PROCEDURE (tab: Tab) PrintSet* (s: BitSet.Set; indent: LONGINT);
  VAR col, len, i: LONGINT; sym: Symbol;
BEGIN
  col := indent;
  FOR i := 0 TO tab.terminals.count - 1 DO
    sym := tab.terminals.elem[i];
    IF s.Get(sym.n) THEN
      len := Width(sym.text^);
      IF col + len >= 80 THEN
        Texts.WriteLn(tab.w);
        col := 1; WHILE col < indent DO Texts.Write(tab.w, " "); INC(col) END
      END;
      Texts.WriteString(tab.w, sym.text^); Texts.Write(tab.w, " ");
      INC(col, len + 1)
    END
  END;
  IF col = indent THEN Texts.WriteString(tab.w, "-- empty set --") END;
  Texts.WriteLn(tab.w); Flush(tab)
END PrintSet;

(* ---------- Strings and escapes ---------- *)

PROCEDURE HexVal (ch: CHAR): LONGINT;
BEGIN
  IF (ch >= "0") & (ch <= "9") THEN RETURN ORD(ch) - ORD("0")
  ELSIF (ch >= "a") & (ch <= "f") THEN RETURN ORD(ch) - ORD("a") + 10
  ELSIF (ch >= "A") & (ch <= "F") THEN RETURN ORD(ch) - ORD("A") + 10
  ELSE RETURN -1
  END
END HexVal;

(* the characters of s[beg .. end-1], their escapes replaced, in
   val[0 .. len-1] (C#'s Unescape); FALSE if an escape is bad, which
   the caller reports as "bad escape sequence in string or character".
   \x and \u take exactly 4 hex digits, as in C#. *)
PROCEDURE Unescape* (s: ARRAY OF CHAR; beg, end: LONGINT; VAR val: Codes; VAR len: LONGINT): BOOLEAN;
  VAR i, k, d, n: LONGINT; ok: BOOLEAN; r: Utf8.Rune;
BEGIN
  IF end < beg THEN end := beg END;
  NEW(val, end - beg + 1); len := 0; ok := TRUE; i := beg;
  WHILE i < end DO
    IF (s[i] = "\") & (i + 1 < end) THEN
      n := -1;
      CASE s[i+1] OF
      | "\": n := 5CH | "'": n := 27H | 22X: n := 22H
      | "r": n := 0DH | "n": n := 0AH | "t": n := 9H | "0": n := 0
      | "a": n := 7H | "b": n := 8H | "f": n := 0CH | "v": n := 0BH
      | "u", "x":
        IF i + 6 <= end THEN
          n := 0;
          FOR k := i + 2 TO i + 5 DO
            d := HexVal(s[k]);
            IF d < 0 THEN ok := FALSE ELSE n := 16 * n + d END
          END;
          INC(i, 4)
        ELSE ok := FALSE; i := end - 2
        END
      ELSE ok := FALSE
      END;
      IF n >= 0 THEN val[len] := n; INC(len) END;
      INC(i, 2)
    ELSIF s[i] = "\" THEN ok := FALSE; INC(i)
    ELSIF s[i] >= 80X THEN  (* a token's text is UTF-8 (PLAN.md D8.4) *)
      IF Utf8.Decode(s, i, r) THEN END;
      val[len] := r; INC(len)
    ELSE val[len] := ORD(s[i]); INC(len); INC(i)
    END
  END;
  RETURN ok
END Unescape;

(* val[0 .. len-1] in double quotes, with escapes for the backslash,
   the quotes, the control characters and those above 7FX, as \uXXXX
   in lower case (C#'s Escape): the name of a literal *)
PROCEDURE Escape* (val: Codes; len: LONGINT): String;
  VAR s: String; i, j, k, n, d: LONGINT;

  PROCEDURE Put (ch: CHAR);
  BEGIN s[j] := ch; INC(j)
  END Put;

BEGIN
  NEW(s, 6 * len + 3); j := 0; Put(22X);
  FOR i := 0 TO len - 1 DO
    n := val[i];
    IF n = 5CH THEN Put("\"); Put("\")
    ELSIF n = 27H THEN Put("\"); Put("'")
    ELSIF n = 22H THEN Put("\"); Put(22X)
    ELSIF n = 9H THEN Put("\"); Put("t")
    ELSIF n = 0DH THEN Put("\"); Put("r")
    ELSIF n = 0AH THEN Put("\"); Put("n")
    ELSIF n > 0FFFFH THEN  (* no escape: as itself, in UTF-8 (PLAN.md D8) *)
      k := j; IF Utf8.Encode(VAL(Utf8.Rune, n), s^, k) THEN j := k ELSE Put("?") END
    ELSIF (n < 20H) OR (n > 7FH) THEN
      Put("\"); Put("u");
      FOR k := 3 TO 0 BY -1 DO
        d := ASH(n, -4 * k) MOD 16;
        IF d < 10 THEN Put(CHR(d + ORD("0"))) ELSE Put(CHR(d - 10 + ORD("a"))) END
      END
    ELSE Put(CHR(n))
    END
  END;
  Put(22X); s[j] := 0X;
  RETURN s
END Escape;

(* the characters of the literal name, which is in double quotes, as
   Escape makes it *)
PROCEDURE LiteralValue* (name: ARRAY OF CHAR; VAR val: Codes; VAR len: LONGINT);
  VAR ok: BOOLEAN;
BEGIN
  ok := Unescape(name, 1, Length(name) - 1, val, len)
END LiteralValue;

(* the setting named s, bytes, utf8 or detect, in input (PLAN.md
   D8.1); FALSE for any other s *)
PROCEDURE InputSetting* (s: ARRAY OF CHAR; VAR input: INTEGER): BOOLEAN;
BEGIN
  IF s = "bytes" THEN input := bytesInput
  ELSIF s = "utf8" THEN input := utf8Input
  ELSIF s = "detect" THEN input := detectInput
  ELSE RETURN FALSE
  END;
  RETURN TRUE
END InputSetting;

(* whether the scanner reads code points, not bytes *)
PROCEDURE (tab: Tab) CodePoints* (): BOOLEAN;
BEGIN RETURN tab.input # bytesInput
END CodePoints;

(* ---------- Symbols ---------- *)

(* the chain that name s is in, in Tab.tHash, ntHash or litHash *)
PROCEDURE Hash* (s: ARRAY OF CHAR): LONGINT;
  VAR h, i: LONGINT;
BEGIN
  h := 0; i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO h := (h * 31 + ORD(s[i])) MOD hashSize; INC(i) END;
  RETURN h
END Hash;

(* put sym at the end of its chain in table *)
PROCEDURE Chain (VAR table: ARRAY OF Symbol; sym: Symbol);
  VAR h: LONGINT; s: Symbol;
BEGIN
  sym.hnext := NIL; h := Hash(sym.name^);
  IF table[h] = NIL THEN table[h] := sym
  ELSE s := table[h]; WHILE s.hnext # NIL DO s := s.hnext END; s.hnext := sym
  END
END Chain;

(* the first symbol in table called name, or NIL *)
PROCEDURE Lookup (VAR table: ARRAY OF Symbol; name: ARRAY OF CHAR): Symbol;
  VAR s: Symbol;
BEGIN
  s := table[Hash(name)]; WHILE (s # NIL) & (s.name^ # name) DO s := s.hnext END;
  RETURN s
END Lookup;

(* a new symbol of type typ (t, nt or pr) *)
PROCEDURE (tab: Tab) NewSym* (typ: INTEGER; name: ARRAY OF CHAR; line: LONGINT): Symbol;
  VAR sym: Symbol;
BEGIN
  NEW(sym); sym.typ := typ; sym.name := CocoS.NewString(name); sym.text := sym.name;
  sym.line := line;
  CASE typ OF
  | t: sym.n := tab.terminals.count; tab.terminals.Add(sym); Chain(tab.tHash, sym)
  | pr: tab.pragmas.Add(sym)  (* numbered by RenumberPragmas *)
  | nt: sym.n := tab.nonterminals.count; tab.nonterminals.Add(sym); Chain(tab.ntHash, sym)
  END;
  RETURN sym
END NewSym;

(* the terminal or nonterminal called name, or NIL *)
PROCEDURE (tab: Tab) FindSym* (name: ARRAY OF CHAR): Symbol;
  VAR sym: Symbol;
BEGIN
  sym := Lookup(tab.tHash, name);
  IF sym = NIL THEN sym := Lookup(tab.ntHash, name) END;
  RETURN sym
END FindSym;

(* the token declared as the literal s, or NIL (C# tab.literals[s]) *)
PROCEDURE (tab: Tab) FindLiteral* (s: ARRAY OF CHAR): Symbol;
  VAR l: Literal;
BEGIN
  l := tab.litHash[Hash(s)]; WHILE (l # NIL) & (l.name^ # s) DO l := l.hnext END;
  IF l = NIL THEN RETURN NIL ELSE RETURN l.sym END
END FindLiteral;

(* record that the literal s, which the grammar spells text, is the
   token sym (C# tab.literals[s] = sym) *)
PROCEDURE (tab: Tab) NewLiteral* (s, text: ARRAY OF CHAR; sym: Symbol);
  VAR l: Literal; h: LONGINT;
BEGIN
  h := Hash(s);
  l := tab.litHash[h]; WHILE (l # NIL) & (l.name^ # s) DO l := l.hnext END;
  IF l # NIL THEN l.sym := sym
  ELSE
    NEW(l); l.name := CocoS.NewString(s); l.text := CocoS.NewString(text);
    l.sym := sym; l.next := NIL;
    l.hnext := tab.litHash[h]; tab.litHash[h] := l;  (* a name is in a chain once *)
    IF tab.literals = NIL THEN tab.literals := l ELSE tab.lastLiteral.next := l END;
    tab.lastLiteral := l
  END
END NewLiteral;

(* the literal of token sym, or NIL (C# searches the literals for sym) *)
PROCEDURE (tab: Tab) LiteralOf* (sym: Symbol): String;
  VAR l: Literal;
BEGIN
  l := tab.literals; WHILE (l # NIL) & (l.sym # sym) DO l := l.next END;
  IF l = NIL THEN RETURN NIL ELSE RETURN l.name END
END LiteralOf;

(* give the pragmas numbers after the terminals' *)
PROCEDURE (tab: Tab) RenumberPragmas*;
  VAR i, n: LONGINT;
BEGIN
  n := tab.terminals.count;
  FOR i := 0 TO tab.pragmas.count - 1 DO tab.pragmas.elem[i].n := n; INC(n) END
END RenumberPragmas;

(* to w, a line "nameSym* = n;" for each terminal and pragma
   whose name starts with a letter, as C#'s GenTokens and GenPragmas
   write "_name" (PLAN.md D7.3), indented with a tab: EOF's is EOFSym; literals and noSym's
   "???" have none *)
PROCEDURE (tab: Tab) WriteTokenConsts* (VAR w: Texts.Writer);

  PROCEDURE List (l: SymbolList);
    VAR i: LONGINT; sym: Symbol; c: CHAR;
  BEGIN
    FOR i := 0 TO l.count - 1 DO
      sym := l.elem[i]; c := sym.name[0];
      IF (c >= "A") & (c <= "Z") OR (c >= "a") & (c <= "z") THEN
        Texts.WriteString(w, "  "); Texts.WriteString(w, sym.name^);
        Texts.WriteString(w, "Sym* = "); Texts.WriteInt(w, sym.n, 0);
        Texts.Write(w, ";"); Texts.WriteLn(w)
      END
    END
  END List;

BEGIN
  List(tab.terminals); List(tab.pragmas)
END WriteTokenConsts;

PROCEDURE (tab: Tab) PrintSym (sym: Symbol);
BEGIN
  Texts.WriteInt(tab.w, sym.n, 3); Texts.Write(tab.w, " ");
  WriteName(tab.w, sym.text^, 12); Spaces(tab.w, 2); Texts.Write(tab.w, " ");
  WriteTyp(tab.w, sym.typ);
  IF sym.attrPos = NIL THEN Texts.WriteString(tab.w, " false ") ELSE Texts.WriteString(tab.w, " true  ") END;
  IF sym.typ = nt THEN
    IF sym.graph = NIL THEN Texts.WriteInt(tab.w, 0, 5) ELSE Texts.WriteInt(tab.w, sym.graph.n, 5) END;
    IF sym.deletable THEN Texts.WriteString(tab.w, " true  ") ELSE Texts.WriteString(tab.w, " false ") END
  ELSE Spaces(tab.w, 12)
  END;
  Texts.WriteInt(tab.w, sym.line, 5); Texts.Write(tab.w, " ");
  CASE sym.tokenKind OF
  | fixedToken: Texts.WriteString(tab.w, "fixedToken")
  | classToken: Texts.WriteString(tab.w, "classToken")
  | litToken: Texts.WriteString(tab.w, "litToken")
  | classLitToken: Texts.WriteString(tab.w, "classLitToken")
  END;
  Texts.WriteLn(tab.w)
END PrintSym;

PROCEDURE (tab: Tab) PrintSymbolTable*;
  VAR i: LONGINT; l: Literal;
BEGIN
  BeginLine(tab.w, tab.trace);
  Texts.WriteString(tab.w, "Symbol Table:"); Texts.WriteLn(tab.w);
  Texts.WriteString(tab.w, "------------"); Texts.WriteLn(tab.w); Texts.WriteLn(tab.w);
  Texts.WriteString(tab.w, " nr name          typ  hasAt graph  del    line tokenKind"); Texts.WriteLn(tab.w);
  FOR i := 0 TO tab.terminals.count - 1 DO tab.PrintSym(tab.terminals.elem[i]) END;
  FOR i := 0 TO tab.pragmas.count - 1 DO tab.PrintSym(tab.pragmas.elem[i]) END;
  FOR i := 0 TO tab.nonterminals.count - 1 DO tab.PrintSym(tab.nonterminals.elem[i]) END;
  Texts.WriteLn(tab.w);
  Texts.WriteString(tab.w, "Literal Tokens:"); Texts.WriteLn(tab.w);
  Texts.WriteString(tab.w, "--------------"); Texts.WriteLn(tab.w);
  l := tab.literals;
  WHILE l # NIL DO
    Texts.Write(tab.w, "_"); Texts.WriteString(tab.w, l.sym.name^); Texts.WriteString(tab.w, " = ");
    Texts.WriteString(tab.w, l.text^); Texts.Write(tab.w, "."); Texts.WriteLn(tab.w);
    l := l.next
  END;
  Texts.WriteLn(tab.w); Flush(tab)
END PrintSymbolTable;

(* ---------- Nodes and graphs ---------- *)

(* a new node of type typ for the symbol sym (or NIL) *)
PROCEDURE (tab: Tab) NewNode* (typ: INTEGER; sym: Symbol; line: LONGINT): Node;
  VAR n: Node;
BEGIN
  NEW(n); n.typ := typ; n.sym := sym; n.line := line;
  n.n := tab.nodes.count; tab.nodes.Add(n);
  RETURN n
END NewNode;

(* a new node of type typ with the body sub (alt, iter, opt) *)
PROCEDURE (tab: Tab) NewNodeSub* (typ: INTEGER; sub: Node): Node;
  VAR n: Node;
BEGIN
  n := tab.NewNode(typ, NIL, 0); n.sub := sub; RETURN n
END NewNodeSub;

(* a new node of type typ with the value val (chr, clas) *)
PROCEDURE (tab: Tab) NewNodeVal* (typ: INTEGER; val, line: LONGINT): Node;
  VAR n: Node;
BEGIN
  n := tab.NewNode(typ, NIL, line); n.val := val; RETURN n
END NewNodeVal;

(* make g the first alternative of a new alt node *)
PROCEDURE (tab: Tab) MakeFirstAlt* (g: Graph);
BEGIN
  g.l := tab.NewNodeSub(alt, g.l); g.l.line := g.l.sub.line;
  g.l.col := g.l.sub.col; g.l.beg := g.l.sub.beg;
  g.r.up := TRUE;
  g.l.next := g.r;
  g.r := g.l
END MakeFirstAlt;

(* add g2 to g as one more alternative; the result is in g *)
PROCEDURE (tab: Tab) MakeAlternative* (g, g2: Graph);
  VAR p: Node;
BEGIN
  g2.l := tab.NewNodeSub(alt, g2.l); g2.l.line := g2.l.sub.line;
  g2.l.col := g2.l.sub.col; g2.l.beg := g2.l.sub.beg;
  g2.l.up := TRUE;
  g2.r.up := TRUE;
  IF g.altHead = g.l THEN p := g.lastAlt ELSE p := g.l END;
  WHILE p.down # NIL DO p := p.down END;
  p.down := g2.l;
  g.altHead := g.l; g.lastAlt := g2.l;
  IF g.endHead = g.r THEN p := g.lastEnd ELSE p := g.r END;
  WHILE p.next # NIL DO p := p.next END;
  p.next := g2.l;  (* append the alternative to g's end list *)
  g2.l.next := g2.r;  (* append g2's end list to g's *)
  g.endHead := g.r; g.lastEnd := g2.l
END MakeAlternative;

(* append g2 to g; the result is in g *)
PROCEDURE (tab: Tab) MakeSequence* (g, g2: Graph);
  VAR p, q: Node;
BEGIN
  p := g.r.next; g.r.next := g2.l;  (* link the head node *)
  WHILE p # NIL DO  (* link the substructure *)
    q := p.next; p.next := g2.l;
    p := q
  END;
  g.r := g2.r
END MakeSequence;

(* make g the body of an iteration *)
PROCEDURE (tab: Tab) MakeIteration* (g: Graph);
  VAR p, q: Node;
BEGIN
  g.l := tab.NewNodeSub(iter, g.l);
  g.r.up := TRUE;
  p := g.r;
  g.r := g.l;
  WHILE p # NIL DO
    q := p.next; p.next := g.l;
    p := q
  END
END MakeIteration;

(* make g the body of an option *)
PROCEDURE (tab: Tab) MakeOption* (g: Graph);
BEGIN
  g.l := tab.NewNodeSub(opt, g.l);
  g.r.up := TRUE;
  g.l.next := g.r;
  g.r := g.l
END MakeOption;

(* end g's open ends *)
PROCEDURE (tab: Tab) Finish* (g: Graph);
  VAR p, q: Node;
BEGIN
  p := g.r;
  WHILE p # NIL DO
    q := p.next; p.next := NIL;
    p := q
  END;
  g.endHead := NIL  (* MakeAlternative's lastEnd is off the list now *)
END Finish;

(* drop the nodes of the token declarations, which the DFA holds now *)
PROCEDURE (tab: Tab) DeleteNodes*;
BEGIN
  tab.nodes := NewNodeList();
  tab.dummyNode := tab.NewNode(eps, NIL, 0)
END DeleteNodes;

(* the graph of chr nodes for the literal s, a name made by Escape *)
PROCEDURE (tab: Tab) StrToGraph* (s: ARRAY OF CHAR): Graph;
  VAR g: Graph; p: Node; i, len: LONGINT; val: Codes;
BEGIN
  LiteralValue(s, val, len);
  IF len = 0 THEN RETURN NewGraph(tab.NewNode(eps, NIL, 0)) END;  (* "": reported by Coco.ATG *)
  NEW(g); g.r := tab.dummyNode;
  FOR i := 0 TO len - 1 DO
    p := tab.NewNodeVal(chr, val[i], 0);
    g.r.next := p; g.r := p
  END;
  g.l := tab.dummyNode.next; tab.dummyNode.next := NIL;
  RETURN g
END StrToGraph;

(* mark the transitions in the graph from p as context transitions *)
PROCEDURE (tab: Tab) SetContextTrans* (p: Node);
BEGIN
  WHILE p # NIL DO
    IF (p.typ = chr) OR (p.typ = clas) THEN p.code := contextTrans
    ELSIF (p.typ = opt) OR (p.typ = iter) THEN tab.SetContextTrans(p.sub)
    ELSIF p.typ = alt THEN tab.SetContextTrans(p.sub); tab.SetContextTrans(p.down)
    END;
    IF p.up THEN RETURN END;
    p := p.next
  END
END SetContextTrans;

(* ---------- Deletability ---------- *)

PROCEDURE ^ DelSubGraph* (p: Node): BOOLEAN;

(* whether p can derive the empty string *)
PROCEDURE DelNode* (p: Node): BOOLEAN;
BEGIN
  IF p.typ = nt THEN RETURN p.sym.deletable
  ELSIF p.typ = alt THEN RETURN DelSubGraph(p.sub) OR (p.down # NIL) & DelSubGraph(p.down)
  ELSE
    RETURN (p.typ = iter) OR (p.typ = opt) OR (p.typ = sem) OR (p.typ = eps)
      OR (p.typ = rslv) OR (p.typ = sync)
  END
END DelNode;

(* whether the graph from p can derive the empty string *)
PROCEDURE DelGraph* (p: Node): BOOLEAN;
BEGIN
  RETURN (p = NIL) OR DelNode(p) & DelGraph(p.next)
END DelGraph;

(* the same, for the body of an alt, iter or opt, which ends at an up link *)
PROCEDURE DelSubGraph* (p: Node): BOOLEAN;
BEGIN
  RETURN (p = NIL) OR DelNode(p) & (p.up OR DelSubGraph(p.next))
END DelSubGraph;

PROCEDURE (tab: Tab) PrintNodes*;
  VAR i: LONGINT; p: Node; c: CharClass;
BEGIN
  BeginLine(tab.w, tab.trace);
  Texts.WriteString(tab.w, "Graph nodes:"); Texts.WriteLn(tab.w);
  Texts.WriteString(tab.w, "----------------------------------------------------"); Texts.WriteLn(tab.w);
  Texts.WriteString(tab.w, "   n type name          next  down   sub   pos  line"); Texts.WriteLn(tab.w);
  Texts.WriteString(tab.w, "                               val  code"); Texts.WriteLn(tab.w);
  Texts.WriteString(tab.w, "----------------------------------------------------"); Texts.WriteLn(tab.w);
  FOR i := 0 TO tab.nodes.count - 1 DO
    p := tab.nodes.elem[i];
    Texts.WriteInt(tab.w, p.n, 4); Texts.Write(tab.w, " "); WriteTyp(tab.w, p.typ); Texts.Write(tab.w, " ");
    IF p.sym # NIL THEN WriteName(tab.w, p.sym.text^, 12); Texts.Write(tab.w, " ")
    ELSIF p.typ = clas THEN
      c := tab.classes.Get(p.val); WriteName(tab.w, c.name^, 12); Texts.Write(tab.w, " ")
    ELSE Spaces(tab.w, 13)
    END;
    WritePtr(tab.w, p.next, p.up); Texts.Write(tab.w, " ");
    CASE p.typ OF
    | t, nt, wt: Spaces(tab.w, 13); WritePos(tab.w, p.pos)
    | chr: Texts.WriteInt(tab.w, p.val, 5); Texts.Write(tab.w, " "); Texts.WriteInt(tab.w, p.code, 5); Spaces(tab.w, 7)
    | clas: Spaces(tab.w, 6); Texts.WriteInt(tab.w, p.code, 5); Spaces(tab.w, 7)
    | alt, iter, opt: WritePtr(tab.w, p.down, FALSE); Texts.Write(tab.w, " "); WritePtr(tab.w, p.sub, FALSE); Spaces(tab.w, 7)
    | sem: Spaces(tab.w, 13); WritePos(tab.w, p.pos)
    | eps, any, sync: Spaces(tab.w, 18)
    ELSE
    END;
    Texts.WriteInt(tab.w, p.line, 5); Texts.WriteLn(tab.w)
  END;
  Texts.WriteLn(tab.w); Flush(tab)
END PrintNodes;

(* ---------- Character classes ---------- *)

(* a new class; the name "#" becomes "#A", "#B", ... *)
PROCEDURE (tab: Tab) NewCharClass* (name: ARRAY OF CHAR; s: CharSet.Set): CharClass;
  VAR c: CharClass;
BEGIN
  NEW(c);
  IF name = "#" THEN
    c.name := CocoS.NewString("#?"); c.name[1] := CHR(tab.dummyName); INC(tab.dummyName)
  ELSE c.name := CocoS.NewString(name)
  END;
  c.set := s;
  c.n := tab.classes.count; tab.classes.Add(c);
  RETURN c
END NewCharClass;

PROCEDURE (tab: Tab) FindCharClass* (name: ARRAY OF CHAR): CharClass;
  VAR i: LONGINT;
BEGIN
  FOR i := 0 TO tab.classes.count - 1 DO
    IF tab.classes.elem[i].name^ = name THEN RETURN tab.classes.elem[i] END
  END;
  RETURN NIL
END FindCharClass;

(* the class whose set equals s, or NIL (C#'s FindCharClass(CharSet)) *)
PROCEDURE (tab: Tab) FindCharClassSet* (s: CharSet.Set): CharClass;
  VAR i: LONGINT;
BEGIN
  FOR i := 0 TO tab.classes.count - 1 DO
    IF s.Equals(tab.classes.elem[i].set) THEN RETURN tab.classes.elem[i] END
  END;
  RETURN NIL
END FindCharClassSet;

PROCEDURE (tab: Tab) CharClassSet* (i: LONGINT): CharSet.Set;
  VAR c: CharClass;
BEGIN
  c := tab.classes.Get(i); RETURN c.set
END CharClassSet;

(* ch as a number, or in quotes if it is printable (C#'s Ch) *)
PROCEDURE WriteCh (VAR w: Texts.Writer; ch: LONGINT);
BEGIN
  IF (ch < ORD(" ")) OR (ch >= 127) OR (ch = ORD("'")) OR (ch = ORD("\")) THEN Texts.WriteInt(w, ch, 0)
  ELSE Texts.Write(w, "'"); Texts.Write(w, CHR(ch)); Texts.Write(w, "'")
  END
END WriteCh;

PROCEDURE (tab: Tab) WriteCharClasses*;
  VAR i: LONGINT; c: CharClass; r: CharSet.Range;
BEGIN
  BeginLine(tab.w, tab.trace);
  FOR i := 0 TO tab.classes.count - 1 DO
    c := tab.classes.elem[i];
    WriteLeft(tab.w, c.name^, 10); Texts.WriteString(tab.w, ": ");
    r := c.set.head;
    WHILE r # NIL DO
      WriteCh(tab.w, r.from);
      IF r.from < r.to THEN Texts.WriteString(tab.w, ".."); WriteCh(tab.w, r.to) END;
      Texts.Write(tab.w, " ");
      r := r.next
    END;
    Texts.WriteLn(tab.w)
  END;
  Texts.WriteLn(tab.w); Flush(tab)
END WriteCharClasses;

(* ---------- Graphs on the nonterminals ---------- *)

PROCEDURE InitGraph (VAR g: NtGraph; n: LONGINT);
  VAR i: LONGINT;
BEGIN
  NEW(g.first, n + 1); FOR i := 0 TO n DO g.first[i] := -1 END;
  NEW(g.next, 64); NEW(g.to, 64); g.count := 0
END InitGraph;

PROCEDURE AddEdge (VAR g: NtGraph; from, to: LONGINT);
  VAR next, newTo: Ints; i: LONGINT;
BEGIN
  IF g.count = LEN(g.to^) THEN
    NEW(next, 2 * g.count); NEW(newTo, 2 * g.count);
    FOR i := 0 TO g.count - 1 DO next[i] := g.next[i]; newTo[i] := g.to[i] END;
    g.next := next; g.to := newTo
  END;
  g.to[g.count] := to; g.next[g.count] := g.first[from]; g.first[from] := g.count; INC(g.count)
END AddEdge;

(* ---------- Symbol sets ---------- *)

PROCEDURE ^ (tab: Tab) First0 (p: Node; mark: BitSet.Set): BitSet.Set;

(* the first set of the alternatives from the alt node p down, for First0,
   which then goes on to p.next if del, which is DelNode(p). C#'s First0
   recurses on each alternative's alt node and asks DelNode of each, which
   looks at all the alternatives below it: time in n squared for n
   alternatives. This computes DelNode of every alt node in one pass from
   the bottom, and visits the same nodes, so the set is the same
   (PLAN.md E20) *)
PROCEDURE (tab: Tab) FirstAlts (p: Node; mark: BitSet.Set; VAR del: BOOLEAN): BitSet.Set;
  VAR fs: BitSet.Set; q: Node; a: Nodes; d: POINTER TO ARRAY OF BOOLEAN; n, k: LONGINT;
BEGIN
  n := 0; q := p; WHILE q # NIL DO INC(n); q := q.down END;
  NEW(a, n); NEW(d, n);
  k := 0; q := p; WHILE q # NIL DO a[k] := q; INC(k); q := q.down END;
  (* d[k] = DelNode(a[k]), as DelNode and DelSubGraph compute it *)
  k := n - 1;
  WHILE k >= 0 DO
    d[k] := DelSubGraph(a[k].sub)
      OR (k + 1 < n) & d[k + 1] & (a[k + 1].up OR DelSubGraph(a[k + 1].next));
    DEC(k)
  END;
  fs := tab.First0(p.sub, mark);
  k := 1;
  WHILE (k < n) & ~mark.Get(a[k].n) DO
    mark.Set(a[k].n, TRUE);
    fs.Or(tab.First0(a[k].sub, mark));
    IF d[k] THEN fs.Or(tab.First0(a[k].next, mark)) END;
    INC(k)
  END;
  del := d[0];
  RETURN fs
END FirstAlts;

(* the first set of the graph from p; mark holds the nodes seen *)
PROCEDURE (tab: Tab) First0 (p: Node; mark: BitSet.Set): BitSet.Set;
  VAR fs: BitSet.Set; del: BOOLEAN;
BEGIN
  fs := BitSet.New(tab.terminals.count);
  WHILE (p # NIL) & ~mark.Get(p.n) DO
    mark.Set(p.n, TRUE);
    CASE p.typ OF
    | nt:
      IF p.sym.firstReady THEN fs.Or(p.sym.first)
      ELSE fs.Or(tab.First0(p.sym.graph, mark))
      END
    | t, wt: fs.Set(p.sym.n, TRUE)
    | any: fs.Or(p.set)
    | alt: fs.Or(tab.FirstAlts(p, mark, del))
    | iter, opt: fs.Or(tab.First0(p.sub, mark))
    ELSE
    END;
    IF p.typ # alt THEN del := DelNode(p) END;
    IF ~del THEN RETURN fs END;
    p := p.next
  END;
  RETURN fs
END First0;

(* the terminals the graph from p can start with *)
PROCEDURE (tab: Tab) First* (p: Node): BitSet.Set;
  VAR fs: BitSet.Set;
BEGIN
  IF (tab.firstOf # NIL) & (p # NIL) & (p.n < LEN(tab.firstOf^)) THEN
    (* a copy, since callers change the set they get *)
    IF tab.firstOf[p.n] = NIL THEN
      tab.firstOf[p.n] := tab.First0(p, BitSet.New(tab.nodes.count))
    END;
    fs := tab.firstOf[p.n].Clone()
  ELSE fs := tab.First0(p, BitSet.New(tab.nodes.count))
  END;
  IF tab.ddt[3] THEN
    BeginLine(tab.w, tab.trace); Texts.WriteLn(tab.w);
    IF p # NIL THEN Texts.WriteString(tab.w, "First: node = "); Texts.WriteInt(tab.w, p.n, 0)
    ELSE Texts.WriteString(tab.w, "First: node = null")
    END;
    Texts.WriteLn(tab.w);
    tab.PrintSet(fs, 0)
  END;
  RETURN fs
END First;

PROCEDURE (tab: Tab) CompFirstSets;
  VAR i: LONGINT; sym: Symbol;
BEGIN
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    sym := tab.nonterminals.elem[i];
    sym.first := BitSet.New(tab.terminals.count); sym.firstReady := FALSE
  END;
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    sym := tab.nonterminals.elem[i];
    sym.first := tab.First(sym.graph); sym.firstReady := TRUE
  END
END CompFirstSets;

(* the direct successors of the nonterminals in the graph from p, in
   curSy's production; an edge in g from each one that can end it to
   curSy, whose followers are its too *)
PROCEDURE (tab: Tab) CompFollow (p: Node; VAR g: NtGraph);
  VAR s: BitSet.Set;
BEGIN
  WHILE (p # NIL) & ~tab.visited.Get(p.n) DO
    tab.visited.Set(p.n, TRUE);
    IF p.typ = nt THEN
      s := tab.First(p.next);
      p.sym.follow.Or(s);
      IF DelGraph(p.next) & ~p.sym.nts.Get(tab.curSy.n) THEN
        p.sym.nts.Set(tab.curSy.n, TRUE); AddEdge(g, p.sym.n, tab.curSy.n)
      END
    ELSIF (p.typ = opt) OR (p.typ = iter) THEN tab.CompFollow(p.sub, g)
    ELSIF p.typ = alt THEN tab.CompFollow(p.sub, g); tab.CompFollow(p.down, g)
    END;
    p := p.next
  END
END CompFollow;

(* add to each nonterminal's followers those of the nonterminals g leads
   to from it, and so on. The nonterminals of a component of g that is
   strongly connected have the same followers, so each component is
   done once, after those it leads to, which Tarjan's algorithm finds
   in that order: linear in the edges, where C#'s Complete walks g
   from each nonterminal, and searches every nonterminal at each step,
   for the same sets (PLAN.md E19) *)
PROCEDURE (tab: Tab) CloseFollow (VAR g: NtGraph);
  VAR n, i, j, m, k, v, w, top, sp, index: LONGINT; num, low, stack, path, edge: Ints;
    done: BitSet.Set; s: BitSet.Set;
BEGIN
  n := tab.nonterminals.count;
  NEW(num, n + 1); NEW(low, n + 1); NEW(stack, n + 1); NEW(path, n + 1); NEW(edge, n + 1);
  done := BitSet.New(n);  (* the nonterminals whose followers are complete *)
  FOR i := 0 TO n - 1 DO num[i] := 0 END;
  index := 0; sp := 0;
  FOR i := 0 TO n - 1 DO
    IF num[i] = 0 THEN
      top := 0; path[0] := i;
      INC(index); num[i] := index; low[i] := index; stack[sp] := i; INC(sp); edge[i] := g.first[i];
      WHILE top >= 0 DO
        v := path[top]; k := edge[v];
        IF k >= 0 THEN  (* the next edge from v *)
          edge[v] := g.next[k]; w := g.to[k];
          IF num[w] = 0 THEN
            INC(index); num[w] := index; low[w] := index; stack[sp] := w; INC(sp); edge[w] := g.first[w];
            INC(top); path[top] := w
          ELSIF ~done.Get(w) & (num[w] < low[v]) THEN low[v] := num[w]
          END
        ELSE  (* v is finished *)
          DEC(top);
          IF (top >= 0) & (low[v] < low[path[top]]) THEN low[path[top]] := low[v] END;
          IF low[v] = num[v] THEN  (* v's component is stack[j .. sp-1] *)
            j := sp; REPEAT DEC(j) UNTIL stack[j] = v;
            s := BitSet.New(tab.terminals.count);
            FOR m := j TO sp - 1 DO
              s.Or(tab.nonterminals.elem[stack[m]].follow);
              k := g.first[stack[m]];
              WHILE k >= 0 DO
                IF done.Get(g.to[k]) THEN s.Or(tab.nonterminals.elem[g.to[k]].follow) END;
                k := g.next[k]
              END
            END;
            FOR m := j TO sp - 1 DO tab.nonterminals.elem[stack[m]].follow.Or(s); done.Set(stack[m], TRUE) END;
            sp := j
          END
        END
      END
    END
  END
END CloseFollow;

PROCEDURE (tab: Tab) CompFollowSets;
  VAR i: LONGINT; sym: Symbol; g: NtGraph;
BEGIN
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    sym := tab.nonterminals.elem[i];
    sym.follow := BitSet.New(tab.terminals.count);
    sym.nts := BitSet.New(tab.nonterminals.count)
  END;
  tab.gramSy.follow.Set(tab.eofSy.n, TRUE);
  tab.visited := BitSet.New(tab.nodes.count);
  InitGraph(g, tab.nonterminals.count);
  FOR i := 0 TO tab.nonterminals.count - 1 DO  (* the direct successors of the nonterminals *)
    sym := tab.nonterminals.elem[i];
    tab.curSy := sym; tab.CompFollow(sym.graph, g)
  END;
  tab.CloseFollow(g);  (* add the indirect successors *)
  FOR i := 0 TO tab.nonterminals.count - 1 DO  (* as C#'s Complete leaves them *)
    tab.nonterminals.elem[i].nts.Clear
  END
END CompFollowSets;

(* the ANY node the graph from p can start with, or NIL *)
PROCEDURE LeadingAny (p: Node): Node;
  VAR a: Node;
BEGIN
  IF p = NIL THEN RETURN NIL END;
  a := NIL;
  IF p.typ = any THEN a := p
  ELSIF p.typ = alt THEN
    a := LeadingAny(p.sub);
    IF a = NIL THEN a := LeadingAny(p.down) END
  ELSIF (p.typ = opt) OR (p.typ = iter) THEN a := LeadingAny(p.sub)
  END;
  IF (a = NIL) & DelNode(p) & ~p.up THEN a := LeadingAny(p.next) END;
  RETURN a
END LeadingAny;

(* take out of the ANY sets the terminals that other paths start with *)
PROCEDURE (tab: Tab) FindAS (p: Node);
  VAR a, q: Node; s1, s: BitSet.Set;
BEGIN
  WHILE p # NIL DO
    IF (p.typ = opt) OR (p.typ = iter) THEN
      tab.FindAS(p.sub);
      a := LeadingAny(p.sub);
      IF a # NIL THEN a.set.Subtract(tab.First(p.next)) END
    ELSIF p.typ = alt THEN
      s1 := BitSet.New(tab.terminals.count);
      q := p;
      WHILE q # NIL DO
        tab.FindAS(q.sub);
        a := LeadingAny(q.sub);
        IF a # NIL THEN
          s := tab.First(q.down); s.Or(s1); a.set.Subtract(s)
        ELSE s1.Or(tab.First(q.sub))
        END;
        q := q.down
      END
    END;
    (* Take the terminals before ANY that may be left out from its set:
       a and b in [a] ANY, {a|b} ANY, [a][b] ANY, (a|) ANY, or
       A = [a]. A ANY *)
    IF DelNode(p) THEN
      a := LeadingAny(p.next);
      IF a # NIL THEN
        IF p.typ = nt THEN q := p.sym.graph ELSE q := p.sub END;
        a.set.Subtract(tab.First(q))
      END
    END;
    IF p.up THEN RETURN END;
    p := p.next
  END
END FindAS;

PROCEDURE (tab: Tab) CompAnySets;
  VAR i: LONGINT;
BEGIN
  FOR i := 0 TO tab.nonterminals.count - 1 DO tab.FindAS(tab.nonterminals.elem[i].graph) END
END CompAnySets;

(* the terminals that can come at p, in a production of curSy *)
PROCEDURE (tab: Tab) Expected* (p: Node; curSy: Symbol): BitSet.Set;
  VAR s: BitSet.Set;
BEGIN
  s := tab.First(p);
  IF DelGraph(p) THEN s.Or(curSy.follow) END;
  RETURN s
END Expected;

(* the same, but empty at a resolver; for the LL(1) checks *)
PROCEDURE (tab: Tab) Expected0* (p: Node; curSy: Symbol): BitSet.Set;
BEGIN
  IF p.typ = rslv THEN RETURN BitSet.New(tab.terminals.count)
  ELSE RETURN tab.Expected(p, curSy)
  END
END Expected0;

PROCEDURE (tab: Tab) CompSync (p: Node);
  VAR s: BitSet.Set;
BEGIN
  WHILE (p # NIL) & ~tab.visited.Get(p.n) DO
    tab.visited.Set(p.n, TRUE);
    IF p.typ = sync THEN
      s := tab.Expected(p.next, tab.curSy);
      s.Set(tab.eofSy.n, TRUE);
      tab.allSyncSets.Or(s);
      p.set := s
    ELSIF p.typ = alt THEN tab.CompSync(p.sub); tab.CompSync(p.down)
    ELSIF (p.typ = opt) OR (p.typ = iter) THEN tab.CompSync(p.sub)
    END;
    p := p.next
  END
END CompSync;

PROCEDURE (tab: Tab) CompSyncSets;
  VAR i: LONGINT;
BEGIN
  tab.allSyncSets := BitSet.New(tab.terminals.count);
  tab.allSyncSets.Set(tab.eofSy.n, TRUE);
  tab.visited := BitSet.New(tab.nodes.count);
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    tab.curSy := tab.nonterminals.elem[i]; tab.CompSync(tab.curSy.graph)
  END
END CompSyncSets;

(* give the ANY nodes every terminal but EOF *)
PROCEDURE (tab: Tab) SetupAnys*;
  VAR i: LONGINT; p: Node;
BEGIN
  FOR i := 0 TO tab.nodes.count - 1 DO
    p := tab.nodes.elem[i];
    IF p.typ = any THEN
      p.set := BitSet.New(tab.terminals.count); p.set.Fill;
      p.set.Set(tab.eofSy.n, FALSE)
    END
  END
END SetupAnys;

PROCEDURE (tab: Tab) CompDeletableSymbols*;
  VAR i: LONGINT; sym: Symbol; changed: BOOLEAN; s: ARRAY 256 OF CHAR;
BEGIN
  REPEAT
    changed := FALSE;
    FOR i := 0 TO tab.nonterminals.count - 1 DO
      sym := tab.nonterminals.elem[i];
      IF ~sym.deletable & (sym.graph # NIL) & DelGraph(sym.graph) THEN
        sym.deletable := TRUE; changed := TRUE
      END
    END
  UNTIL ~changed;
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    sym := tab.nonterminals.elem[i];
    IF sym.deletable THEN
      COPY(sym.name^, s); Append(s, " deletable");
      tab.errors.Warning(sym.line, sym.col, sym.beg, s)
    END
  END
END CompDeletableSymbols;

(* the first, follow, ANY and SYNC sets *)
PROCEDURE (tab: Tab) CompSymbolSets*;
  VAR i: LONGINT; sym: Symbol; p: Node;
BEGIN
  tab.firstOf := NIL;
  tab.CompDeletableSymbols;
  tab.CompFirstSets;
  tab.CompAnySets;
  NEW(tab.firstOf, tab.nodes.count);
  FOR i := 0 TO tab.nodes.count - 1 DO tab.firstOf[i] := NIL END;
  tab.CompFollowSets;
  tab.CompSyncSets;
  IF tab.ddt[1] THEN
    BeginLine(tab.w, tab.trace); Texts.WriteLn(tab.w);
    Texts.WriteString(tab.w, "First & follow symbols:"); Texts.WriteLn(tab.w);
    Texts.WriteString(tab.w, "----------------------"); Texts.WriteLn(tab.w); Texts.WriteLn(tab.w);
    FOR i := 0 TO tab.nonterminals.count - 1 DO
      sym := tab.nonterminals.elem[i];
      Texts.WriteString(tab.w, sym.name^); Texts.WriteLn(tab.w);
      Texts.WriteString(tab.w, "first:   "); tab.PrintSet(sym.first, 10);
      Texts.WriteString(tab.w, "follow:  "); tab.PrintSet(sym.follow, 10);
      Texts.WriteLn(tab.w)
    END;
    Flush(tab)
  END;
  IF tab.ddt[4] THEN
    BeginLine(tab.w, tab.trace); Texts.WriteLn(tab.w);
    Texts.WriteString(tab.w, "ANY and SYNC sets:"); Texts.WriteLn(tab.w);
    Texts.WriteString(tab.w, "-----------------"); Texts.WriteLn(tab.w);
    FOR i := 0 TO tab.nodes.count - 1 DO
      p := tab.nodes.elem[i];
      IF (p.typ = any) OR (p.typ = sync) THEN
        Texts.WriteInt(tab.w, p.n, 4); Texts.Write(tab.w, " ");
        WriteTyp(tab.w, p.typ); Texts.WriteString(tab.w, ": ");
        tab.PrintSet(p.set, 11)
      END
    END;
    Flush(tab)
  END
END CompSymbolSets;

(* ---------- Grammar checks ---------- *)

(* an error about sym, at its declaration *)
PROCEDURE (tab: Tab) SymErr (sym: Symbol; s1, s2, s3: ARRAY OF CHAR);
  VAR s: ARRAY 256 OF CHAR;
BEGIN
  COPY(s1, s); Append(s, s2); Append(s, s3);
  tab.errors.Error(sym.line, sym.col, sym.beg, s)
END SymErr;

(* the nodes of the nonterminals that the graph from p can derive alone,
   with nothing else, added to singles *)
PROCEDURE GetSingles (p: Node; singles: NodeList);
BEGIN
  IF p = NIL THEN RETURN END;  (* end of graph *)
  IF p.typ = nt THEN
    IF p.up OR DelGraph(p.next) THEN singles.Add(p) END
  ELSIF (p.typ = alt) OR (p.typ = iter) OR (p.typ = opt) THEN
    IF p.up OR DelGraph(p.next) THEN
      GetSingles(p.sub, singles);
      IF p.typ = alt THEN GetSingles(p.down, singles) END
    END
  END;
  IF ~p.up & DelNode(p) THEN GetSingles(p.next, singles) END
END GetSingles;

PROCEDURE (tab: Tab) NoCircularProductions* (): BOOLEAN;
  VAR ok, changed, onLeftSide, onRightSide: BOOLEAN; i, j: LONGINT;
    sym: Symbol; singles: NodeList; list, last, n, m, prev, c: CNode;
    msg: ARRAY 256 OF CHAR;
BEGIN
  list := NIL; last := NIL;
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    sym := tab.nonterminals.elem[i];
    singles := NewNodeList();
    GetSingles(sym.graph, singles);  (* the nonterminals s such that sym --> s *)
    FOR j := 0 TO singles.count - 1 DO
      NEW(c); c.left := sym; c.at := singles.elem[j]; c.right := c.at.sym; c.next := NIL;
      IF list = NIL THEN list := c ELSE last.next := c END;
      last := c
    END
  END;
  REPEAT  (* drop the pairs that are not in a cycle *)
    changed := FALSE;
    prev := NIL; n := list;
    WHILE n # NIL DO
      onLeftSide := FALSE; onRightSide := FALSE;
      m := list;
      WHILE m # NIL DO
        IF n.left = m.right THEN onRightSide := TRUE END;
        IF n.right = m.left THEN onLeftSide := TRUE END;
        m := m.next
      END;
      IF ~onLeftSide OR ~onRightSide THEN
        IF prev = NIL THEN list := n.next ELSE prev.next := n.next END;
        changed := TRUE
      ELSE prev := n
      END;
      n := n.next
    END
  UNTIL ~changed;
  ok := TRUE;
  n := list;
  WHILE n # NIL DO
    ok := FALSE;
    COPY(n.left.name^, msg); Append(msg, " --> "); Append(msg, n.right.name^);
    tab.errors.Error(n.at.line, n.at.col, n.at.beg, msg);
    n := n.next
  END;
  RETURN ok
END NoCircularProductions;

(* an LL(1) warning about the node at, in curSy's production *)
PROCEDURE (tab: Tab) LL1Error (cond: INTEGER; sym: Symbol; at: Node);
  VAR s: ARRAY 256 OF CHAR;
BEGIN
  s := "LL1 warning in "; Append(s, tab.curSy.name^); Append(s, ": ");
  IF sym # NIL THEN Append(s, sym.text^); Append(s, " is ") END;
  CASE cond OF
  | 1: Append(s, "start of several alternatives")
  | 2: Append(s, "start & successor of deletable structure")
  | 3: Append(s, "an ANY node that matches no symbol")
  | 4: Append(s, "contents of [...] or {...} must not be deletable")
  END;
  tab.errors.Warning(at.line, at.col, at.beg, s)
END LL1Error;

PROCEDURE (tab: Tab) CheckOverlap (s1, s2: BitSet.Set; cond: INTEGER; at: Node);
  VAR i: LONGINT; sym: Symbol;
BEGIN
  FOR i := 0 TO tab.terminals.count - 1 DO
    sym := tab.terminals.elem[i];
    IF s1.Get(sym.n) & s2.Get(sym.n) THEN tab.LL1Error(cond, sym, at) END
  END
END CheckOverlap;

PROCEDURE (tab: Tab) CheckAlts (p: Node);
  VAR s1, s2: BitSet.Set; q: Node;
BEGIN
  WHILE p # NIL DO
    IF p.typ = alt THEN
      q := p;
      s1 := BitSet.New(tab.terminals.count);
      WHILE q # NIL DO  (* each alternative *)
        s2 := tab.Expected0(q.sub, tab.curSy);
        tab.CheckOverlap(s1, s2, 1, q);
        s1.Or(s2);
        tab.CheckAlts(q.sub);
        q := q.down
      END
    ELSIF (p.typ = opt) OR (p.typ = iter) THEN
      IF DelSubGraph(p.sub) THEN tab.LL1Error(4, NIL, p)  (* e.g. [[...]] *)
      ELSE
        s1 := tab.Expected0(p.sub, tab.curSy);
        s2 := tab.Expected(p.next, tab.curSy);
        tab.CheckOverlap(s1, s2, 2, p)
      END;
      tab.CheckAlts(p.sub)
    ELSIF p.typ = any THEN
      IF p.set.Elements() = 0 THEN tab.LL1Error(3, NIL, p) END
      (* e.g. {ANY} ANY or [ANY] ANY or ( ANY | ANY ) *)
    END;
    IF p.up THEN RETURN END;
    p := p.next
  END
END CheckAlts;

PROCEDURE (tab: Tab) CheckLL1*;
  VAR i: LONGINT;
BEGIN
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    tab.curSy := tab.nonterminals.elem[i]; tab.CheckAlts(tab.curSy.graph)
  END
END CheckLL1;

PROCEDURE (tab: Tab) ResErr (p: Node; msg: ARRAY OF CHAR);
BEGIN
  tab.errors.Warning(p.line, p.pos.col, p.pos.beg, msg)
END ResErr;

PROCEDURE (tab: Tab) CheckRes (p: Node; rslvAllowed: BOOLEAN);
  VAR expected, soFar, fs, fsNext: BitSet.Set; q: Node;
BEGIN
  WHILE p # NIL DO
    CASE p.typ OF
    | alt:
      expected := BitSet.New(tab.terminals.count);
      q := p; WHILE q # NIL DO expected.Or(tab.Expected0(q.sub, tab.curSy)); q := q.down END;
      soFar := BitSet.New(tab.terminals.count);
      q := p;
      WHILE q # NIL DO
        IF q.sub.typ = rslv THEN
          fs := tab.Expected(q.sub.next, tab.curSy);
          IF fs.Intersects(soFar) THEN
            tab.ResErr(q.sub, "Resolver will never be evaluated. Place it at previous conflicting alternative.")
          END;
          IF ~fs.Intersects(expected) THEN
            tab.ResErr(q.sub, "Misplaced resolver: no LL(1) conflict.")
          END
        ELSE soFar.Or(tab.Expected(q.sub, tab.curSy))
        END;
        tab.CheckRes(q.sub, TRUE);
        q := q.down
      END
    | iter, opt:
      IF p.sub.typ = rslv THEN
        fs := tab.First(p.sub.next);
        fsNext := tab.Expected(p.next, tab.curSy);
        IF ~fs.Intersects(fsNext) THEN
          tab.ResErr(p.sub, "Misplaced resolver: no LL(1) conflict.")
        END
      END;
      tab.CheckRes(p.sub, TRUE)
    | rslv:
      IF ~rslvAllowed THEN tab.ResErr(p, "Misplaced resolver: no alternative.") END
    ELSE
    END;
    IF p.up THEN RETURN END;
    p := p.next;
    rslvAllowed := FALSE
  END
END CheckRes;

PROCEDURE (tab: Tab) CheckResolvers*;
  VAR i: LONGINT;
BEGIN
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    tab.curSy := tab.nonterminals.elem[i]; tab.CheckRes(tab.curSy.graph, FALSE)
  END
END CheckResolvers;

(* whether every nonterminal has a production *)
PROCEDURE (tab: Tab) NtsComplete* (): BOOLEAN;
  VAR i, j: LONGINT; sym: Symbol; p: Node; complete: BOOLEAN; s: ARRAY 256 OF CHAR;
BEGIN
  complete := TRUE;
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    sym := tab.nonterminals.elem[i];
    IF sym.graph = NIL THEN
      complete := FALSE;
      j := 0;  (* the first use of sym, if any: it has no declaration *)
      WHILE (j < tab.nodes.count) & ((tab.nodes.elem[j].typ # nt) OR (tab.nodes.elem[j].sym # sym)) DO INC(j) END;
      IF j < tab.nodes.count THEN
        p := tab.nodes.elem[j];
        s := "No production for "; Append(s, sym.name^);
        tab.errors.Error(p.line, p.col, p.beg, s)
      ELSE tab.SymErr(sym, "No production for ", sym.name^, "")
      END
    END
  END;
  RETURN complete
END NtsComplete;

PROCEDURE (tab: Tab) MarkReachedNts (p: Node);
BEGIN
  WHILE p # NIL DO
    IF (p.typ = nt) & ~tab.visited.Get(p.sym.n) THEN  (* a new nonterminal reached *)
      tab.visited.Set(p.sym.n, TRUE);
      tab.MarkReachedNts(p.sym.graph)
    ELSIF (p.typ = alt) OR (p.typ = iter) OR (p.typ = opt) THEN
      tab.MarkReachedNts(p.sub);
      IF p.typ = alt THEN tab.MarkReachedNts(p.down) END
    END;
    IF p.up THEN RETURN END;
    p := p.next
  END
END MarkReachedNts;

(* whether the start symbol reaches every nonterminal *)
PROCEDURE (tab: Tab) AllNtReached* (): BOOLEAN;
  VAR i: LONGINT; sym: Symbol; ok: BOOLEAN; s: ARRAY 256 OF CHAR;
BEGIN
  ok := TRUE;
  tab.visited := BitSet.New(tab.nonterminals.count);
  tab.visited.Set(tab.gramSy.n, TRUE);
  tab.MarkReachedNts(tab.gramSy.graph);
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    sym := tab.nonterminals.elem[i];
    IF ~tab.visited.Get(sym.n) THEN
      ok := FALSE; COPY(sym.name^, s); Append(s, " cannot be reached");
      tab.errors.Warning(sym.line, sym.col, sym.beg, s)
    END
  END;
  RETURN ok
END AllNtReached;

(* whether the graph from p derives terminals, given those marked that do *)
PROCEDURE IsTerm (p: Node; mark: BitSet.Set): BOOLEAN;
BEGIN
  WHILE p # NIL DO
    IF (p.typ = nt) & ~mark.Get(p.sym.n) THEN RETURN FALSE END;
    IF (p.typ = alt) & ~IsTerm(p.sub, mark) & ((p.down = NIL) OR ~IsTerm(p.down, mark)) THEN
      RETURN FALSE
    END;
    IF p.up THEN RETURN TRUE END;
    p := p.next
  END;
  RETURN TRUE
END IsTerm;

(* an edge in g to user from each nonterminal the graph from p uses;
   visited holds the nodes seen *)
PROCEDURE AddUses (p: Node; user: LONGINT; VAR g: NtGraph; visited: BitSet.Set);
BEGIN
  WHILE (p # NIL) & ~visited.Get(p.n) DO
    visited.Set(p.n, TRUE);
    IF p.typ = nt THEN AddEdge(g, p.sym.n, user)
    ELSIF (p.typ = opt) OR (p.typ = iter) THEN AddUses(p.sub, user, g, visited)
    ELSIF p.typ = alt THEN AddUses(p.sub, user, g, visited); AddUses(p.down, user, g, visited)
    END;
    p := p.next
  END
END AddUses;

(* whether every nonterminal derives a string of terminals. C#'s checks
   every nonterminal again until none is new; once one is found to, this
   checks again only those that use it, for the same answer (PLAN.md
   E19) *)
PROCEDURE (tab: Tab) AllNtToTerm* (): BOOLEAN;
  VAR i, n, k, v, w, sp: LONGINT; sym: Symbol; ok: BOOLEAN; mark, queued: BitSet.Set;
    g: NtGraph; stack: Ints;
BEGIN
  ok := TRUE; n := tab.nonterminals.count;
  mark := BitSet.New(n);  (* the nonterminals that derive terminals *)
  InitGraph(g, n);
  queued := BitSet.New(tab.nodes.count);
  FOR i := 0 TO n - 1 DO AddUses(tab.nonterminals.elem[i].graph, i, g, queued) END;
  NEW(stack, n + 1); sp := 0;  (* those to check, each once *)
  queued := BitSet.New(n);
  FOR i := n - 1 TO 0 BY -1 DO stack[sp] := i; INC(sp); queued.Set(i, TRUE) END;
  WHILE sp > 0 DO
    DEC(sp); v := stack[sp]; queued.Set(v, FALSE);
    IF ~mark.Get(v) & IsTerm(tab.nonterminals.elem[v].graph, mark) THEN
      mark.Set(v, TRUE);
      k := g.first[v];
      WHILE k >= 0 DO
        w := g.to[k];
        IF ~mark.Get(w) & ~queued.Get(w) THEN stack[sp] := w; INC(sp); queued.Set(w, TRUE) END;
        k := g.next[k]
      END
    END
  END;
  FOR i := 0 TO tab.nonterminals.count - 1 DO
    sym := tab.nonterminals.elem[i];
    IF ~mark.Get(sym.n) THEN
      ok := FALSE; tab.SymErr(sym, "", sym.name^, " cannot be derived to terminals")
    END
  END;
  RETURN ok
END AllNtToTerm;

(* the checks, which report to errors; then, if they pass, the resolver
   and LL(1) checks, which give warnings *)
PROCEDURE (tab: Tab) GrammarOk* (): BOOLEAN;
  VAR ok: BOOLEAN;
BEGIN
  ok := tab.NtsComplete() & tab.AllNtReached() & tab.NoCircularProductions() & tab.AllNtToTerm();
  IF ok THEN tab.CheckResolvers; tab.CheckLL1 END;
  RETURN ok
END GrammarOk;

(* ---------- Cross reference list ---------- *)

TYPE
  Lines = POINTER TO ARRAY OF LONGINT;
  XRefEntry = POINTER TO XRefEntryDesc;
  XRefEntryDesc = RECORD
    sym: Symbol;
    lines: Lines;  (* declared: -line; used: line *)
    n: LONGINT;
    next: XRefEntry  (* in the order of the names *)
  END;

PROCEDURE AddLine (e: XRefEntry; line: LONGINT);
  VAR new: Lines; i: LONGINT;
BEGIN
  IF e.n = LEN(e.lines^) THEN
    NEW(new, 2 * LEN(e.lines^));
    FOR i := 0 TO e.n - 1 DO new[i] := e.lines[i] END;
    e.lines := new
  END;
  e.lines[e.n] := line; INC(e.n)
END AddLine;

(* the symbols with the lines where they are declared and used, in the
   order of their names *)
PROCEDURE (tab: Tab) XRef*;
  VAR tEntries, ntEntries: POINTER TO ARRAY OF XRefEntry; list, e, prev, q: XRefEntry;
    i, col: LONGINT; p: Node;

  PROCEDURE Entry (sym: Symbol): XRefEntry;
    VAR e: XRefEntry;
  BEGIN
    IF sym.typ = nt THEN e := ntEntries[sym.n] ELSE e := tEntries[sym.n] END;
    IF e = NIL THEN
      NEW(e); e.sym := sym; NEW(e.lines, 8); e.n := 0; e.next := NIL;
      IF sym.typ = nt THEN ntEntries[sym.n] := e ELSE tEntries[sym.n] := e END;
      (* into list, by name *)
      prev := NIL; q := list;
      WHILE (q # NIL) & (q.sym.text^ < sym.text^) DO prev := q; q := q.next END;
      e.next := q;
      IF prev = NIL THEN list := e ELSE prev.next := e END
    END;
    RETURN e
  END Entry;

BEGIN
  NEW(tEntries, tab.terminals.count + 1); NEW(ntEntries, tab.nonterminals.count + 1);
  FOR i := 0 TO LEN(tEntries^) - 1 DO tEntries[i] := NIL END;
  FOR i := 0 TO LEN(ntEntries^) - 1 DO ntEntries[i] := NIL END;
  list := NIL;
  FOR i := 0 TO tab.nonterminals.count - 1 DO  (* the lines where they are declared *)
    e := Entry(tab.nonterminals.elem[i]); AddLine(e, -e.sym.line)
  END;
  FOR i := 0 TO tab.nodes.count - 1 DO  (* the lines where they are used *)
    p := tab.nodes.elem[i];
    IF (p.typ = t) OR (p.typ = wt) OR (p.typ = nt) THEN AddLine(Entry(p.sym), p.line) END
  END;
  BeginLine(tab.w, tab.trace); Texts.WriteLn(tab.w);
  Texts.WriteString(tab.w, "Cross reference list:"); Texts.WriteLn(tab.w);
  Texts.WriteString(tab.w, "--------------------"); Texts.WriteLn(tab.w); Texts.WriteLn(tab.w);
  e := list;
  WHILE e # NIL DO
    Spaces(tab.w, 2); WriteName(tab.w, e.sym.text^, 12);
    col := 14;
    FOR i := 0 TO e.n - 1 DO
      IF col + 5 > 80 THEN
        Texts.WriteLn(tab.w);
        col := 1; WHILE col <= 14 DO Texts.Write(tab.w, " "); INC(col) END
      END;
      Texts.WriteInt(tab.w, e.lines[i], 5); INC(col, 5)
    END;
    Texts.WriteLn(tab.w);
    e := e.next
  END;
  Texts.WriteLn(tab.w); Texts.WriteLn(tab.w); Flush(tab)
END XRef;

(* ---------- Options ---------- *)

(* the trace switches in the pragma s: digits, and letters for some *)
PROCEDURE (tab: Tab) SetDDT* (s: ARRAY OF CHAR);
  VAR i: LONGINT; ch: CHAR;
BEGIN
  i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO
    ch := CAP(s[i]); INC(i);
    IF (ch >= "0") & (ch <= "9") THEN tab.ddt[ORD(ch) - ORD("0")] := TRUE
    ELSE
      CASE ch OF
      | "A": tab.ddt[0] := TRUE  (* trace the automaton *)
      | "F": tab.ddt[1] := TRUE  (* list the first and follow sets *)
      | "G": tab.ddt[2] := TRUE  (* print the syntax graph *)
      | "I": tab.ddt[3] := TRUE  (* trace the computation of first sets *)
      | "J": tab.ddt[4] := TRUE  (* print the ANY and SYNC sets *)
      | "P": tab.ddt[8] := TRUE  (* print statistics *)
      | "S": tab.ddt[6] := TRUE  (* list the symbol table *)
      | "X": tab.ddt[7] := TRUE  (* list the cross reference table *)
      ELSE
      END
    END
  END
END SetDDT;

(* ---------- Frames and generated modules ---------- *)

(* path := where the file name is: in frameDir, if it is given, or else
   in the grammar's directory, as C#'s Generator looks (PLAN.md D7.4b),
   or else in lastFrameDir, if it is given (PLAN.md D9.6); FALSE if it
   is in none. The file is read into t. *)
PROCEDURE (tab: Tab) FindFrame (name: ARRAY OF CHAR; t: Texts.Text; VAR path: ARRAY OF CHAR): BOOLEAN;
  VAR ok: BOOLEAN;
BEGIN
  ok := FALSE;
  IF tab.frameDir # "" THEN CRF.Join(tab.frameDir, name, path); CRF.Open(t, path, ok) END;
  IF ~ok THEN CRF.Join(tab.srcDir, name, path); CRF.Open(t, path, ok) END;
  IF ~ok & (tab.lastFrameDir # "") THEN CRF.Join(tab.lastFrameDir, name, path); CRF.Open(t, path, ok) END;
  RETURN ok
END FindFrame;

PROCEDURE Dot (dir: ARRAY OF CHAR; VAR msg: ARRAY OF CHAR);
BEGIN
  IF dir = "" THEN Append(msg, ".") ELSE Append(msg, dir) END
END Dot;

(* the next character of f: 0X at its end *)
PROCEDURE (f: Frame) Read* (VAR ch: CHAR);
BEGIN
  Texts.Read(f.r, ch); IF f.r.eot THEN ch := 0X END
END Read;

(* copy f to w up to stop, which is not copied, or to its end if stop is
   ""; nothing if gen is FALSE (C#'s SkipFramePart). If stop is not
   there, an error: the frame is incomplete or corrupt (PLAN.md D7.4c),
   and nothing more is copied from it. *)
PROCEDURE (tab: Tab) CopyFramePart* (f: Frame; VAR w: Texts.Writer; stop: ARRAY OF CHAR; gen: BOOLEAN);
  VAR ch: CHAR; i, j, high: LONGINT; msg: ARRAY 4 * CRF.pathLength OF CHAR;
BEGIN
  IF ~f.ok THEN RETURN END;
  high := 0; WHILE (high < LEN(stop)) & (stop[high] # 0X) DO INC(high) END;
  DEC(high);
  f.Read(ch);
  WHILE ch # 0X DO
    IF (high >= 0) & (ch = stop[0]) THEN  (* check if stop is here *)
      i := 0;
      REPEAT
        IF i = high THEN RETURN END;  (* stop[0..i] found *)
        f.Read(ch); INC(i)
      UNTIL ch # stop[i];
      (* stop[0..i-1] found, then ch *)
      IF gen THEN j := 0; WHILE j < i DO Texts.Write(w, stop[j]); INC(j) END END
    ELSE
      IF gen THEN Texts.Write(w, ch) END;
      f.Read(ch)
    END
  END;
  IF high >= 0 THEN
    msg := "incomplete or corrupt frame file "; Append(msg, f.path);
    Append(msg, ": "); Append(msg, stop); Append(msg, " not found");
    tab.errors.Error(0, 0, -1, msg);
    f.ok := FALSE
  END
END CopyFramePart;

(* the frame name, found by FindFrame, read past the line of its
   "-->begin" (PLAN.md D7.4c); NIL,
   with an error, if it is not found *)
PROCEDURE (tab: Tab) OpenFrame* (name: ARRAY OF CHAR): Frame;
  VAR f: Frame; t: Texts.Text; w: Texts.Writer; ch: CHAR;
    msg: ARRAY 4 * CRF.pathLength OF CHAR;
BEGIN
  NEW(f); NEW(t);
  IF ~tab.FindFrame(name, t, f.path) THEN
    msg := "frame file "; Append(msg, name); Append(msg, " not found in ");
    IF (tab.frameDir # "") & (tab.frameDir # tab.srcDir) THEN
      Dot(tab.frameDir, msg);
      IF tab.lastFrameDir # "" THEN Append(msg, ", ") ELSE Append(msg, " or ") END
    END;
    Dot(tab.srcDir, msg);
    IF tab.lastFrameDir # "" THEN Append(msg, " or "); Append(msg, tab.lastFrameDir) END;
    IF tab.frameDir = "" THEN Append(msg, "; give the frame files' directory with -frames") END;
    tab.errors.Error(0, 0, -1, msg);
    RETURN NIL
  END;
  Texts.OpenReader(f.r, t, 0); f.ok := TRUE;
  Texts.OpenWriter(w);
  tab.CopyFramePart(f, w, "-->begin", FALSE);
  IF f.ok THEN REPEAT f.Read(ch) UNTIL (ch = 0DX) OR (ch = 0X) END;  (* and the rest of its line *)
  RETURN f
END OpenFrame;

(* copy Copyright.frame, found by FindFrame, to w, all of it; nothing if
   there is none (PLAN.md D7.4a) *)
PROCEDURE (tab: Tab) CopyCopyright* (VAR w: Texts.Writer);
  VAR f: Frame; t: Texts.Text;
BEGIN
  NEW(f); NEW(t);
  IF tab.FindFrame("Copyright.frame", t, f.path) THEN
    Texts.OpenReader(f.r, t, 0); f.ok := TRUE;
    tab.CopyFramePart(f, w, "", TRUE)
  END
END CopyCopyright;

(* the names of the generated modules: prefixScanner and prefixParser
   with -module or $module=prefix, else the grammar's name followed by
   S and P (PLAN.md D7.5) *)
PROCEDURE (tab: Tab) ModuleNames* (VAR scanner, parser: ARRAY OF CHAR);
BEGIN
  IF tab.moduleName # "" THEN
    COPY(tab.moduleName, scanner); Append(scanner, "Scanner");
    COPY(tab.moduleName, parser); Append(parser, "Parser")
  ELSE
    COPY(tab.gramSy.name^, scanner); Append(scanner, "S");
    COPY(tab.gramSy.name^, parser); Append(parser, "P")
  END
END ModuleNames;

(* the name of the trace file: prefixTrace.txt with -module or
   $module=prefix, else the grammar's name followed by Trace.txt, or
   trace.txt if the grammar has none yet (PLAN.md D7.6) *)
PROCEDURE (tab: Tab) TraceName* (VAR name: ARRAY OF CHAR);
BEGIN
  IF tab.moduleName # "" THEN COPY(tab.moduleName, name); Append(name, "Trace.txt")
  ELSIF tab.gramSy # NIL THEN COPY(tab.gramSy.name^, name); Append(name, "Trace.txt")
  ELSE COPY("trace.txt", name)
  END
END TraceName;

(* write the traces, if there are any, to TraceName in outDir, and say
   so on Oberon.Log; an error if it cannot be written (PLAN.md D7.6) *)
PROCEDURE (tab: Tab) WriteTrace*;
  VAR name: ARRAY CRF.pathLength OF CHAR; ok: BOOLEAN;
    path, msg: ARRAY 2 * CRF.pathLength OF CHAR;
BEGIN
  IF tab.trace.len > 0 THEN
    tab.TraceName(name); CRF.Join(tab.outDir, name, path);
    CRF.Store(tab.trace, path, ok);
    IF ok THEN
      BeginLine(tab.w, Oberon.Log);
      Texts.WriteString(tab.w, "trace output is in "); Texts.WriteString(tab.w, path);
      Texts.WriteLn(tab.w); Texts.Append(Oberon.Log, tab.w.buf)
    ELSE msg := "cannot write "; Append(msg, path); tab.errors.Error(0, 0, -1, msg)
    END
  END
END WriteTrace;

(* keep t, to be written as the module name in outDir by WriteOutputs *)
PROCEDURE (tab: Tab) StoreOutput* (t: Texts.Text; name: ARRAY OF CHAR);
  VAR o: Output;
BEGIN
  NEW(o); o.next := NIL; o.t := t; CRF.Join(tab.outDir, name, o.path);
  IF tab.outputs = NIL THEN tab.outputs := o ELSE tab.lastOutput.next := o END;
  tab.lastOutput := o
END StoreOutput;

(* write the modules StoreOutput kept, and forget them, each module that
   was there before kept as name.old (C#'s OpenGen); an error for each
   that cannot be written *)
PROCEDURE (tab: Tab) WriteOutputs*;
  VAR o: Output; ok: BOOLEAN; msg: ARRAY 2 * CRF.pathLength OF CHAR;
BEGIN
  o := tab.outputs;
  WHILE o # NIL DO
    CRF.KeepOld(o.path);  (* PLAN.md D7.4d *)
    CRF.Store(o.t, o.path, ok);
    IF ~ok THEN msg := "cannot write "; Append(msg, o.path); tab.errors.Error(0, 0, -1, msg) END;
    o := o.next
  END;
  tab.outputs := NIL; tab.lastOutput := NIL
END WriteOutputs;

(* a new table that reports to errors and traces to Oberon.Log; it holds
   the symbol EOF and node 0 *)
PROCEDURE New* (errors: CocoS.Errors): Tab;
  VAR tab: Tab; i: INTEGER; j: LONGINT;
BEGIN
  NEW(tab); tab.errors := errors; NEW(tab.trace); Texts.Open(tab.trace, "");
  tab.srcName := ""; tab.srcDir := ""; tab.frameDir := ""; tab.lastFrameDir := ""; tab.outDir := "";
  tab.outputs := NIL; tab.lastOutput := NIL;
  tab.ignored := CharSet.New();
  tab.terminals := NewSymbolList(); tab.pragmas := NewSymbolList();
  tab.nonterminals := NewSymbolList(); tab.nodes := NewNodeList();
  tab.classes := NewClassList();
  tab.literals := NIL; tab.lastLiteral := NIL; tab.dummyName := ORD("A");
  FOR j := 0 TO hashSize - 1 DO
    tab.tHash[j] := NIL; tab.ntHash[j] := NIL; tab.litHash[j] := NIL
  END;
  Texts.OpenWriter(tab.w);
  FOR i := 0 TO LEN(tab.ddt) - 1 DO tab.ddt[i] := FALSE END;
  tab.checkEOF := TRUE; tab.lines := FALSE; tab.firstOf := NIL; tab.moduleName := ""; tab.moduleArg := FALSE;
  tab.input := bytesInput; tab.inputArg := FALSE;
  tab.eofSy := tab.NewSym(t, "EOF", 0);
  tab.dummyNode := tab.NewNode(eps, NIL, 0);
  RETURN tab
END New;

END Tab.
