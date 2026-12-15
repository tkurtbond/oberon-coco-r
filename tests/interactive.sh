#!/bin/bash
# interactive.sh calcmain: checks that calcmain, reading standard input,
# reads it a line at a time (PLAN.md E12): it must print the value of
# the first line's expression before the second line is written, and
# the second's when its input ends.
#
# Part of the Oberon port of Coco/R; GPL v2 or later, with the Coco/R
# exceptions: see COPYING and README.md.

coproc CALC { "$1"; }
in=${CALC[1]} out=${CALC[0]} pid=$CALC_PID

echo '1 + 2;' >&"$in"
if read -t 5 -r v <&"$out"; then
  echo "after the first line: $v"
else
  echo "nothing after the first line"; kill "$pid"; exit 1
fi
echo '(4) * 5;' >&"$in"
exec {in}>&-
if read -t 5 -r v <&"$out"; then
  echo "after the second: $v"
else
  echo "nothing after the second line"; kill "$pid"; exit 1
fi
wait "$pid"
echo "status $?"
