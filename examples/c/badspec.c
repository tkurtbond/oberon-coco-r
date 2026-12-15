/* A syntax error in the specifiers: with C.atg's IsDeclarator the
   parser looped for ever at "{" (PLAN.md E10) */
static int { x; }
