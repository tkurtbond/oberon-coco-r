(* DFA: the scanner's automaton and the scanner generator, as in Coco/R
   for C# (DFA.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   PLAN.md D4.4. Where this differs from DFA.cs:
   - The scanner is Oberon, written from the frame Scanner.FRM in the
     way V2.2's CRA writes it: a CASE on the state in a LOOP, the
     comments as methods of the Scanner, and the literals in a CASE on
     their first character.
   - A scanner reads bytes, as V2.2's did, or code points (PLAN.md D8,
     $input): one that reads bytes leaves out the characters above
     0FFX, so a transition on those alone is dropped; one that reads
     code points starts them through an ELSIF chain after the start
     table, and keeps t.val in UTF-8, so CheckLiteral compares UTF-8
     and a context counts bytes.
   - DFA cannot reach the parser, so the errors C# reports with
     parser.SemErr go to errors.Error, at the token, node or comment
     they are about; the one in GetTargetStates, which C# reports with
     no position, is at the later of the two tokens.
   - MakeDeterministic forgets the melted states of an earlier run, as
     their sets are in state numbers that DeleteRedundantStates has
     since changed.
   - With IGNORECASE a byte scanner lowers only A .. Z, as Coco.ATG
     does in sets and literals; one that reads code points lowers with
     Unicode.ToLower, as C# lowers with char.ToLower.
     CheckLiteral compares a lowered copy of the token, in an array as
     long as the longest literal, where C# lowers t.val (PLAN.md D5.2a).
   - Traces go to tab.trace, as Tab's do. *)
MODULE DFA;

IMPORT Texts, CocoS, Tab, CharSet, BitSet, CRF, Utf8;

CONST
  maxByte = 0FFH;  (* the largest character a byte scanner reads, and the end of the start table *)

