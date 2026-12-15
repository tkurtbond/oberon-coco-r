(* AST: the abstract syntax tree of a Taste program, which the parser
   of Taste.ATG builds and Dump prints (PLAN.md E8), as in Coco/R's
   AST example (AST.java).

   Derived from Coco/R's AST example, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz. GPL v2 or later, with the Coco/R
   exceptions: see COPYING and README.md.

   Where this differs from AST.java:
   - The lists are linked through a field next: a procedure's objects
     through Obj's, a block's statements through Stat's.
   - Add and Find do not report errors, as AST.java's do through the
     parser. Add returns how many objects of the same name the
     procedure has already, and Find returns NIL for a name it does not
     find, so that the grammar reports them with SemErr.
   - Dump prints nothing for a missing part of the tree (NIL), which a
     syntax error leaves. *)
MODULE AST;

IMPORT Out;

CONST
  (* the types *)
  undef* = 0; int* = 1; bool* = 2;
  (* the operators *)
  equ* = 0; lss* = 1; gtr* = 2; add* = 3; sub* = 4; mul* = 5; div* = 6;

TYPE
  String* = POINTER TO ARRAY OF CHAR;

  Node* = POINTER TO NodeDesc;  (* a node of the tree *)
  NodeDesc* = RECORD END;

  (* ---------- declarations ---------- *)

  Obj* = POINTER TO ObjDesc;  (* a declared object, which has a name *)
  ObjDesc* = RECORD (NodeDesc)
    name*: String;  (* its name *)
    type*: INTEGER;  (* its type (undef for a procedure) *)
    next*: Obj  (* the next object of the same procedure *)
  END;

  Var* = POINTER TO VarDesc;  (* a variable *)
  VarDesc* = RECORD (ObjDesc)
    adr*: INTEGER  (* its address in memory *)
  END;

  Block* = POINTER TO BlockDesc;

  Proc* = POINTER TO ProcDesc;  (* a procedure, or the main program *)
  ProcDesc* = RECORD (ObjDesc)
    locals*: Obj;  (* the objects declared in it *)
    block*: Block;  (* its block (NIL for the main program) *)
    nextAdr*: INTEGER;  (* the next free address in it *)
    program*: Proc  (* the main program, or NIL for the main program *)
  END;

  (* ---------- expressions ---------- *)

  Expr* = POINTER TO ExprDesc;
  ExprDesc* = RECORD (NodeDesc) END;

  BinExpr* = POINTER TO BinExprDesc;
  BinExprDesc* = RECORD (ExprDesc)
    op*: INTEGER;
    left*, right*: Expr
  END;

  UnaryExpr* = POINTER TO UnaryExprDesc;
  UnaryExprDesc* = RECORD (ExprDesc)
    op*: INTEGER;
    e*: Expr
  END;

  Ident* = POINTER TO IdentDesc;
  IdentDesc* = RECORD (ExprDesc)
    obj*: Obj
  END;

  IntCon* = POINTER TO IntConDesc;
  IntConDesc* = RECORD (ExprDesc)
    val*: LONGINT
  END;

  BoolCon* = POINTER TO BoolConDesc;
  BoolConDesc* = RECORD (ExprDesc)
    val*: BOOLEAN
  END;

  (* ---------- statements ---------- *)

  Stat* = POINTER TO StatDesc;
  StatDesc* = RECORD (NodeDesc)
    next*: Stat  (* the next statement of the same block *)
  END;

  Assignment* = POINTER TO AssignmentDesc;
  AssignmentDesc* = RECORD (StatDesc)
    left*: Obj;
    right*: Expr
  END;

  Call* = POINTER TO CallDesc;
  CallDesc* = RECORD (StatDesc)
    proc*: Obj
  END;

  If* = POINTER TO IfDesc;
  IfDesc* = RECORD (StatDesc)
    cond*: Expr;
    stat*: Stat
  END;

  IfElse* = POINTER TO IfElseDesc;
  IfElseDesc* = RECORD (StatDesc)
    ifPart*, elsePart*: Stat
  END;

  While* = POINTER TO WhileDesc;
  WhileDesc* = RECORD (StatDesc)
    cond*: Expr;
    stat*: Stat
  END;

  Read* = POINTER TO ReadDesc;
  ReadDesc* = RECORD (StatDesc)
    obj*: Obj
  END;

  Write* = POINTER TO WriteDesc;
  WriteDesc* = RECORD (StatDesc)
    e*: Expr
  END;

  BlockDesc* = RECORD (StatDesc)
    first, last: Stat  (* its statements *)
  END;

