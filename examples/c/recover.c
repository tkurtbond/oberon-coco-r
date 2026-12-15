/* Syntax errors the parser gets back in step after (PLAN.md E14): each
   is reported, and so is a block where a declaration should be */
typedef int T;
int a = 1
int b;
int f(int x, int y)
{
  int i;
  i = x + ;
  if (i > 0 { i = 1; }
  while (i) i--
  for (i = 0; i < 10; i++) y += i;
  return x y;
}
T g(T t) { return t; }
struct S { int a; int b c; };
int h(void) { T * p; p = 0; return 0 }
int k = 3 3;
int m(void); { int j; j = (T) +; return j; }
int last;
