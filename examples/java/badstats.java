class Stats {
  void m(Stats a) {
    x + 1;
    3;
    (x);
    x;
    a.m(a).x;
    new Stats().x;
    (Stats) a.m(a);
    a.m(a)[0];
    b ? m(a) : m(a);
    x = 2;
    a.m(a);
    x++;
  }
}
