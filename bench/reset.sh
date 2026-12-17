#!/bin/bash
# Rebuild bench-1 from the image, so every repetition starts from the same small disk.
. ~/post1-run/bench/lib.sh; LOG=reset.log; : > $B/$LOG
$K delete vm bench-1 -n bench --ignore-not-found --timeout=300s >>$LOG 2>&1 || die "delete vm"
$K delete pvc bench-1-disk-0 -n bench --ignore-not-found --timeout=300s >>$LOG 2>&1 || die "delete pvc"
for i in $(seq 60); do [ -z "$($K get vm,vmi,pvc -n bench -o name 2>/dev/null)" ] && break; sleep 5; done
$K apply -f vm.yaml >>$LOG 2>&1 || die "apply vm"
wait_agent || die "no guest agent"
guest 'set -e; head -c 256M /dev/urandom > rand; seq 100000000 | head -c 256M > text; cp rand rand-copy; head -c 256M /dev/urandom > unique; head -c 256M /dev/urandom > inc; sync' || die "guest write"
vm_stop || die "vm did not stop"
pv=$($K get pvc bench-1-disk-0 -n bench -o jsonpath='{.spec.volumeName}')
say "reset done, allocated $($K get volumes.longhorn.io $pv -n longhorn-system -o jsonpath='{.status.actualSize}' | awk '{printf "%.2f GiB", $1/2^30}')"