TYPE
  State = POINTER TO StateDesc;
  Action = POINTER TO ActionDesc;
  Target = POINTER TO TargetDesc;

  (* a state of the automaton *)
  StateDesc = RECORD (Tab.StateDesc)
    nr: LONGINT;  (* state number *)
    firstAction: Action;  (* the transitions out of it, classes first *)
    endOf: Tab.Symbol;  (* the token it recognizes if it is final, or NIL *)
    ctx: BOOLEAN;  (* it is reached by a context transition *)
    next: State
  END;

  (* a transition, on a character or a class *)
  ActionDesc = RECORD
    typ: INTEGER;  (* Tab.chr or Tab.clas *)
    sym: LONGINT;  (* the character, or the class number *)
    tc: INTEGER;  (* Tab.normalTrans or Tab.contextTrans *)
    target: Target;  (* the states it leads to, by number *)
    next: Action
  END;

  TargetDesc = RECORD
    state: State;
    next: Target
  END;

  (* a state made of several *)
  Melted = POINTER TO MeltedDesc;
  MeltedDesc = RECORD
    set: BitSet.Set;  (* the numbers of the states melted *)
    state: State;  (* the new state *)
    next: Melted
  END;

  (* a comment's delimiters, of 1 or 2 characters *)
  Comment = POINTER TO CommentDesc;
  CommentDesc = RECORD
    start, stop: ARRAY 3 OF LONGINT;  (* the characters, ending in -1 *)
    nested: BOOLEAN;
    next: Comment
  END;

  DFA* = POINTER TO DFADesc;
  DFADesc* = RECORD
    tab*: Tab.Tab;
    errors*: CocoS.Errors;
    ignoreCase*: BOOLEAN;  (* IGNORECASE: the scanner maps A .. Z to lower case *)
    hasCtxMoves*: BOOLEAN;  (* some token has a CONTEXT clause *)
    maxStates: LONGINT;
    lastStateNr: LONGINT;  (* the highest state number *)
    firstState: State;
    lastState: State;  (* the last state made *)
    lastSimState: LONGINT;  (* the last state that is not melted *)
    curSy: Tab.Symbol;  (* the token being added (ConvertToStates) *)
    dirtyDFA: BOOLEAN;  (* MatchLiteral may have made it nondeterministic *)
    firstMelted: Melted;
    firstComment: Comment;
    out: Texts.Writer;  (* the scanner *)
    fram: Tab.Frame;  (* the frame *)
    w: Texts.Writer  (* traces *)
  END;

(* ---------- States and actions ---------- *)

(* add act to state's actions, after those of its type or smaller: the
   classes come first *)
PROCEDURE (state: State) AddAction (act: Action);
  VAR lasta, a: Action;
BEGIN
  lasta := NIL; a := state.firstAction;
  WHILE (a # NIL) & (act.typ >= a.typ) DO lasta := a; a := a.next END;
  act.next := a;
  IF a = state.firstAction THEN state.firstAction := act ELSE lasta.next := act END
END AddAction;

PROCEDURE (state: State) DetachAction (act: Action);
  VAR lasta, a: Action;
BEGIN
  lasta := NIL; a := state.firstAction;
  WHILE (a # NIL) & (a # act) DO lasta := a; a := a.next END;
  IF a # NIL THEN
    IF a = state.firstAction THEN state.firstAction := a.next ELSE lasta.next := a.next END
  END
END DetachAction;

PROCEDURE NewAction (typ: INTEGER; sym: LONGINT; tc: INTEGER): Action;
  VAR a: Action;
BEGIN
  NEW(a); a.typ := typ; a.sym := sym; a.tc := tc; a.target := NIL; a.next := NIL;
  RETURN a
END NewAction;

PROCEDURE NewTarget (s: State): Target;
  VAR t: Target;
BEGIN
  NEW(t); t.state := s; t.next := NIL; RETURN t
END NewTarget;

(* add t to a's targets, which are in order of state number, once *)
PROCEDURE (a: Action) AddTarget (t: Target);
  VAR last, p: Target;
BEGIN
  last := NIL; p := a.target;
  WHILE (p # NIL) & (t.state.nr >= p.state.nr) DO
    IF t.state = p.state THEN RETURN END;
    last := p; p := p.next
  END;
  t.next := p;
  IF p = a.target THEN a.target := t ELSE last.next := t END
END AddTarget;

(* add copies of b's targets to a's *)
PROCEDURE (a: Action) AddTargets (b: Action);
  VAR p: Target;
BEGIN
  p := b.target;
  WHILE p # NIL DO a.AddTarget(NewTarget(p.state)); p := p.next END;
  IF b.tc = Tab.contextTrans THEN a.tc := Tab.contextTrans END
END AddTargets;

(* the characters a is taken on, a new set *)
PROCEDURE (a: Action) Symbols (tab: Tab.Tab): CharSet.Set;
  VAR s: CharSet.Set;
BEGIN
  IF a.typ = Tab.clas THEN s := tab.CharClassSet(a.sym); s := s.Clone()
  ELSE s := CharSet.New(); s.Set(a.sym)
  END;
  RETURN s
END Symbols;

(* make a's characters s: a character, or a class, new if need be *)
PROCEDURE (a: Action) ShiftWith (s: CharSet.Set; tab: Tab.Tab);
  VAR c: Tab.CharClass;
BEGIN
  IF s.Elements() = 1 THEN a.typ := Tab.chr; a.sym := s.First()
  ELSE
    c := tab.FindCharClassSet(s);
    IF c = NIL THEN c := tab.NewCharClass("#", s) END;  (* class with a made-up name *)
    a.typ := Tab.clas; a.sym := c.n
  END
END ShiftWith;

(* copy s's actions to state *)
PROCEDURE (state: State) MeltWith (s: State);
  VAR action, a: Action;
BEGIN
  action := s.firstAction;
  WHILE action # NIL DO
    a := NewAction(action.typ, action.sym, action.tc);
    a.AddTargets(action);
    state.AddAction(a);
    action := action.next
  END
END MeltWith;

(* ---------- Errors ---------- *)

PROCEDURE (dfa: DFA) SymErr (sym: Tab.Symbol; msg: ARRAY OF CHAR);
BEGIN dfa.errors.Error(sym.line, sym.col, sym.beg, msg)
END SymErr;

PROCEDURE (dfa: DFA) NodeErr (n: Tab.Node; msg: ARRAY OF CHAR);
BEGIN dfa.errors.Error(n.line, n.col, n.beg, msg)
END NodeErr;

(* append s to d, cut to fit *)
PROCEDURE Append (VAR d: ARRAY OF CHAR; s: ARRAY OF CHAR);
  VAR i, j: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(d)) & (d[i] # 0X) DO INC(i) END;
  j := 0;
  WHILE (i < LEN(d) - 1) & (j < LEN(s)) & (s[j] # 0X) DO d[i] := s[j]; INC(i); INC(j) END;
  IF i < LEN(d) THEN d[i] := 0X END
END Append;

(* "<a>tokens X and Y cannot be distinguished", at sym *)
PROCEDURE (dfa: DFA) Indistinct (a: ARRAY OF CHAR; x, y, sym: Tab.Symbol);
  VAR msg: ARRAY 256 OF CHAR;
BEGIN
  COPY(a, msg); Append(msg, "okens "); Append(msg, x.text^); Append(msg, " and ");
  Append(msg, y.text^); Append(msg, " cannot be distinguished");
  dfa.SymErr(sym, msg)
END Indistinct;

(* ---------- Building the automaton ---------- *)

PROCEDURE (dfa: DFA) NewState (): State;
  VAR s: State;
BEGIN
  NEW(s); INC(dfa.lastStateNr); s.nr := dfa.lastStateNr;
  s.firstAction := NIL; s.endOf := NIL; s.ctx := FALSE; s.next := NIL;
  IF dfa.firstState = NIL THEN dfa.firstState := s ELSE dfa.lastState.next := s END;
  dfa.lastState := s;
  RETURN s
END NewState;

PROCEDURE (dfa: DFA) NewTransition (from, to: State; typ: INTEGER; sym: LONGINT; tc: INTEGER);
  VAR a: Action;
BEGIN
  a := NewAction(typ, sym, tc); a.target := NewTarget(to);
  from.AddAction(a);
  IF typ = Tab.clas THEN dfa.curSy.tokenKind := Tab.classToken END
END NewTransition;

(* make one action of the actions of a state that lead to the same state *)
PROCEDURE (dfa: DFA) CombineShifts;
  VAR state: State; a, b, c: Action; seta, setb: CharSet.Set;
BEGIN
  state := dfa.firstState;
  WHILE state # NIL DO
    a := state.firstAction;
    WHILE a # NIL DO
      b := a.next;
      WHILE b # NIL DO
        IF (a.target.state = b.target.state) & (a.tc = b.tc) THEN
          seta := a.Symbols(dfa.tab); setb := b.Symbols(dfa.tab);
          seta.Or(setb);
          a.ShiftWith(seta, dfa.tab);
          c := b; b := b.next; state.DetachAction(c)
        ELSE b := b.next
        END
      END;
      a := a.next
    END;
    state := state.next
  END
END CombineShifts;

PROCEDURE FindUsedStates (state: State; used: BitSet.Set);
  VAR a: Action;
BEGIN
  IF used.Get(state.nr) THEN RETURN END;
  used.Set(state.nr, TRUE);
  a := state.firstAction;
  WHILE a # NIL DO FindUsedStates(a.target.state, used); a := a.next END
END FindUsedStates;

(* take out the states that cannot be reached, make one of equal final
   states, and number the rest again *)
PROCEDURE (dfa: DFA) DeleteRedundantStates;
  TYPE
    (* the first final state with no actions for a token *)
    Final = POINTER TO RECORD state: State; next: Final END;
  VAR newState: POINTER TO ARRAY OF State; used: BitSet.Set;
    s1, state: State; a: Action;
    finals: POINTER TO ARRAY OF Final; f: Final; h: LONGINT;
BEGIN
  NEW(newState, dfa.lastStateNr + 1);
  used := BitSet.New(dfa.lastStateNr + 1);
  FindUsedStates(dfa.firstState, used);
  (* make one of equal final states: each one with no actions becomes the
     first such state for its token, found in finals, chains of them by
     Tab.Hash of the token's name (PLAN.md E17) *)
  NEW(finals, Tab.hashSize);
  FOR h := 0 TO Tab.hashSize - 1 DO finals[h] := NIL END;
  s1 := dfa.firstState.next;  (* the first state cannot be final *)
  WHILE s1 # NIL DO
    IF used.Get(s1.nr) & (s1.endOf # NIL) & (s1.firstAction = NIL) & ~s1.ctx THEN
      h := Tab.Hash(s1.endOf.name^); f := finals[h];
      WHILE (f # NIL) & (f.state.endOf # s1.endOf) DO f := f.next END;
      IF f # NIL THEN used.Set(s1.nr, FALSE); newState[s1.nr] := f.state
      ELSE NEW(f); f.state := s1; f.next := finals[h]; finals[h] := f
      END
    END;
    s1 := s1.next
  END;
  state := dfa.firstState;
  WHILE state # NIL DO
    IF used.Get(state.nr) THEN
      a := state.firstAction;
      WHILE a # NIL DO
        IF ~used.Get(a.target.state.nr) THEN
          a.target.state := newState[a.target.state.nr]
        END;
        a := a.next
      END
    END;
    state := state.next
  END;
  (* take out the unused states *)
  dfa.lastState := dfa.firstState; dfa.lastStateNr := 0;  (* the first state is 0 *)
  state := dfa.firstState.next;
  WHILE state # NIL DO
    IF used.Get(state.nr) THEN
      INC(dfa.lastStateNr); state.nr := dfa.lastStateNr; dfa.lastState := state
    ELSE dfa.lastState.next := state.next
    END;
    state := state.next
  END
END DeleteRedundantStates;

(* p's state, or a new final state if p is NIL *)
PROCEDURE (dfa: DFA) TheState (p: Tab.Node): State;
  VAR state: State;
BEGIN
  IF p = NIL THEN state := dfa.NewState(); state.endOf := dfa.curSy; RETURN state
  ELSE RETURN p.state(State)
  END
END TheState;

PROCEDURE (dfa: DFA) Step (from: State; p: Tab.Node; stepped: BitSet.Set);
BEGIN
  IF p = NIL THEN RETURN END;
  stepped.Set(p.n, TRUE);
  CASE p.typ OF
  | Tab.clas, Tab.chr:
    dfa.NewTransition(from, dfa.TheState(p.next), p.typ, p.val, p.code)
  | Tab.alt:
    dfa.Step(from, p.sub, stepped); dfa.Step(from, p.down, stepped)
  | Tab.iter:
    IF Tab.DelSubGraph(p.sub) THEN
      dfa.NodeErr(p, "contents of {...} must not be deletable");
      RETURN
    END;
    IF (p.next # NIL) & ~stepped.Get(p.next.n) THEN dfa.Step(from, p.next, stepped) END;
    dfa.Step(from, p.sub, stepped);
    IF p.state # from THEN
      dfa.Step(p.state(State), p, BitSet.New(dfa.tab.nodes.count))
    END
  | Tab.opt:
    IF (p.next # NIL) & ~stepped.Get(p.next.n) THEN dfa.Step(from, p.next, stepped) END;
    dfa.Step(from, p.sub, stepped)
  ELSE
  END
END Step;

(* Give every node p a state, p.state. There will be a transition from
   p.state to p.next.state on p.val. All the nodes of a chain of
   alternatives have the same state. A new state is given:
   - to a node after a chr, clas, opt or alt;
   - to an iter that begins a nested structure;
   - to an iter that follows an iter. *)
PROCEDURE (dfa: DFA) NumberNodes (p: Tab.Node; state: State; renumIter: BOOLEAN);
BEGIN
  IF p = NIL THEN RETURN END;
  IF p.state # NIL THEN RETURN END;  (* already visited *)
  IF (state = NIL) OR (p.typ = Tab.iter) & renumIter THEN state := dfa.NewState() END;
  p.state := state;
  IF Tab.DelGraph(p) THEN state.endOf := dfa.curSy END;
  CASE p.typ OF
  | Tab.clas, Tab.chr:
    dfa.NumberNodes(p.next, NIL, FALSE)
  | Tab.opt:
    dfa.NumberNodes(p.next, NIL, FALSE);
    dfa.NumberNodes(p.sub, state, TRUE)
  | Tab.iter:
    dfa.NumberNodes(p.next, state, TRUE);
    dfa.NumberNodes(p.sub, state, TRUE)
  | Tab.alt:
    dfa.NumberNodes(p.next, NIL, FALSE);
    dfa.NumberNodes(p.sub, state, TRUE);
    dfa.NumberNodes(p.down, state, renumIter)
  ELSE
  END
END NumberNodes;

PROCEDURE (dfa: DFA) FindTrans (p: Tab.Node; start: BOOLEAN; marked: BitSet.Set);
BEGIN
  IF (p = NIL) OR marked.Get(p.n) THEN RETURN END;
  marked.Set(p.n, TRUE);
  IF start THEN  (* the start of a group of nodes with the same state *)
    dfa.Step(p.state(State), p, BitSet.New(dfa.tab.nodes.count))
  END;
  CASE p.typ OF
  | Tab.clas, Tab.chr:
    dfa.FindTrans(p.next, TRUE, marked)
  | Tab.opt:
    dfa.FindTrans(p.next, TRUE, marked); dfa.FindTrans(p.sub, FALSE, marked)
  | Tab.iter:
    dfa.FindTrans(p.next, FALSE, marked); dfa.FindTrans(p.sub, FALSE, marked)
  | Tab.alt:
    dfa.FindTrans(p.sub, FALSE, marked); dfa.FindTrans(p.down, FALSE, marked)
  ELSE
  END
END FindTrans;

(* add the token sym, whose graph begins with p, to the automaton *)
PROCEDURE (dfa: DFA) ConvertToStates* (p: Tab.Node; sym: Tab.Symbol);
BEGIN
  dfa.curSy := sym;
  IF Tab.DelGraph(p) THEN dfa.SymErr(sym, "token might be empty"); RETURN END;
  dfa.NumberNodes(p, dfa.firstState, TRUE);
  dfa.FindTrans(p, TRUE, BitSet.New(dfa.tab.nodes.count));
  IF p.typ = Tab.iter THEN
    dfa.Step(dfa.firstState, p, BitSet.New(dfa.tab.nodes.count))
  END
END ConvertToStates;

(* the action of state on ch, or NIL *)
PROCEDURE (dfa: DFA) FindAction (state: State; ch: LONGINT): Action;
  VAR a: Action; s: CharSet.Set;
BEGIN
  a := state.firstAction;
  WHILE a # NIL DO
    IF (a.typ = Tab.chr) & (ch = a.sym) THEN RETURN a
    ELSIF a.typ = Tab.clas THEN
      s := dfa.tab.CharClassSet(a.sym);
      IF s.Get(ch) THEN RETURN a END
    END;
    a := a.next
  END;
  RETURN NIL
END FindAction;

(* make the literal s, a name made by Tab.Escape, the token sym: as a
   path of its own in the automaton, or as a literal of the token class
   it matches *)
PROCEDURE (dfa: DFA) MatchLiteral* (s: ARRAY OF CHAR; sym: Tab.Symbol);
  VAR i, len: LONGINT; state, to: State; a: Action; matchedSym: Tab.Symbol; val: Tab.Codes;
BEGIN
  Tab.LiteralValue(s, val, len);
  state := dfa.firstState; a := NIL;
  i := 0;
  WHILE i < len DO  (* match s against the automaton as it is *)
    a := dfa.FindAction(state, val[i]);
    IF a = NIL THEN i := len + 1  (* exits *)
    ELSE state := a.target.state; INC(i)
    END
  END;
  (* if s was not all matched, or leads to a state that is not final,
     make a path of its own for it *)
  IF (i # len) OR (state.endOf = NIL) THEN
    state := dfa.firstState; i := 0; a := NIL;
    dfa.dirtyDFA := TRUE
  END;
  WHILE i < len DO  (* i is either 0 or len *)
    to := dfa.NewState();
    dfa.NewTransition(state, to, Tab.chr, val[i], Tab.normalTrans);
    state := to; INC(i)
  END;
  matchedSym := state.endOf;
  IF state.endOf = NIL THEN state.endOf := sym
  ELSIF (matchedSym.tokenKind = Tab.fixedToken) OR (a # NIL) & (a.tc = Tab.contextTrans) THEN
    (* s matched a token with a fixed spelling, or one whose context
       would be cut off *)
    dfa.Indistinct("t", sym, matchedSym, sym)
  ELSE  (* matchedSym is a classToken or classLitToken *)
    matchedSym.tokenKind := Tab.classLitToken;
    sym.tokenKind := Tab.litToken
  END
END MatchLiteral;

(* ---------- Making it deterministic ---------- *)

PROCEDURE (dfa: DFA) SplitActions (state: State; a, b: Action);
  VAR c: Action; seta, setb, setc: CharSet.Set;
BEGIN
  seta := a.Symbols(dfa.tab); setb := b.Symbols(dfa.tab);
  IF seta.Equals(setb) THEN
    a.AddTargets(b);
    state.DetachAction(b)
  ELSIF seta.Includes(setb) THEN
    setc := seta.Clone(); setc.Subtract(setb);
    b.AddTargets(a);
    a.ShiftWith(setc, dfa.tab)
  ELSIF setb.Includes(seta) THEN
    setc := setb.Clone(); setc.Subtract(seta);
    a.AddTargets(b);
    b.ShiftWith(setc, dfa.tab)
  ELSE
    setc := seta.Clone(); setc.And(setb);
    seta.Subtract(setc);
    setb.Subtract(setc);
    a.ShiftWith(seta, dfa.tab);
    b.ShiftWith(setb, dfa.tab);
    c := NewAction(0, 0, Tab.normalTrans);  (* typ and sym are set by ShiftWith *)
    c.AddTargets(a);
    c.AddTargets(b);
    c.ShiftWith(setc, dfa.tab);
    state.AddAction(c)
  END
END SplitActions;

PROCEDURE (dfa: DFA) Overlap (a, b: Action): BOOLEAN;
  VAR seta, setb: CharSet.Set;
BEGIN
  IF a.typ = Tab.chr THEN
    IF b.typ = Tab.chr THEN RETURN a.sym = b.sym
    ELSE setb := dfa.tab.CharClassSet(b.sym); RETURN setb.Get(a.sym)
    END
  ELSE
    seta := dfa.tab.CharClassSet(a.sym);
    IF b.typ = Tab.chr THEN RETURN seta.Get(b.sym)
    ELSE setb := dfa.tab.CharClassSet(b.sym); RETURN seta.Intersects(setb)
    END
  END
END Overlap;

(* split the actions of state until no two are taken on one character *)
PROCEDURE (dfa: DFA) MakeUnique (state: State);
  VAR changed: BOOLEAN; a, b: Action;
BEGIN
  REPEAT
    changed := FALSE;
    a := state.firstAction;
    WHILE a # NIL DO
      b := a.next;
      WHILE b # NIL DO
        IF dfa.Overlap(a, b) THEN dfa.SplitActions(state, a, b); changed := TRUE END;
        b := b.next
      END;
      a := a.next
    END
  UNTIL ~changed
END MakeUnique;

PROCEDURE (dfa: DFA) NewMelted (set: BitSet.Set; state: State): Melted;
  VAR m: Melted;
BEGIN
  NEW(m); m.set := set; m.state := state;
  m.next := dfa.firstMelted; dfa.firstMelted := m;
  RETURN m
END NewMelted;

(* the states melted into state nr *)
PROCEDURE (dfa: DFA) MeltedSet (nr: LONGINT): BitSet.Set;
  VAR m: Melted;
BEGIN
  m := dfa.firstMelted;
  WHILE (m # NIL) & (m.state.nr # nr) DO m := m.next END;
  ASSERT(m # NIL);  (* C#: "compiler error in Melted.Set" *)
  RETURN m.set
END MeltedSet;

PROCEDURE (dfa: DFA) StateWithSet (s: BitSet.Set): Melted;
  VAR m: Melted;
BEGIN
  m := dfa.firstMelted;
  WHILE (m # NIL) & ~s.Equals(m.set) DO m := m.next END;
  RETURN m
END StateWithSet;

(* the states a leads to, melted states taken apart, the token they
   recognize, and whether one is reached by a context transition *)
PROCEDURE (dfa: DFA) GetTargetStates (a: Action; VAR targets: BitSet.Set; VAR endOf: Tab.Symbol; VAR ctx: BOOLEAN);
  VAR t: Target; stateNr: LONGINT; later: Tab.Symbol;
BEGIN
  targets := BitSet.New(dfa.maxStates); endOf := NIL; ctx := FALSE;
  t := a.target;
  WHILE t # NIL DO
    stateNr := t.state.nr;
    IF stateNr <= dfa.lastSimState THEN targets.Set(stateNr, TRUE)
    ELSE targets.Or(dfa.MeltedSet(stateNr))
    END;
    IF t.state.endOf # NIL THEN
      IF (endOf = NIL) OR (endOf = t.state.endOf) THEN endOf := t.state.endOf
      ELSE
        IF endOf.beg > t.state.endOf.beg THEN later := endOf ELSE later := t.state.endOf END;
        dfa.Indistinct("T", endOf, t.state.endOf, later)
      END
    END;
    IF t.state.ctx THEN ctx := TRUE END;
    t := t.next
  END
END GetTargetStates;

(* give each action of state that leads to more than one state one
   state, made of them *)
PROCEDURE (dfa: DFA) MeltStates (state: State);
  VAR action: Action; ctx: BOOLEAN; targets: BitSet.Set; endOf: Tab.Symbol;
    melt: Melted; s: State; targ: Target;
BEGIN
  action := state.firstAction;
  WHILE action # NIL DO
    IF action.target.next # NIL THEN
      dfa.GetTargetStates(action, targets, endOf, ctx);
      melt := dfa.StateWithSet(targets);
      IF melt = NIL THEN
        s := dfa.NewState(); s.endOf := endOf; s.ctx := ctx;
        targ := action.target;
        WHILE targ # NIL DO s.MeltWith(targ.state); targ := targ.next END;
        dfa.MakeUnique(s);
        melt := dfa.NewMelted(targets, s)
      END;
      action.target.next := NIL;
      action.target.state := melt.state
    END;
    action := action.next
  END
END MeltStates;

PROCEDURE (dfa: DFA) FindCtxStates;
  VAR state: State; a: Action;
BEGIN
  state := dfa.firstState;
  WHILE state # NIL DO
    a := state.firstAction;
    WHILE a # NIL DO
      IF a.tc = Tab.contextTrans THEN a.target.state.ctx := TRUE END;
      a := a.next
    END;
    state := state.next
  END
END FindCtxStates;

PROCEDURE (dfa: DFA) MakeDeterministic*;
  VAR state: State;
BEGIN
  dfa.lastSimState := dfa.lastState.nr;
  dfa.maxStates := 2 * dfa.lastSimState;  (* a guess at the size of Melted.set *)
  dfa.firstMelted := NIL;  (* those of an earlier run are now simple states *)
  dfa.FindCtxStates;
  state := dfa.firstState;
  WHILE state # NIL DO dfa.MakeUnique(state); state := state.next END;
  state := dfa.firstState;
  WHILE state # NIL DO dfa.MeltStates(state); state := state.next END;
  dfa.DeleteRedundantStates;
  dfa.CombineShifts;
  dfa.dirtyDFA := FALSE
END MakeDeterministic;

(* ---------- Traces ---------- *)

(* ch as a number, or in quotes if it is printable (C#'s Ch) *)
PROCEDURE ChStr (ch: LONGINT; VAR s: ARRAY OF CHAR);
  VAR i, j: INTEGER; d: ARRAY 12 OF CHAR;
BEGIN
  IF (ch < ORD(" ")) OR (ch >= 127) OR (ch = ORD("'")) OR (ch = ORD("\")) THEN
    i := 0; REPEAT d[i] := CHR(ch MOD 10 + ORD("0")); ch := ch DIV 10; INC(i) UNTIL ch = 0;
    j := 0; WHILE i > 0 DO DEC(i); s[j] := d[i]; INC(j) END;
    s[j] := 0X
  ELSE s[0] := "'"; s[1] := CHR(ch); s[2] := "'"; s[3] := 0X
  END
END ChStr;

PROCEDURE Length (s: ARRAY OF CHAR): LONGINT;
  VAR i: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(s)) & (s[i] # 0X) DO INC(i) END;
  RETURN i
END Length;

PROCEDURE Spaces (VAR w: Texts.Writer; n: LONGINT);
BEGIN
  WHILE n > 0 DO Texts.Write(w, " "); DEC(n) END
END Spaces;

PROCEDURE (dfa: DFA) PrintStates*;
  VAR state: State; action: Action; targ: Target; first: BOOLEAN;
    s: ARRAY 12 OF CHAR; c: Tab.CharClass;
BEGIN
  Tab.BeginLine(dfa.w, dfa.tab.trace); Texts.WriteLn(dfa.w);
  Texts.WriteString(dfa.w, "---------- states ----------"); Texts.WriteLn(dfa.w);
  state := dfa.firstState;
  WHILE state # NIL DO
    first := TRUE;
    IF state.endOf = NIL THEN Spaces(dfa.w, 15)
    ELSE
      Texts.WriteString(dfa.w, "E("); Tab.WriteName(dfa.w, state.endOf.text^, 12);
      Texts.Write(dfa.w, ")")
    END;
    Texts.WriteInt(dfa.w, state.nr, 3); Texts.Write(dfa.w, ":");
    IF state.firstAction = NIL THEN Texts.WriteLn(dfa.w) END;
    action := state.firstAction;
    WHILE action # NIL DO
      IF first THEN Texts.Write(dfa.w, " "); first := FALSE ELSE Spaces(dfa.w, 20) END;
      IF action.typ = Tab.clas THEN
        c := dfa.tab.classes.Get(action.sym); Texts.WriteString(dfa.w, c.name^)
      ELSE ChStr(action.sym, s); Spaces(dfa.w, 3 - Length(s)); Texts.WriteString(dfa.w, s)
      END;
      targ := action.target;
      WHILE targ # NIL DO
        Texts.Write(dfa.w, " "); Texts.WriteInt(dfa.w, targ.state.nr, 3);
        targ := targ.next
      END;
      IF action.tc = Tab.contextTrans THEN Texts.WriteString(dfa.w, " context") END;
      Texts.WriteLn(dfa.w);
      action := action.next
    END;
    state := state.next
  END;
  Texts.WriteLn(dfa.w);
  Texts.WriteString(dfa.w, "---------- character classes ----------"); Texts.WriteLn(dfa.w);
  Texts.Append(dfa.tab.trace, dfa.w.buf);
  dfa.tab.WriteCharClasses
END PrintStates;

(* ---------- Comments ---------- *)

(* the delimiter in the graph from p, in s, ending in -1 *)
PROCEDURE (dfa: DFA) CommentStr (p: Tab.Node; VAR s: ARRAY OF LONGINT);
  VAR n: INTEGER; set: CharSet.Set; first: Tab.Node;
BEGIN
  n := 0; first := p;
  WHILE p # NIL DO
    IF p.typ = Tab.chr THEN
      IF n < 3 THEN s[n] := p.val END;
      INC(n)
    ELSIF p.typ = Tab.clas THEN
      set := dfa.tab.CharClassSet(p.val);
      IF set.Elements() # 1 THEN dfa.NodeErr(p, "character set contains more than 1 character") END;
      IF n < 3 THEN s[n] := set.First() END;
      INC(n)
    ELSE dfa.NodeErr(p, "comment delimiters may not be structured")
    END;
    p := p.next
  END;
  IF (n = 0) OR (n > 2) THEN
    dfa.NodeErr(first, "comment delimiters must be 1 or 2 characters long");
    s[0] := ORD("?"); n := 1
  END;
  s[n] := -1
END CommentStr;

(* a comment from the graph from to the graph to *)
PROCEDURE (dfa: DFA) NewComment* (from, to: Tab.Node; nested: BOOLEAN);
  VAR c: Comment;
BEGIN
  NEW(c);
  dfa.CommentStr(from, c.start); dfa.CommentStr(to, c.stop);
  c.nested := nested;
  c.next := dfa.firstComment; dfa.firstComment := c
END NewComment;

(* ---------- Writing the scanner ---------- *)

(* s, with $ for a line end *)
PROCEDURE (dfa: DFA) PutS (s: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO
    IF s[i] = "$" THEN Texts.WriteLn(dfa.out) ELSE Texts.Write(dfa.out, s[i]) END;
    INC(i)
  END
END PutS;

PROCEDURE (dfa: DFA) PutI (i: LONGINT);
BEGIN Texts.WriteInt(dfa.out, i, 0)
END PutI;

(* ch as a CHAR constant *)
PROCEDURE (dfa: DFA) PutC (ch: CHAR);
BEGIN
  IF (ch < " ") OR (ch >= 7FX) OR (ch = 22X) THEN dfa.PutS("CHR("); dfa.PutI(ORD(ch)); dfa.PutS(")")
  ELSE Texts.Write(dfa.out, 22X); Texts.Write(dfa.out, ch); Texts.Write(dfa.out, 22X)
  END
END PutC;

(* ch as a number, to compare with the scanner's ch, a LONGINT *)
PROCEDURE (dfa: DFA) PutO (ch: LONGINT);
BEGIN
  IF (ch < ORD(" ")) OR (ch >= 7FH) OR (ch = 22H) THEN dfa.PutI(ch)
  ELSE dfa.PutS("ORD("); Texts.Write(dfa.out, 22X); Texts.Write(dfa.out, CHR(ch));
    Texts.Write(dfa.out, 22X); dfa.PutS(")")
  END
END PutO;

PROCEDURE (dfa: DFA) PutChCond (ch: LONGINT);
BEGIN dfa.PutS("(s.ch = "); dfa.PutO(ch); dfa.PutS(")")
END PutChCond;

(* the elements of s from lo to hi *)
PROCEDURE Cut (s: CharSet.Set; lo, hi: LONGINT): CharSet.Set;
  VAR b: CharSet.Set;
BEGIN
  b := CharSet.New(); b.SetRange(lo, hi); b.And(s); RETURN b
END Cut;

(* the largest character the scanner reads: a byte, or a code point
   (PLAN.md D8) *)
PROCEDURE (dfa: DFA) Top (): LONGINT;
BEGIN
  IF dfa.tab.CodePoints() THEN RETURN CharSet.maxChar ELSE RETURN maxByte END
END Top;

(* s, cut off at the largest character the scanner reads *)
PROCEDURE (dfa: DFA) Chars (s: CharSet.Set): CharSet.Set;
BEGIN RETURN Cut(s, 0, dfa.Top())
END Chars;

(* the condition that s.ch is in s, a set of characters the scanner
   reads, not empty: as its complement when it holds 0 and the largest
   of them, as V2.2's does *)
PROCEDURE (dfa: DFA) PutRange (s: CharSet.Set);
  VAR r, last: CharSet.Range; c: CharSet.Set; top: LONGINT;
BEGIN
  top := dfa.Top();
  last := s.head; WHILE last.next # NIL DO last := last.next END;
  IF (s.head.from = 0) & (last.to = top) & (s.head # last) THEN
    c := CharSet.New(); c.SetRange(0, top); c.Subtract(s);
    dfa.PutS("(s.ch # EOF) & ~"); dfa.PutRange(c)
  ELSE
    dfa.PutS("(");
    r := s.head;
    WHILE r # NIL DO
      IF r.from = r.to THEN dfa.PutS("(s.ch="); dfa.PutO(r.from); dfa.PutS(")")
      ELSIF r.to = top THEN dfa.PutS("(s.ch>="); dfa.PutO(r.from); dfa.PutS(")")
      ELSE dfa.PutS("(s.ch>="); dfa.PutO(r.from); dfa.PutS(") & (s.ch<="); dfa.PutO(r.to); dfa.PutS(")")
      END;
      IF r.next # NIL THEN dfa.PutS(" OR ") END;
      r := r.next
    END;
    dfa.PutS(")")
  END
END PutRange;

(* the characters the scanner reads that a is taken on, which may be none *)
PROCEDURE (dfa: DFA) ActionChars (a: Action): CharSet.Set;
BEGIN RETURN dfa.Chars(a.Symbols(dfa.tab))
END ActionChars;

(* copy the frame up to stop, which is not copied; to its end if stop
   is "" (an error if stop is not there: Tab.CopyFramePart) *)
PROCEDURE (dfa: DFA) CopyFramePart (stop: ARRAY OF CHAR);
BEGIN dfa.tab.CopyFramePart(dfa.fram, dfa.out, stop, TRUE)
END CopyFramePart;

(* a comment is a method of the scanner: one left open is reported *)
PROCEDURE (dfa: DFA) GenComment (com: Comment; i: INTEGER);

  PROCEDURE GenBody;
  BEGIN
    dfa.PutS("    LOOP$");
    dfa.PutS("      IF "); dfa.PutChCond(com.stop[0]); dfa.PutS(" THEN$");
    IF com.stop[1] = -1 THEN
      dfa.PutS("        DEC(level);$");
      dfa.PutS("        IF level = 0 THEN s.oldEols := s.line - line0; s.NextCh; RETURN TRUE END;$");
      dfa.PutS("        s.NextCh$")
    ELSE
      dfa.PutS("        s.NextCh;$");
      dfa.PutS("        IF "); dfa.PutChCond(com.stop[1]); dfa.PutS(" THEN$");
      dfa.PutS("          DEC(level);$");
      dfa.PutS("          IF level = 0 THEN s.oldEols := s.line - line0; s.NextCh; RETURN TRUE END;$");
      dfa.PutS("          s.NextCh$");
      dfa.PutS("        END$")
    END;
    IF com.nested THEN
      dfa.PutS("      ELSIF "); dfa.PutChCond(com.start[0]); dfa.PutS(" THEN$");
      IF com.start[1] = -1 THEN
        dfa.PutS("        INC(level); s.NextCh$")
      ELSE
        dfa.PutS("        s.NextCh;$");
        dfa.PutS("        IF "); dfa.PutChCond(com.start[1]); dfa.PutS(" THEN INC(level); s.NextCh END$")
      END
    END;
    dfa.PutS("      ELSIF s.ch = EOF THEN s.CommentNotClosed(pos0, line0, col0); RETURN TRUE$");
    dfa.PutS("      ELSE s.NextCh$");
    dfa.PutS("      END$");
    dfa.PutS("    END$")
  END GenBody;

BEGIN
  dfa.PutS("PROCEDURE (s: Scanner) Comment"); dfa.PutI(i); dfa.PutS("(): BOOLEAN;$");
  dfa.PutS("  VAR level, pos0, line0, col0: LONGINT;$");
  dfa.PutS("BEGIN$");
  dfa.PutS("  level := 1; pos0 := s.pos; line0 := s.line; col0 := s.col;$");
  dfa.PutS("  s.NextCh;$");
  IF com.start[1] = -1 THEN
    GenBody
  ELSE
    dfa.PutS("  IF "); dfa.PutChCond(com.start[1]); dfa.PutS(" THEN$");
    dfa.PutS("    s.NextCh;$");
    GenBody;
    dfa.PutS("  ELSE$");
    dfa.PutS("    s.buffer.SetPos(pos0); s.NextCh; s.line := line0; s.col := col0;$");
    dfa.PutS("    RETURN FALSE$");
    dfa.PutS("  END$")
  END;
  dfa.PutS("END Comment"); dfa.PutI(i); dfa.PutS(";$$")
END GenComment;

(* the body of CheckLiteral: the literals, sorted, in a CASE on their
   first character. A literal is compared as a string in double quotes,
   or in single quotes if it holds a double quote; if it holds both
   quotes, or characters a string cannot hold, character by character
   (PLAN.md D5.1). With IGNORECASE the token is lowered first, into lit,
   unless it is longer than every literal (D5.2a). A scanner that reads
   code points holds the token as UTF-8, so the literals are compared
   as their UTF-8 bytes, and sorted so, which is their code points'
   order; with IGNORECASE it lowers the token's code points into lit
   (PLAN.md D8). *)
PROCEDURE (dfa: DFA) GenLiterals;
  VAR key: POINTER TO ARRAY OF Tab.Codes; klen: POINTER TO ARRAY OF LONGINT;
    knr: POINTER TO ARRAY OF LONGINT;
    i, j, k, n: LONGINT; ch, maxLen: LONGINT; name: Tab.String;
    lit: ARRAY 8 OF CHAR;  (* what holds the token: "s.tval" or "lit" *)
    litLen: ARRAY 8 OF CHAR;  (* its length: "s.tlen" or "j" *)

  (* val[0 .. len-1], code points, as their UTF-8 bytes *)
  PROCEDURE ToUtf8 (VAR val: Tab.Codes; VAR len: LONGINT);
    VAR b: Tab.Codes; i, j, k, m: LONGINT; s: ARRAY 5 OF CHAR;
  BEGIN
    NEW(b, 4 * len + 1); j := 0;
    FOR i := 0 TO len - 1 DO
      k := 0;
      IF ~Utf8.Encode(VAL(Utf8.Rune, val[i]), s, k) THEN s[0] := "?"; k := 1 END;
      FOR m := 0 TO k - 1 DO b[j] := ORD(s[m]); INC(j) END
    END;
    val := b; len := j
  END ToUtf8;

  (* whether a < b, compared character by character *)
  PROCEDURE Less (a: Tab.Codes; alen: LONGINT; b: Tab.Codes; blen: LONGINT): BOOLEAN;
    VAR i: LONGINT;
  BEGIN
    i := 0; WHILE (i < alen) & (i < blen) & (a[i] = b[i]) DO INC(i) END;
    IF i = alen THEN RETURN i < blen
    ELSIF i = blen THEN RETURN FALSE
    ELSE RETURN a[i] < b[i]
    END
  END Less;

  PROCEDURE Add (sym: Tab.Symbol);
    VAR j: LONGINT; val: Tab.Codes; len: LONGINT;
  BEGIN
    IF sym.tokenKind = Tab.litToken THEN
      name := dfa.tab.LiteralOf(sym);
      IF name = NIL THEN name := sym.name END;  (* the name is the literal *)
      Tab.LiteralValue(name^, val, len);
      IF dfa.tab.CodePoints() THEN ToUtf8(val, len) END;
      j := k - 1;
      WHILE (j >= 0) & Less(val, len, key[j], klen[j]) DO
        key[j+1] := key[j]; klen[j+1] := klen[j]; knr[j+1] := knr[j]; DEC(j)
      END;
      key[j+1] := val; klen[j+1] := len; knr[j+1] := sym.n; INC(k)
    END
  END Add;

  (* the test that s.tval is the literal val[0 .. len-1] *)
  PROCEDURE PutTest (val: Tab.Codes; len: LONGINT);
    VAR i: LONGINT; double, single, plain: BOOLEAN; q: CHAR;
  BEGIN
    double := FALSE; single := FALSE; plain := TRUE;
    FOR i := 0 TO len - 1 DO
      IF val[i] = 22H THEN double := TRUE
      ELSIF val[i] = 27H THEN single := TRUE
      ELSIF (val[i] < 20H) OR (val[i] >= 7FH) THEN plain := FALSE
      END
    END;
    IF plain & ~(double & single) THEN
      IF double THEN q := "'" ELSE q := 22X END;
      dfa.PutS(lit); IF lit = "s.tval" THEN dfa.PutS("^") END;
      dfa.PutS(" = "); Texts.Write(dfa.out, q);
      FOR i := 0 TO len - 1 DO Texts.Write(dfa.out, CHR(val[i])) END;
      Texts.Write(dfa.out, q)
    ELSE
      dfa.PutS("("); dfa.PutS(litLen); dfa.PutS(" = "); dfa.PutI(len); dfa.PutS(")");
      FOR i := 0 TO len - 1 DO
        dfa.PutS(" & ("); dfa.PutS(lit); dfa.PutS("["); dfa.PutI(i); dfa.PutS("] = "); dfa.PutC(CHR(val[i])); dfa.PutS(")")
      END
    END
  END PutTest;

BEGIN
  n := dfa.tab.terminals.count + dfa.tab.pragmas.count;
  NEW(key, n); NEW(klen, n); NEW(knr, n); k := 0;
  FOR i := 0 TO dfa.tab.terminals.count - 1 DO Add(dfa.tab.terminals.Get(i)) END;
  FOR i := 0 TO dfa.tab.pragmas.count - 1 DO Add(dfa.tab.pragmas.Get(i)) END;
  lit := "s.tval"; litLen := "s.tlen";
  IF dfa.ignoreCase & (k > 0) & dfa.tab.CodePoints() THEN
    maxLen := 0;
    FOR i := 0 TO k - 1 DO IF klen[i] > maxLen THEN maxLen := klen[i] END END;
    dfa.PutS("  VAR lit: ARRAY "); dfa.PutI(maxLen + 1); dfa.PutS(" OF CHAR; i, j: LONGINT; r: Utf8.Rune;$");
    dfa.PutS("BEGIN$");
    dfa.PutS("  s.tval[s.tlen] := 0X; i := 0; j := 0;$");
    dfa.PutS("  WHILE i < s.tlen DO$");
    dfa.PutS("    IF ~Utf8.Decode(s.tval^, i, r) OR ~Utf8.Encode(Unicode.ToLower(r), lit, j) OR (j > ");
    dfa.PutI(maxLen); dfa.PutS(") THEN RETURN END$");
    dfa.PutS("  END;$");
    dfa.PutS("  lit[j] := 0X;$");
    lit := "lit"; litLen := "j"
  ELSIF dfa.ignoreCase & (k > 0) THEN
    maxLen := 0;
    FOR i := 0 TO k - 1 DO IF klen[i] > maxLen THEN maxLen := klen[i] END END;
    dfa.PutS("  VAR lit: ARRAY "); dfa.PutI(maxLen + 1); dfa.PutS(" OF CHAR; i: LONGINT;$");
    dfa.PutS("BEGIN$");
    dfa.PutS("  IF s.tlen > "); dfa.PutI(maxLen); dfa.PutS(" THEN RETURN END;$");
    dfa.PutS("  FOR i := 0 TO s.tlen - 1 DO$");
    dfa.PutS("    lit[i] := s.tval[i];$");
    dfa.PutS('    IF (lit[i] >= "A") & (lit[i] <= "Z") THEN lit[i] := CHR(ORD(lit[i]) + 32) END$');
    dfa.PutS("  END;$");
    dfa.PutS("  lit[s.tlen] := 0X;$");
    lit := "lit"
  ELSE
    dfa.PutS("BEGIN$");
    dfa.PutS("  s.tval[s.tlen] := 0X;$")
  END;
  IF k > 0 THEN
    dfa.PutS("  IF ("); dfa.PutS(lit); dfa.PutS("[0] >= "); dfa.PutC(CHR(key[0, 0]));
    dfa.PutS(") & ("); dfa.PutS(lit); dfa.PutS("[0] <= ");
    dfa.PutC(CHR(key[k-1, 0])); dfa.PutS(") THEN$");
    dfa.PutS("    CASE "); dfa.PutS(lit); dfa.PutS("[0] OF$");
    i := 0;
    WHILE i < k DO
      ch := key[i, 0];
      dfa.PutS("    | "); dfa.PutC(CHR(ch)); j := i;
      REPEAT
        IF i = j THEN dfa.PutS(": IF ") ELSE dfa.PutS("      ELSIF ") END;
        PutTest(key[i], klen[i]);
        dfa.PutS(" THEN s.t.kind := "); dfa.PutI(knr[i]); dfa.PutS("$");
        INC(i)
      UNTIL (i = k) OR (key[i, 0] # ch);
      dfa.PutS("      END$")
    END;
    dfa.PutS("    ELSE$    END$  END")
  END
END GenLiterals;

PROCEDURE (dfa: DFA) WriteState (state: State; first: BOOLEAN);
  VAR action: Action; ctxEnd, noIf: BOOLEAN; endOf: Tab.Symbol; set: CharSet.Set;
BEGIN
  endOf := state.endOf;
  IF ~first THEN dfa.PutS("$") END;
  dfa.PutS("    | "); dfa.PutI(state.nr); dfa.PutS(":");
  IF (endOf # NIL) & (state.firstAction # NIL) THEN
    dfa.PutS(" recLen := s.tlen; recKind := "); dfa.PutI(endOf.n); dfa.PutS(";")
  END;
  noIf := TRUE; ctxEnd := state.ctx;
  action := state.firstAction;
  WHILE action # NIL DO
    set := dfa.ActionChars(action);
    IF set.head # NIL THEN
      IF noIf THEN dfa.PutS("$      IF "); noIf := FALSE ELSE dfa.PutS("      ELSIF ") END;
      IF set.Elements() = 1 THEN dfa.PutChCond(set.First()) ELSE dfa.PutRange(set) END;
      dfa.PutS(" THEN");
      IF action.target.state # state THEN
        dfa.PutS(" state := "); dfa.PutI(action.target.state.nr); dfa.PutS(";")
      END;
      IF action.tc = Tab.contextTrans THEN
        IF ~dfa.tab.CodePoints() THEN dfa.PutS(" INC(apx)")
        ELSIF dfa.ignoreCase THEN dfa.PutS(" INC(apx, Utf8.Size(s.valCh))")
        ELSE dfa.PutS(" INC(apx, Utf8.Size(s.ch))")
        END;
        ctxEnd := FALSE
      ELSIF state.ctx THEN dfa.PutS(" apx := 0")
      END;
      dfa.PutS("$")
    END;
    action := action.next
  END;
  IF noIf THEN dfa.PutS(" ") ELSE dfa.PutS("      ELSE ") END;
  IF ctxEnd THEN  (* a final context state: cut off the context *)
    dfa.PutS("DEC(s.tlen, apx); s.SetScannerBehindT; ")
  END;
  IF endOf = NIL THEN  (* back to the last final state, if any *)
    dfa.PutS("IF recKind # noKind THEN s.tlen := recLen; s.SetScannerBehindT END; t.kind := recKind; ")
  ELSE
    dfa.PutS("t.kind := "); dfa.PutI(endOf.n); dfa.PutS("; ");
    IF endOf.tokenKind = Tab.classLitToken THEN dfa.PutS("s.CheckLiteral; ") END
  END;
  dfa.PutS("EXIT");
  IF ~noIf THEN dfa.PutS("$      END") END
END WriteState;

(* the start states of the bytes, in InitStart *)
PROCEDURE (dfa: DFA) WriteStartTab;
  VAR action: Action; r: CharSet.Range; set: CharSet.Set;
BEGIN
  dfa.PutS("  FOR i := 0 TO 127 DO start[i] := 0 END;");
  action := dfa.firstState.firstAction;
  WHILE action # NIL DO
    set := Cut(action.Symbols(dfa.tab), 0, maxByte);
    r := set.head;
    WHILE r # NIL DO
      IF r.from = r.to THEN dfa.PutS("$  start["); dfa.PutI(r.from); dfa.PutS("] := ")
      ELSE dfa.PutS("$  FOR i := "); dfa.PutI(r.from); dfa.PutS(" TO "); dfa.PutI(r.to); dfa.PutS(" DO start[i] := ")
      END;
      dfa.PutI(action.target.state.nr);
      IF r.from = r.to THEN dfa.PutS(";") ELSE dfa.PutS(" END;") END;
      r := r.next
    END;
    action := action.next
  END
END WriteStartTab;

(* the start states of the characters above the start table, in
   NextToken, for a scanner that reads code points (PLAN.md D8) *)
PROCEDURE (dfa: DFA) WriteStartChain;
  VAR action: Action; set: CharSet.Set;
BEGIN
  action := dfa.firstState.firstAction;
  WHILE action # NIL DO
    set := Cut(action.Symbols(dfa.tab), maxByte + 1, dfa.Top());
    IF set.head # NIL THEN
      dfa.PutS("  ELSIF ");
      IF set.Elements() = 1 THEN dfa.PutChCond(set.First()) ELSE dfa.PutRange(set) END;
      dfa.PutS(" THEN state := "); dfa.PutI(action.target.state.nr); dfa.PutS("$")
    END;
    action := action.next
  END
END WriteStartChain;

(* the procedures of a Buffer that reads code points: UTF-8, or Latin-1
   bytes (PLAN.md D8) *)
PROCEDURE (dfa: DFA) WriteBufferProcs;
BEGIN
  dfa.PutS("(*The code point at pos, moving pos past it; invalid UTF-8 is U+FFFD*)$");
  dfa.PutS("PROCEDURE (b: Buffer) Decode(VAR pos: LONGINT): Char;$");
  dfa.PutS("  VAR r: Utf8.Rune; ok: BOOLEAN; n: LONGINT;$");
  dfa.PutS("BEGIN$");
  (* from a Source, read as far as the sequence the lead byte starts, and
     no further, which a terminal may not have yet (PLAN.md E12) *)
  dfa.PutS("  IF b.src # NIL THEN$");
  dfa.PutS("    IF b.buf[pos] >= 0F0X THEN n := 4 ELSIF b.buf[pos] >= 0E0X THEN n := 3 ELSE n := 2 END;$");
  dfa.PutS("    IF pos + n > b.len THEN b.Need(pos + n) END$");
  dfa.PutS("  END;$");
  dfa.PutS("  ok := Utf8.Decode(b.buf^, pos, r); RETURN r$");
  dfa.PutS("END Decode;$$");
  dfa.PutS("(*The code point at b.pos, not moving past it*)$");
  dfa.PutS("PROCEDURE (b: Buffer) PeekDecode(): Char;$");
  dfa.PutS("  VAR pos: LONGINT;$");
  dfa.PutS("BEGIN pos := b.pos; RETURN b.Decode(pos)$");
  dfa.PutS("END PeekDecode;$$");
  dfa.PutS("(*Set b up to be read: ");
  IF dfa.tab.input = Tab.utf8Input THEN dfa.PutS("as UTF-8, past a byte order mark if there is one*)$")
  ELSE dfa.PutS("as UTF-8 past a byte order mark if there is one, as Latin-1 bytes if not*)$")
  END;
  dfa.PutS("PROCEDURE (b: Buffer) Start;$");
  dfa.PutS("BEGIN$");
  IF dfa.tab.input = Tab.utf8Input THEN dfa.PutS("  b.utf8 := TRUE;$") ELSE dfa.PutS("  b.utf8 := FALSE;$") END;
  (* from a Source, read three bytes only if the first may start a byte
     order mark, so that a terminal is not waited on (PLAN.md E12) *)
  dfa.PutS("  b.Need(1); IF (b.len >= 1) & (b.buf[0] = 0EFX) THEN b.Need(3) END;$");
  dfa.PutS("  IF (b.len >= 3) & (b.buf[0] = 0EFX) & (b.buf[1] = 0BBX) & (b.buf[2] = 0BFX) THEN$");
  dfa.PutS("    b.pos := 3; b.utf8 := TRUE$");
  dfa.PutS("  END$");
  dfa.PutS("END Start;$$");
  dfa.PutS("(*Read b from now on as UTF-8 if on, as Latin-1 bytes if not*)$");
  dfa.PutS("PROCEDURE (b: Buffer) SetUtf8*(on: BOOLEAN);$");
  dfa.PutS("BEGIN b.utf8 := on$");
  dfa.PutS("END SetUtf8;$$")
END WriteBufferProcs;

PROCEDURE Show (t: Texts.Text; op: INTEGER; beg, end: LONGINT);
END Show;

(* the scanner, from the frame Scanner.FRM, kept for tab.WriteOutputs;
   nothing, with an error, if there is no frame *)
PROCEDURE (dfa: DFA) WriteScanner*;
  VAR t: Texts.Text; com: Comment; i: INTEGER; state: State; set: CharSet.Set;
    name, parser: ARRAY CRF.pathLength OF CHAR; cp: BOOLEAN;
    valCh: ARRAY 8 OF CHAR;  (* what AddCh adds: "ch" or "valCh" *)
BEGIN
  IF dfa.dirtyDFA THEN dfa.MakeDeterministic END;
  dfa.fram := dfa.tab.OpenFrame("Scanner.FRM");
  IF dfa.fram = NIL THEN RETURN END;
  Texts.OpenWriter(dfa.out);
  dfa.tab.CopyCopyright(dfa.out);  (* PLAN.md D7.4a *)
  dfa.tab.ModuleNames(name, parser);  (* PLAN.md D7.5 *)

  cp := dfa.tab.CodePoints();  (* PLAN.md D8 *)
  IF dfa.ignoreCase THEN valCh := "valCh" ELSE valCh := "ch" END;
  dfa.CopyFramePart("-->modulename"); dfa.PutS(name);
  dfa.CopyFramePart("-->imports");
  IF cp THEN
    dfa.PutS(", Utf8");
    IF dfa.ignoreCase THEN dfa.PutS(", Unicode") END
  END;
  dfa.CopyFramePart("-->declarations");
  dfa.tab.WriteTokenConsts(dfa.out);  (* PLAN.md D7.3 *)
  dfa.PutS("  maxT* = "); dfa.PutI(dfa.tab.terminals.count - 1);
  dfa.PutS("; noKind = "); dfa.PutI(dfa.tab.noSym.n); dfa.PutS(";");
  (* a character: a Rune, which is 32 bits under -O2 and -OC alike, or
     LONGINT, which a scanner that reads bytes can use without Utf8
     (PLAN.md E4.1) *)
  dfa.CopyFramePart("-->chartype");
  IF cp THEN dfa.PutS("Utf8.Rune") ELSE dfa.PutS("LONGINT") END;
  dfa.CopyFramePart("-->buffer");
  IF cp THEN dfa.PutS("    utf8-: BOOLEAN  (*whether buf is read as UTF-8, or as Latin-1 bytes*)$") END;
  (* IGNORECASE: s.ch is lowered, s.valCh is what was read (D5.2a) *)
  dfa.CopyFramePart("-->casing1");
  IF dfa.ignoreCase THEN dfa.PutS("    valCh: Char;  (*ch before it was lowered, for t.val*)$") END;
  dfa.CopyFramePart("-->bufferprocs");
  IF cp THEN dfa.WriteBufferProcs END;
  dfa.CopyFramePart("-->open");
  IF cp THEN dfa.PutS("  b.Start;$") END;
  dfa.CopyFramePart("-->open");
  IF cp THEN dfa.PutS("  b.Start;$") END;
  dfa.CopyFramePart("-->open");  (* OpenSource's (PLAN.md E12) *)
  IF cp THEN dfa.PutS("  b.Start;$") END;
  dfa.CopyFramePart("-->read");
  IF cp THEN dfa.PutS("  ELSIF b.utf8 & (b.buf[b.pos] >= 80X) THEN ch := b.Decode(b.pos)$") END;
  dfa.CopyFramePart("-->peek");
  IF cp THEN dfa.PutS("  ELSIF b.utf8 & (b.buf[b.pos] >= 80X) THEN ch := b.PeekDecode()$") END;
  dfa.CopyFramePart("-->casing2");
  IF dfa.ignoreCase THEN
    dfa.PutS("  s.valCh := s.ch;$");
    IF cp THEN dfa.PutS("  IF s.ch >= 0 THEN s.ch := Unicode.ToLower(s.ch) END$")
    ELSE dfa.PutS('  IF (s.ch >= ORD("A")) & (s.ch <= ORD("Z")) THEN INC(s.ch, 32) END$')
    END
  END;
  dfa.CopyFramePart("-->addch");
  IF cp THEN
    dfa.PutS("    IF ~Utf8.Encode(s."); dfa.PutS(valCh);
    dfa.PutS(', s.tval^, s.tlen) THEN s.tval[s.tlen] := "?"; INC(s.tlen) END;$')
  ELSE
    dfa.PutS("    s.tval[s.tlen] := CHR(s."); dfa.PutS(valCh); dfa.PutS("); INC(s.tlen);$")
  END;
  dfa.CopyFramePart("-->comment");
  com := dfa.firstComment; i := 0;
  WHILE com # NIL DO dfa.GenComment(com, i); com := com.next; INC(i) END;
  dfa.CopyFramePart("-->literals"); dfa.GenLiterals;
  dfa.CopyFramePart("-->behind");
  IF cp THEN
    dfa.PutS("  i := 0; WHILE (i < s.tlen) & (s.ch # EOF) DO INC(i, Utf8.Size(s.");
    dfa.PutS(valCh); dfa.PutS(")); s.NextCh END$")
  ELSE dfa.PutS("  i := 0; WHILE i < s.tlen DO s.NextCh; INC(i) END$")
  END;

  dfa.CopyFramePart("-->scan1");
  dfa.PutS("    WHILE (s.ch = 32)");
  set := dfa.Chars(dfa.tab.ignored);
  IF set.head # NIL THEN dfa.PutS(" OR "); dfa.PutRange(set) END;
  dfa.PutS(" DO s.NextCh END;$");
  IF dfa.firstComment # NIL THEN
    dfa.PutS("    IF ~(");
    com := dfa.firstComment; i := 0;
    WHILE com # NIL DO
      dfa.PutS("("); dfa.PutChCond(com.start[0]);
      dfa.PutS(" & s.Comment"); dfa.PutI(i); dfa.PutS("())");
      IF com.next # NIL THEN dfa.PutS(" OR ") END;
      com := com.next; INC(i)
    END;
    dfa.PutS(") THEN EXIT END")
  ELSE dfa.PutS("    EXIT")
  END;
  dfa.CopyFramePart("-->start");
  IF cp THEN dfa.WriteStartChain END;
  dfa.CopyFramePart("-->scan2");
  state := dfa.firstState.next;
  WHILE state # NIL DO dfa.WriteState(state, state = dfa.firstState.next); state := state.next END;

  dfa.CopyFramePart("-->initialization"); dfa.WriteStartTab;
  dfa.CopyFramePart("-->modulename"); dfa.PutS(name);
  dfa.CopyFramePart("");  (* the rest of the frame, if any *)

  NEW(t); t.notify := Show; Texts.Open(t, ""); Texts.Append(t, dfa.out.buf);
  Append(name, ".Mod");
  dfa.tab.StoreOutput(t, name)
END WriteScanner;

PROCEDURE New* (tab: Tab.Tab; errors: CocoS.Errors): DFA;
  VAR dfa: DFA;
BEGIN
  NEW(dfa); dfa.tab := tab; dfa.errors := errors;
  dfa.firstState := NIL; dfa.lastState := NIL; dfa.lastStateNr := -1;
  dfa.firstState := dfa.NewState();
  dfa.firstMelted := NIL; dfa.firstComment := NIL;
  dfa.ignoreCase := FALSE; dfa.dirtyDFA := FALSE; dfa.hasCtxMoves := FALSE;
  Texts.OpenWriter(dfa.w);
  RETURN dfa
END New;

END DFA.
