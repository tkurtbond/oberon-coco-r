(* CodeGen: the code generator and interpreter of Taste, the stack
   machine its compiler writes code for (PLAN.md D9.1), as in Coco/R
   for C#'s Taste example (CodeGen.cs).

   Derived from Coco/R for C#, Copyright (c) 1990, 2004 Hanspeter
   Moessenboeck, University of Linz, extended by M. Loeberbauer and
   A. Woess, with improvements by Pat Terry. GPL v2 or later, with the
   Coco/R exceptions: see COPYING and README.md.

   Where this differs from CodeGen.cs:
   - Interpret reads the program's input from a file it is given, or
     from standard input, and not from a file Taste.IN.
   - Interpret stops with a message to standard error, and returns
     FALSE, when a read finds no number before the end of the input
     (C# reads on for ever), on a division by zero, and when the
     stack is full; Emit, when the code is, sets full.
   - The values are LONGINTs, and DIV truncates, as C#'s "/" does.
   - CONST's operand has 4 bytes, not 2, so that a number in the
     program can be up to 2147483647 (C# keeps its low 16 bits). The code
     after a CONST is 2 bytes further on than C#'s, and so are the
     addresses in the listing. The other operands have 2 bytes. *)
MODULE CodeGen;

IMPORT Files, In, Out, Err;

CONST
  (* the opcodes *)
  add* = 0; sub* = 1; mul* = 2; div* = 3; equ* = 4; lss* = 5; gtr* = 6; neg* = 7;
  load* = 8; loadg* = 9; sto* = 10; stog* = 11; const* = 12;
  call* = 13; ret* = 14; enter* = 15; leave* = 16; jmp* = 17; fjmp* = 18;
  read* = 19; write* = 20;

  codeSize = 3000; stackSize = 100; globalsSize = 100;

TYPE
  Generator* = POINTER TO GeneratorDesc;
  GeneratorDesc* = RECORD
    progStart*: INTEGER;  (* address of the main program's first instruction; -1 for none *)
    pc*: INTEGER;  (* the program counter: where the next instruction goes *)
    full*: BOOLEAN;  (* the code did not fit *)
    code: ARRAY codeSize OF CHAR;
    (* Interpret's data *)
    globals: ARRAY globalsSize OF LONGINT;
    stack: ARRAY stackSize OF LONGINT;
    top: INTEGER;  (* top of the stack *)
    bp: INTEGER;  (* base pointer *)
    (* where Interpret reads its input: the file, or standard input *)
    in: Files.File;
    r: Files.Rider
  END;

VAR
  opcode: ARRAY 21, 6 OF CHAR;  (* the opcodes' names, for Decode *)

PROCEDURE New*(): Generator;
  VAR g: Generator;
BEGIN NEW(g); g.pc := 1; g.progStart := -1; g.full := FALSE; RETURN g
END New;

(* ---------- code generation ---------- *)

PROCEDURE (g: Generator) Put(x: LONGINT);
BEGIN
  IF g.pc < codeSize THEN g.code[g.pc] := CHR(x MOD 256); INC(g.pc) ELSE g.full := TRUE END
END Put;

(* An instruction op with no operand *)
PROCEDURE (g: Generator) Emit*(op: INTEGER);
BEGIN g.Put(op)
END Emit;

(* An instruction op with the operand val, in two bytes, high first *)
PROCEDURE (g: Generator) Emit2*(op: INTEGER; val: LONGINT);
BEGIN g.Emit(op); g.Put(val DIV 256); g.Put(val)
END Emit2;

(* An instruction op with the operand val, in four bytes, high first *)
PROCEDURE (g: Generator) Emit4*(op: INTEGER; val: LONGINT);
BEGIN
  g.Emit(op); g.Put(ASH(val, -24)); g.Put(ASH(val, -16)); g.Put(ASH(val, -8)); g.Put(val)
END Emit4;

(* Put val in the 2-byte operand at adr *)
PROCEDURE (g: Generator) Patch*(adr: INTEGER; val: LONGINT);
BEGIN
  IF adr + 1 < codeSize THEN
    g.code[adr] := CHR(val DIV 256 MOD 256); g.code[adr + 1] := CHR(val MOD 256)
  END
END Patch;

(* ---------- interpreter ---------- *)

PROCEDURE (g: Generator) Next(): INTEGER;
BEGIN INC(g.pc); RETURN ORD(g.code[g.pc - 1])
END Next;

PROCEDURE (g: Generator) Next2(): INTEGER;
  VAR x, y: INTEGER;
BEGIN
  x := g.Next(); IF x >= 128 THEN DEC(x, 256) END;
  y := g.Next();
  RETURN x * 256 + y
END Next2;

PROCEDURE (g: Generator) Next4(): LONGINT;
  VAR x: LONGINT; i: INTEGER;
BEGIN
  x := g.Next(); IF x >= 128 THEN DEC(x, 256) END;
  FOR i := 1 TO 3 DO x := x * 256 + g.Next() END;
  RETURN x
END Next4;

(* List the code on standard output *)
PROCEDURE (g: Generator) Decode*;
  VAR maxPc, op: INTEGER;
BEGIN
  maxPc := g.pc; g.pc := 1;
  WHILE g.pc < maxPc DO
    op := g.Next();
    Out.Int(g.pc - 1, 3); Out.String(": "); Out.String(opcode[op]); Out.Char(" ");
    CASE op OF
    | const: Out.Int(g.Next4(), 0)
    | load, loadg, sto, stog, call, enter, jmp, fjmp: Out.Int(g.Next2(), 0)
    ELSE
    END;
    Out.Ln
  END
END Decode;

PROCEDURE Error(msg: ARRAY OF CHAR);
BEGIN Err.String("taste: "); Err.String(msg); Err.Ln
END Error;

PROCEDURE (g: Generator) Push(val: LONGINT): BOOLEAN;
BEGIN
  IF g.top >= stackSize THEN Error("stack overflow"); RETURN FALSE END;
  g.stack[g.top] := val; INC(g.top); RETURN TRUE
END Push;

PROCEDURE (g: Generator) Pop(): LONGINT;
BEGIN DEC(g.top); RETURN g.stack[g.top]
END Pop;

(* The next character of the input; 0X at its end *)
PROCEDURE (g: Generator) Char(): CHAR;
  VAR ch: CHAR;
BEGIN
  IF g.in # NIL THEN
    Files.Read(g.r, ch); IF g.r.eof THEN ch := 0X END
  ELSE
    In.Char(ch); IF ~In.Done THEN ch := 0X END
  END;
  RETURN ch
END Char;

(* Read an integer, after anything but a digit or "-"; FALSE at the end *)
PROCEDURE (g: Generator) ReadInt(VAR n: LONGINT): BOOLEAN;
  VAR ch: CHAR; sign: LONGINT;
BEGIN
  REPEAT ch := g.Char() UNTIL (ch >= "0") & (ch <= "9") OR (ch = "-") OR (ch = 0X);
  IF ch = 0X THEN RETURN FALSE END;
  IF ch = "-" THEN sign := -1; ch := g.Char() ELSE sign := 1 END;
  n := 0;
  WHILE (ch >= "0") & (ch <= "9") DO n := 10 * n + ORD(ch) - ORD("0"); ch := g.Char() END;
  n := n * sign;
  RETURN TRUE
END ReadInt;

PROCEDURE Int(b: BOOLEAN): LONGINT;
BEGIN IF b THEN RETURN 1 ELSE RETURN 0 END
END Int;

(* Run the code from progStart, its reads reading in, or standard input
   if in is NIL; FALSE if it stops with an error *)
PROCEDURE (g: Generator) Interpret*(in: Files.File): BOOLEAN;
  VAR val, x: LONGINT; ok: BOOLEAN;
BEGIN
  g.in := in;
  IF in # NIL THEN Files.Set(g.r, in, 0) ELSE In.Open END;
  Out.Ln;
  g.pc := g.progStart; g.stack[0] := 0; g.top := 1; g.bp := 0; ok := TRUE;
  LOOP
    CASE g.Next() OF
    | const: ok := g.Push(g.Next4())
    | load:  ok := g.Push(g.stack[g.bp + g.Next2()])
    | loadg: ok := g.Push(g.globals[g.Next2()])
    | sto:   val := g.Next2(); g.stack[g.bp + val] := g.Pop()
    | stog:  val := g.Next2(); g.globals[val] := g.Pop()
    | add:   ok := g.Push(g.Pop() + g.Pop())
    | sub:   val := g.Pop(); ok := g.Push(g.Pop() - val)
    | div:
        val := g.Pop(); x := g.Pop();
        IF val = 0 THEN Error("division by zero"); RETURN FALSE END;
        IF (x < 0) # (val < 0) THEN ok := g.Push(-(ABS(x) DIV ABS(val)))
        ELSE ok := g.Push(ABS(x) DIV ABS(val))
        END
    | mul:   ok := g.Push(g.Pop() * g.Pop())
    | neg:   ok := g.Push(-g.Pop())
    | equ:   ok := g.Push(Int(g.Pop() = g.Pop()))
    | lss:   val := g.Pop(); ok := g.Push(Int(g.Pop() < val))
    | gtr:   val := g.Pop(); ok := g.Push(Int(g.Pop() > val))
    | jmp:   g.pc := g.Next2()
    | fjmp:  val := g.Next2(); IF g.Pop() = 0 THEN g.pc := SHORT(val) END
    | read:
        IF ~g.ReadInt(val) THEN Error("no number left to read"); RETURN FALSE END;
        ok := g.Push(val)
    | write: Out.Int(g.Pop(), 0); Out.Ln
    | call:  ok := g.Push(g.pc + 2); g.pc := g.Next2()
    | ret:   g.pc := SHORT(g.Pop()); IF g.pc = 0 THEN RETURN TRUE END
    | enter: ok := g.Push(g.bp); g.bp := g.top; INC(g.top, g.Next2())
    | leave: g.top := g.bp; g.bp := SHORT(g.Pop())
    ELSE Error("illegal opcode"); RETURN FALSE
    END;
    IF ~ok THEN RETURN FALSE END
  END
END Interpret;

BEGIN
  opcode[add] := "ADD  "; opcode[sub] := "SUB  "; opcode[mul] := "MUL  ";
  opcode[div] := "DIV  "; opcode[equ] := "EQU  "; opcode[lss] := "LSS  ";
  opcode[gtr] := "GTR  "; opcode[neg] := "NEG  "; opcode[load] := "LOAD ";
  opcode[loadg] := "LOADG"; opcode[sto] := "STO  "; opcode[stog] := "STOG ";
  opcode[const] := "CONST"; opcode[call] := "CALL "; opcode[ret] := "RET  ";
  opcode[enter] := "ENTER"; opcode[leave] := "LEAVE"; opcode[jmp] := "JMP  ";
  opcode[fjmp] := "FJMP "; opcode[read] := "READ "; opcode[write] := "WRITE"
END CodeGen.
