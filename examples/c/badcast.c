/* A syntax error after a cast (PLAN.md E10) */
typedef int T;
T h(T t) { t = (T) +; return t; }
