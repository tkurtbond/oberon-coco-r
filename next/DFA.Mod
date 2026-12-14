(* DFA: the scanner's automaton and the scanner generator, as in Coco/R
   for C# (DFA.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   PLAN.md D4.1: a stand-in, whose operations do nothing yet. D4.4 fills
   them in. *)
MODULE DFA;

IMPORT CocoS, Tab;

TYPE
	DFA* = POINTER TO DFADesc;
	DFADesc* = RECORD
		tab*: Tab.Tab;
		errors*: CocoS.Errors;
		ignoreCase*: BOOLEAN;  (* IGNORE CASE: the scanner maps letters to lower case *)
		hasCtxMoves*: BOOLEAN  (* some token has a CONTEXT clause *)
	END;

(* add the token sym, whose graph begins with n, to the automaton *)
PROCEDURE (dfa: DFA) ConvertToStates* (n: Tab.Node; sym: Tab.Symbol);
BEGIN  (* D4.4 *)
END ConvertToStates;

(* make the literal s, quotes included, the token sym: as a path of its
   own in the automaton, or as a literal of the token class it matches *)
PROCEDURE (dfa: DFA) MatchLiteral* (s: ARRAY OF CHAR; sym: Tab.Symbol);
BEGIN  (* D4.4 *)
END MatchLiteral;

(* a comment from the graph from to the graph to *)
PROCEDURE (dfa: DFA) NewComment* (from, to: Tab.Node; nested: BOOLEAN);
BEGIN  (* D4.4 *)
END NewComment;

PROCEDURE (dfa: DFA) MakeDeterministic*;
BEGIN  (* D4.4 *)
END MakeDeterministic;

PROCEDURE (dfa: DFA) PrintStates*;
BEGIN  (* D4.4 *)
END PrintStates;

(* the scanner, from the frame Scanner.FRM *)
PROCEDURE (dfa: DFA) WriteScanner*;
BEGIN  (* D4.4 *)
END WriteScanner;

PROCEDURE New* (tab: Tab.Tab; errors: CocoS.Errors): DFA;
	VAR dfa: DFA;
BEGIN
	NEW(dfa); dfa.tab := tab; dfa.errors := errors;
	dfa.ignoreCase := FALSE; dfa.hasCtxMoves := FALSE;
	RETURN dfa
END New;

END DFA.
