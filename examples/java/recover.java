// Errors that javaparse recovers from (PLAN.md E15): each is reported,
// and so is the next.
class Recover {
  int a = ;
  int b c;
  int c = 1 2;
  void f() {
    int x = 1 +;
    x = x * ;
    if (x > ) x = 0;
    x = 1 2;
    return x;
  }
  void g() {
    while x < 3) x++;
    for (int i = 0; i < 3; i++ {
      x--;
    }
  }
  int h( { return 0; }
}
  int stray;
interface I {
  void m() ;;
  int k = ;
}
