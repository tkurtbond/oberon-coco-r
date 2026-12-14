(* Tab: the symbol table, the graph of the productions, and the checks
   on the grammar, as in Coco/R for C# (Tab.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   PLAN.md D4.1: a stand-in. The symbol, node and character class
   tables are real (D4.2: growable arrays, in place of C#'s ArrayLists),
   so that Coco.ATG's actions find what they declared; the graph
   operations, the set computations and the checks do nothing yet. D4.3
   fills them in. *)
MODULE Tab;

IMPORT CocoS, CharSet;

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

TYPE
	String* = CocoS.String;

	(* where an attribute list or an action is in the grammar *)
	Position* = POINTER TO PositionDesc;
	PositionDesc* = RECORD
		beg*: LONGINT;  (* byte position of its first character *)
		end*: LONGINT;  (* byte position after its last character *)
		col*: LONGINT;  (* column of its first character, from 1 *)
		line*: LONGINT  (* line of its first character *)
	END;

	Node* = POINTER TO NodeDesc;

	Symbol* = POINTER TO SymbolDesc;
	SymbolDesc* = RECORD
		n*: INTEGER;  (* number, in the order of the symbols' kind *)
		typ*: INTEGER;  (* t, nt or pr *)
		name*: String;
		graph*: Node;  (* nt: the production's graph *)
		tokenKind*: INTEGER;  (* t: fixedToken, classToken, ... *)
		line*: LONGINT;  (* where the symbol is declared *)
		attrPos*: Position;  (* nt: its formal attributes, or NIL *)
		semPos*: Position  (* pr: its action; nt: its local declarations *)
	END;

	NodeDesc* = RECORD
		n*: INTEGER;  (* number *)
		typ*: INTEGER;  (* t, nt, wt, chr, clas, any, eps, sem, sync, alt, iter, opt, rslv *)
		next*: Node;  (* the next node in the sequence *)
		down*: Node;  (* alt: the next alternative *)
		sub*: Node;  (* alt, iter, opt: the first node of the body *)
		up*: BOOLEAN;  (* next leads up from a body *)
		sym*: Symbol;  (* t, nt, wt: the symbol *)
		val*: LONGINT;  (* chr: the character; clas: the class number *)
		code*: INTEGER;  (* chr, clas: normalTrans or contextTrans *)
		set*: CharSet.Set;  (* any, sync: the symbols it stands for *)
		pos*: Position;  (* nt, t, wt: actual attributes; sem, rslv: the text *)
		line*: LONGINT  (* where the node is in the grammar *)
	END;

	(* the start and end of a piece of graph *)
	Graph* = POINTER TO GraphDesc;
	GraphDesc* = RECORD
		l*: Node;  (* left end *)
		r*: Node  (* right end *)
	END;

	CharClass* = POINTER TO CharClassDesc;
	CharClassDesc* = RECORD
		n*: INTEGER;  (* number *)
		name*: String;
		set*: CharSet.Set
	END;

	(* growable arrays, as C#'s ArrayLists: Get(i) is element i, 0 .. count-1 *)
	Symbols = POINTER TO ARRAY OF Symbol;
	SymbolList* = POINTER TO SymbolListDesc;
	SymbolListDesc* = RECORD
		count-: INTEGER;
		elem: Symbols
	END;

	Nodes = POINTER TO ARRAY OF Node;
	NodeList* = POINTER TO NodeListDesc;
	NodeListDesc* = RECORD
		count-: INTEGER;
		elem: Nodes
	END;

	CharClasses = POINTER TO ARRAY OF CharClass;
	ClassList* = POINTER TO ClassListDesc;
	ClassListDesc* = RECORD
		count-: INTEGER;
		elem: CharClasses
	END;

	Tab* = POINTER TO TabDesc;
	TabDesc* = RECORD
		errors*: CocoS.Errors;  (* where the checks report *)
		semDeclPos*: Position;  (* the grammar's declarations, after COMPILER name *)
		ignored*: CharSet.Set;  (* the characters the scanner skips *)
		ddt*: ARRAY 10 OF BOOLEAN;  (* trace switches, $0 to $9 *)
		gramSy*: Symbol;  (* the start symbol *)
		eofSy*: Symbol;
		noSym*: Symbol;  (* stands for a symbol that is not one *)
		terminals-: SymbolList;  (* terminal n is terminals.Get(n) *)
		pragmas-: SymbolList;
		nonterminals-: SymbolList;  (* nonterminal n is nonterminals.Get(n) *)
		nodes-: NodeList;  (* node n is nodes.Get(n) *)
		classes-: ClassList  (* class n is classes.Get(n) *)
	END;

(* ---------- Lists ---------- *)

PROCEDURE NewSymbolList* (): SymbolList;
	VAR l: SymbolList;
BEGIN
	NEW(l); l.count := 0; NEW(l.elem, initialSize); RETURN l
END NewSymbolList;

(* append sym to l *)
PROCEDURE (l: SymbolList) Add* (sym: Symbol);
	VAR new: Symbols; i: INTEGER;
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
	VAR new: Nodes; i: INTEGER;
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
	VAR new: CharClasses; i: INTEGER;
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

(* ---------- Symbols ---------- *)

(* a new symbol of type typ (t, nt or pr) *)
PROCEDURE (tab: Tab) NewSym* (typ: INTEGER; name: ARRAY OF CHAR; line: LONGINT): Symbol;
	VAR sym: Symbol;
BEGIN
	NEW(sym); sym.typ := typ; sym.name := CocoS.NewString(name); sym.line := line;
	CASE typ OF
	| t: sym.n := tab.terminals.count; tab.terminals.Add(sym)
	| pr: tab.pragmas.Add(sym)  (* numbered by RenumberPragmas *)
	| nt: sym.n := tab.nonterminals.count; tab.nonterminals.Add(sym)
	END;
	RETURN sym
END NewSym;

(* the terminal or nonterminal called name, or NIL *)
PROCEDURE (tab: Tab) FindSym* (name: ARRAY OF CHAR): Symbol;
	VAR i: INTEGER;
BEGIN
	FOR i := 0 TO tab.terminals.count - 1 DO
		IF tab.terminals.elem[i].name^ = name THEN RETURN tab.terminals.elem[i] END
	END;
	FOR i := 0 TO tab.nonterminals.count - 1 DO
		IF tab.nonterminals.elem[i].name^ = name THEN RETURN tab.nonterminals.elem[i] END
	END;
	RETURN NIL
END FindSym;

(* the token declared as the literal s, or NIL (C# tab.literals[s]) *)
PROCEDURE (tab: Tab) FindLiteral* (s: ARRAY OF CHAR): Symbol;
BEGIN RETURN NIL  (* D4.3 *)
END FindLiteral;

(* record that the literal s is the token sym (C# tab.literals[s] = sym) *)
PROCEDURE (tab: Tab) NewLiteral* (s: ARRAY OF CHAR; sym: Symbol);
BEGIN  (* D4.3 *)
END NewLiteral;

(* give the pragmas numbers after the terminals' *)
PROCEDURE (tab: Tab) RenumberPragmas*;
BEGIN  (* D4.3 *)
END RenumberPragmas;

PROCEDURE (tab: Tab) PrintSymbolTable*;
BEGIN  (* D4.3 *)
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

(* make g the first alternative of a new alt node *)
PROCEDURE (tab: Tab) MakeFirstAlt* (g: Graph);
BEGIN  (* D4.3 *)
END MakeFirstAlt;

(* add g2 to g as one more alternative *)
PROCEDURE (tab: Tab) MakeAlternative* (g, g2: Graph);
BEGIN  (* D4.3 *)
END MakeAlternative;

(* append g2 to g *)
PROCEDURE (tab: Tab) MakeSequence* (g, g2: Graph);
BEGIN  (* D4.3 *)
END MakeSequence;

(* make g the body of an iteration *)
PROCEDURE (tab: Tab) MakeIteration* (g: Graph);
BEGIN  (* D4.3 *)
END MakeIteration;

(* make g the body of an option *)
PROCEDURE (tab: Tab) MakeOption* (g: Graph);
BEGIN  (* D4.3 *)
END MakeOption;

(* end g's open ends *)
PROCEDURE (tab: Tab) Finish* (g: Graph);
BEGIN  (* D4.3 *)
END Finish;

(* the graph of chr nodes for the string s, quotes included *)
PROCEDURE (tab: Tab) StrToGraph* (s: ARRAY OF CHAR): Graph;
BEGIN
	RETURN NewGraph(tab.NewNode(eps, NIL, 0))  (* D4.3 *)
END StrToGraph;

(* mark the transitions in the graph from n as context transitions *)
PROCEDURE (tab: Tab) SetContextTrans* (n: Node);
BEGIN  (* D4.3 *)
END SetContextTrans;

(* drop the nodes of the token declarations, which the DFA holds now *)
PROCEDURE (tab: Tab) DeleteNodes*;
BEGIN
	tab.nodes := NewNodeList()  (* D4.3 keeps a dummy node 0 *)
END DeleteNodes;

PROCEDURE (tab: Tab) PrintNodes*;
BEGIN  (* D4.3 *)
END PrintNodes;

(* ---------- Character classes ---------- *)

PROCEDURE (tab: Tab) NewCharClass* (name: ARRAY OF CHAR; s: CharSet.Set): CharClass;
	VAR c: CharClass;
BEGIN
	NEW(c); c.name := CocoS.NewString(name); c.set := s;
	c.n := tab.classes.count; tab.classes.Add(c);
	RETURN c
END NewCharClass;

PROCEDURE (tab: Tab) FindCharClass* (name: ARRAY OF CHAR): CharClass;
	VAR i: INTEGER;
BEGIN
	FOR i := 0 TO tab.classes.count - 1 DO
		IF tab.classes.elem[i].name^ = name THEN RETURN tab.classes.elem[i] END
	END;
	RETURN NIL
END FindCharClass;

(* ---------- Sets and checks ---------- *)

(* give the ANY nodes their sets *)
PROCEDURE (tab: Tab) SetupAnys*;
BEGIN  (* D4.3 *)
END SetupAnys;

(* the first, follow, ANY and SYNC sets *)
PROCEDURE (tab: Tab) CompSymbolSets*;
BEGIN  (* D4.3 *)
END CompSymbolSets;

PROCEDURE (tab: Tab) XRef*;
BEGIN  (* D4.3 *)
END XRef;

(* the grammar checks; FALSE in the stand-in, which makes none *)
PROCEDURE (tab: Tab) GrammarOk* (): BOOLEAN;
BEGIN RETURN FALSE  (* D4.3 *)
END GrammarOk;

(* ---------- Options ---------- *)

(* the trace switches in the pragma s, "$" and digits *)
PROCEDURE (tab: Tab) SetDDT* (s: ARRAY OF CHAR);
	VAR i: INTEGER; ch: CHAR;
BEGIN
	i := 1;
	WHILE (i < LEN(s)) & (s[i] # 0X) DO
		ch := s[i]; INC(i);
		IF (ch >= "0") & (ch <= "9") THEN tab.ddt[ORD(ch) - ORD("0")] := TRUE END
	END
END SetDDT;

(* a new table that reports to errors; it holds the symbol EOF *)
PROCEDURE New* (errors: CocoS.Errors): Tab;
	VAR tab: Tab; i: INTEGER;
BEGIN
	NEW(tab); tab.errors := errors; tab.ignored := CharSet.New();
	tab.terminals := NewSymbolList(); tab.pragmas := NewSymbolList();
	tab.nonterminals := NewSymbolList(); tab.nodes := NewNodeList();
	tab.classes := NewClassList();
	i := 0; WHILE i < LEN(tab.ddt) DO tab.ddt[i] := FALSE; INC(i) END;
	tab.eofSy := tab.NewSym(t, "EOF", 0);
	RETURN tab
END New;

END Tab.