VAR
  indent: INTEGER;  (* how deep the statement Dump prints is nested *)
  opName: ARRAY 7, 4 OF CHAR;  (* the operators' names *)

PROCEDURE NewString*(s: ARRAY OF CHAR): String;
  VAR r: String; i: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(s)) & (s[i] # 0X) DO INC(i) END;
  NEW(r, i + 1); r[i] := 0X;
  WHILE i > 0 DO DEC(i); r[i] := s[i] END;
  RETURN r
END NewString;

(* Print the tree of n *)
PROCEDURE (n: Node) Dump*;
END Dump;

(* Dump n, if it is there *)
PROCEDURE DumpNode(n: Node);
BEGIN IF n # NIL THEN n.Dump END
END DumpNode;

(* ---------- declarations ---------- *)

PROCEDURE NewVar*(name: String; type: INTEGER): Var;
  VAR v: Var;
BEGIN NEW(v); v.name := name; v.type := type; RETURN v
END NewVar;

PROCEDURE NewProc*(name: String; program: Proc): Proc;
  VAR p: Proc;
BEGIN NEW(p); p.name := name; p.type := undef; p.program := program; RETURN p
END NewProc;

(* Add obj to p's objects, giving a variable the next address. Return
   how many objects p had already with obj's name *)
PROCEDURE (p: Proc) Add*(obj: Obj): INTEGER;
  VAR o, last: Obj; n: INTEGER;
BEGIN
  n := 0; o := p.locals; last := NIL;
  WHILE o # NIL DO
    IF o.name^ = obj.name^ THEN INC(n) END;
    last := o; o := o.next
  END;
  obj.next := NIL;
  IF last = NIL THEN p.locals := obj ELSE last.next := obj END;
  IF obj IS Var THEN obj(Var).adr := p.nextAdr; INC(p.nextAdr) END;
  RETURN n
END Add;

(* The object called name in p, or else in the main program; NIL if
   there is none *)
PROCEDURE (p: Proc) Find*(name: ARRAY OF CHAR): Obj;
  VAR o: Obj;
BEGIN
  o := p.locals;
  WHILE (o # NIL) & (o.name^ # name) DO o := o.next END;
  IF (o = NIL) & (p.program # NIL) THEN
    o := p.program.locals;
    WHILE (o # NIL) & (o.name^ # name) DO o := o.next END
  END;
  RETURN o
END Find;

(* An object that is not a variable or a procedure, called name: what
   Find gives for a name not declared *)
PROCEDURE NewObj*(name: ARRAY OF CHAR; type: INTEGER): Obj;
  VAR o: Obj;
BEGIN NEW(o); o.name := NewString(name); o.type := type; RETURN o
END NewObj;

PROCEDURE (p: Proc) Dump*;
BEGIN
  Out.String("Proc "); Out.String(p.name^); Out.Ln; DumpNode(p.block); Out.Ln
END Dump;

(* ---------- expressions ---------- *)

PROCEDURE NewBinExpr*(e1: Expr; op: INTEGER; e2: Expr): BinExpr;
  VAR e: BinExpr;
BEGIN NEW(e); e.op := op; e.left := e1; e.right := e2; RETURN e
END NewBinExpr;

PROCEDURE (e: BinExpr) Dump*;
BEGIN
  DumpNode(e.left); Out.Char(" "); Out.String(opName[e.op]); Out.Char(" ");
  DumpNode(e.right)
END Dump;

PROCEDURE NewUnaryExpr*(op: INTEGER; x: Expr): UnaryExpr;
  VAR e: UnaryExpr;
BEGIN NEW(e); e.op := op; e.e := x; RETURN e
END NewUnaryExpr;

PROCEDURE (e: UnaryExpr) Dump*;
BEGIN Out.String(opName[e.op]); Out.Char(" "); DumpNode(e.e)
END Dump;

PROCEDURE NewIdent*(obj: Obj): Ident;
  VAR e: Ident;
BEGIN NEW(e); e.obj := obj; RETURN e
END NewIdent;

PROCEDURE (e: Ident) Dump*;
BEGIN Out.String(e.obj.name^)
END Dump;

PROCEDURE NewIntCon*(val: LONGINT): IntCon;
  VAR e: IntCon;
BEGIN NEW(e); e.val := val; RETURN e
END NewIntCon;

PROCEDURE (e: IntCon) Dump*;
BEGIN Out.Int(e.val, 0)
END Dump;

PROCEDURE NewBoolCon*(val: BOOLEAN): BoolCon;
  VAR e: BoolCon;
BEGIN NEW(e); e.val := val; RETURN e
END NewBoolCon;

PROCEDURE (e: BoolCon) Dump*;
BEGIN IF e.val THEN Out.String("true") ELSE Out.String("false") END
END Dump;

(* ---------- statements ---------- *)

(* Indent the statement: what each statement's Dump begins with *)
PROCEDURE (s: Stat) Dump*;
  VAR i: INTEGER;
BEGIN FOR i := 1 TO indent DO Out.String("  ") END
END Dump;

(* Dump s one level deeper *)
PROCEDURE DumpNested(s: Stat);
BEGIN INC(indent); DumpNode(s); DEC(indent)
END DumpNested;

PROCEDURE NewAssignment*(o: Obj; e: Expr): Assignment;
  VAR s: Assignment;
BEGIN NEW(s); s.left := o; s.right := e; RETURN s
END NewAssignment;

PROCEDURE (s: Assignment) Dump*;
BEGIN
  s.Dump^; Out.String(s.left.name^); Out.String(" = "); DumpNode(s.right); Out.Ln
END Dump;

PROCEDURE NewCall*(o: Obj): Call;
  VAR s: Call;
BEGIN NEW(s); s.proc := o; RETURN s
END NewCall;

PROCEDURE (s: Call) Dump*;
BEGIN s.Dump^; Out.String("call "); Out.String(s.proc.name^); Out.Ln
END Dump;

PROCEDURE NewIf*(e: Expr; stat: Stat): If;
  VAR s: If;
BEGIN NEW(s); s.cond := e; s.stat := stat; RETURN s
END NewIf;

PROCEDURE (s: If) Dump*;
BEGIN
  s.Dump^; Out.String("if "); DumpNode(s.cond); Out.Ln; DumpNested(s.stat)
END Dump;

PROCEDURE NewIfElse*(i, e: Stat): IfElse;
  VAR s: IfElse;
BEGIN NEW(s); s.ifPart := i; s.elsePart := e; RETURN s
END NewIfElse;

PROCEDURE (s: IfElse) Dump*;
BEGIN
  DumpNode(s.ifPart); s.Dump^; Out.String("else "); Out.Ln; DumpNested(s.elsePart)
END Dump;

PROCEDURE NewWhile*(e: Expr; stat: Stat): While;
  VAR s: While;
BEGIN NEW(s); s.cond := e; s.stat := stat; RETURN s
END NewWhile;

PROCEDURE (s: While) Dump*;
BEGIN
  s.Dump^; Out.String("while "); DumpNode(s.cond); Out.Ln; DumpNested(s.stat)
END Dump;

PROCEDURE NewRead*(o: Obj): Read;
  VAR s: Read;
BEGIN NEW(s); s.obj := o; RETURN s
END NewRead;

PROCEDURE (s: Read) Dump*;
BEGIN s.Dump^; Out.String("read "); Out.String(s.obj.name^); Out.Ln
END Dump;

PROCEDURE NewWrite*(e: Expr): Write;
  VAR s: Write;
BEGIN NEW(s); s.e := e; RETURN s
END NewWrite;

PROCEDURE (s: Write) Dump*;
BEGIN s.Dump^; Out.String("write "); DumpNode(s.e); Out.Ln
END Dump;

PROCEDURE NewBlock*(): Block;
  VAR b: Block;
BEGIN NEW(b); b.first := NIL; b.last := NIL; RETURN b
END NewBlock;

(* Add s to the end of b's statements, if it is there *)
PROCEDURE (b: Block) Add*(s: Stat);
BEGIN
  IF s # NIL THEN
    s.next := NIL;
    IF b.last = NIL THEN b.first := s ELSE b.last.next := s END;
    b.last := s
  END
END Add;

PROCEDURE (b: Block) Dump*;
  VAR s: Stat;
BEGIN
  b.Dump^; Out.String("Block("); Out.Ln;
  INC(indent); s := b.first;
  WHILE s # NIL DO s.Dump; s := s.next END;
  DEC(indent); b.Dump^; Out.String(")"); Out.Ln
END Dump;

BEGIN
  indent := 0;
  opName[equ] := "EQU"; opName[lss] := "LSS"; opName[gtr] := "GTR";
  opName[add] := "ADD"; opName[sub] := "SUB"; opName[mul] := "MUL";
  opName[div] := "DIV"
END AST.
