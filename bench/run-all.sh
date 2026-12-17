#!/bin/bash
# Five repetitions, the tool that goes first alternating. Stops at the first broken one.
. ~/post1-run/bench/lib.sh; LOG=all.log; : > $B/$LOG
[ -f results.csv ] && mv results.csv results-trial.csv
for n in 1 2 3 4 5; do
  free=$(df --output=avail -BG $B | tail -1 | tr -dc 0-9); [ $free -ge 8 ] || die "only $free GB free"
  p=$($K get nodes -o json | python3 -c 'import json,sys; print(" ".join(f"{n["metadata"]["name"]}:{c["type"]}" for n in json.load(sys.stdin)["items"] for c in n["status"]["conditions"] if c["type"].endswith("Pressure") and c["status"]=="True"))' 2>&1)
  [ -z "$p" ] || die "node pressure: $p"
  [ $((n % 2)) = 1 ] && order="plakar velero-block" || order="velero-block plakar"
  ./reset.sh >> $B/$LOG 2>&1 || die "reset failed: $(tail -n 1 reset.log)"
  say "r$n start (after reset), order: $order, $free GB free"
  ./rep.sh r$n "$order" > r$n.out 2>&1
  grep -q REPDONE r$n.out || die "r$n did not finish: $(tail -1 r$n.out)"
  say "r$n done"
done
say ALLDONE
