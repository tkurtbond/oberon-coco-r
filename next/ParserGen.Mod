(* ParserGen: the parser generator, as in Coco/R for C# (ParserGen.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   PLAN.md D4.1: a stand-in, whose generators do nothing yet. D4.5 fills
   them in. *)
MODULE ParserGen;

IMPORT CocoS, Tab, DFA;

TYPE
	ParserGen* = POINTER TO ParserGenDesc;
	ParserGenDesc* = RECORD
		tab*: Tab.Tab;
		dfa*: DFA.DFA;
		errors*: CocoS.Errors;
		src*: CocoS.Buffer;  (* the grammar, which the actions are copied from *)
		importPos*: Tab.Position;  (* the grammar's IMPORT list, or NIL *)
		globalPos*: Tab.Position;  (* its GLOBAL declarations, or NIL *)
		fieldsPos*: Tab.Position  (* its FIELDS, or NIL *)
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

(* the parser, from the frame Parser.FRM *)
PROCEDURE (pgen: ParserGen) WriteParser*;
BEGIN  (* D4.5 *)
END WriteParser;

PROCEDURE (pgen: ParserGen) WriteStatistics*;
BEGIN  (* D4.5 *)
END WriteStatistics;

PROCEDURE New* (tab: Tab.Tab; dfa: DFA.DFA; src: CocoS.Buffer; errors: CocoS.Errors): ParserGen;
	VAR pgen: ParserGen;
BEGIN
	NEW(pgen); pgen.tab := tab; pgen.dfa := dfa; pgen.src := src; pgen.errors := errors;
	RETURN pgen
END New;

END ParserGen.
