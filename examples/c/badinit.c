/* A syntax error in an initializer: with C.atg's Continued, "{1, 2}"
   made the parser loop for ever (PLAN.md E10) */
int x[] = {1, 2 3};
