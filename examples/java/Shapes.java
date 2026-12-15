// Java 1.4 for javaparse's tests (PLAN.md E13): the declarations that
// -d prints, and the expressions and statements that the resolvers
// tell apart.
package demo.shapes;

import java.util.*;
import java.io.IOException;

public abstract class Shape implements Comparable {
  private static int count = 0, made;
  protected final double[] dims;
  static { count = 0; }
  { made++; }

  public Shape(double[] d) { dims = d; count++; }

  public abstract double area();

  public int compareTo(Object o) {
    double a = area(), b = ((Shape) o).area();
    return a < b ? -1 : a > b ? 1 : 0;
  }

  int[][] grid = new int[3][4];
  int[] list = { 1, 2, 3, };
  String[] names = new String[] { "a", "b" };

  synchronized void statements(Object o) throws IOException {
    outer:
    for (int i = 0, j = 10; i < j; i++, j--) {
      if (i == 5) continue outer;
      else if (i > 7) break outer;
    }
    int k = (int) 3.5 + (int) -2;
    long x = (long) k << 2;
    String s = (String) o;
    boolean t = o instanceof String && !(k >= 3);
    assert k > 0 : "k is positive";
    k += 2; k >>>= 1; k = ~k;
    do { k--; } while (k > 0);
    switch (k) {
      case 0: k = 1; break;
      case 1:
      default: k = 2;
    }
    try { throw new IOException("x"); }
    catch (IOException e) { k = 3; }
    finally { k = 4; }
    synchronized (this) { k = 5; }
    final int z = 9;
  }

  void expressions() {
    Class c = int[].class;
    c = String.class;
    c = void.class;
    c = String[].class;
    Shape.this.statements(null);
    super.toString();
    Iterator it = new ArrayList().iterator();
    Runnable r = new Runnable() {
      public void run() { }
    };
    Square sq = new Square(2);
    Square.Side side = sq.new Side();
    sq.new Side();
    char ch = '\n'; ch = 'A'; ch = '\377';
    float f = 1.5e3f + .5f + 3f + 0x1FL;
    a.b.c.d = 4;
    names[0].length();
    (count)++;
    class Local {
      transient int n;
    }
  }

  interface Visitor {
    int MAX = 10;
    void visit(Shape s);
    Shape[] all() throws IOException;
  }

  static class Square extends Shape {
    Square(double s) { super(new double[] { s }); }
    public double area() { return dims[0] * dims[0]; }
    class Side { }
  }
}
