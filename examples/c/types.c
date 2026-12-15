/* Type names and scopes, which the resolvers ask about (PLAN.md E10) */
#include <stdio.h>
#define N 3

typedef int T, *PT;
typedef struct node { int T; struct node *next; } Node;  /* the member T is not the type's */
enum color { red, green = 2, blue };
T x;
PT px;
static unsigned long counts[10];
int (*handler)(int, char *);
extern int printf(const char *format, ...);

double scale(float f, double d) { return (double) f * d; }

int add(T a, T b)               /* a prototype */
{
  T sum;
  sum = a + b;
  return sum;
}

int old(a, b)                   /* old style */
  int a; char *b;
{
  return a + sizeof(T) + sizeof x + *b;
}

int hide(int T)                 /* the parameter hides the type */
{
  T = T * 2;                    /* T is a variable */
  return T;
}

void blocks(void)
{
  T * p;                        /* T is a type: p is declared */
  {
    int T;                      /* after "int", T is declared */
    T * 2;                      /* T is a variable */
  }
  {
    T T;                        /* the type T, then a variable T */
    T = 1;
  }
  p = (PT) 0;                   /* casts */
  x = (T) 1.5f + (float) 2 + (unsigned) red;
}

int f(int (T));                 /* the parameter is a function of a T */
int g(int (*T));                /* the parameter is a pointer named T */

int statements(void)
{
  Node n;
  int a[N] = {1, 2, 3,};
  int i, s = 0;
  for (i = 0; i < N; i++) {
    switch (a[i]) {
    case 1: s += 1; break;
    default: goto out;
    }
  }
out:
  n.next = 0;
  do s--; while (s > 10);
  if (s) return s; else return -1;
}
