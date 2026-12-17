#!/bin/bash
# One repetition: both tools on the same disk states, each in an empty repository.
# rep.sh ID "plakar velero-block"
. ~/post1-run/bench/lib.sh
R=$1; ORDER=$2; LOG=$R.log; : > $B/$LOG; D=$B/raw/$R; mkdir -p $D; RES=$B/results.csv
[ -f $RES ] || echo "tool,metric,run,value,ok" > $RES
row(){ echo "$1,$2,$R,$3,$4" >> $RES; say "RESULT $1 $2 = $3 ok=$4"; }
mn(){ awk -v a="$1" -v b="$2" 'BEGIN{printf "%.2f", (b-a)/60}'; }
bucket(){ [ $1 = plakar ] && echo /buckets/plakar-bench-$R || echo /buckets/velero-bench/$R; }
# logical bytes under one path, so maintenance of older prefixes does not count
size1(){ printf 'fs.du %s\nexit\n' $1 | sudo -n timeout 90 podman exec -i seaweedfs weed shell 2>/dev/null | grep -o 'logical size:[0-9]*' | cut -d: -f2; }
# read until two values 30 s apart are equal
size(){ local a b; a=$(size1 $1); for i in $(seq 10); do sleep 30; b=$(size1 $1); [ "$a" = "$b" ] && break; a=$b; done; echo ${b:-0}; }
P(){ timeout 2400 kubectl exec plakar -n plakar -- sh -c "plakar $1" </dev/null > $D/$2.raw 2>&1; local rc=$?
  tr '\r' '\n' < $D/$2.raw | sed -E 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | grep -vE '^\s*$' > $D/$2.txt; rm $D/$2.raw; return $rc; }

# empty repositories: a new Plakar bucket and a new Velero prefix
kubectl exec plakar -n plakar -- sh -c "umask 077; sed -e 's/^harvester:/bench-$R:/' -e 's#\(location: s3://[^/]*/\).*#\1plakar-bench-$R#' /etc/plakar/stores.yml > /tmp/bench.yml && plakar store import -config /tmp/bench.yml bench-$R; rc=\$?; rm -f /tmp/bench.yml; exit \$rc" >>$LOG 2>&1 || die "store import"
P "at \"@bench-$R\" create" create || die "plakar create: $(tail -2 $D/create.txt)"
$K get backupstoragelocation default -n velero -o json | python3 -c 'import json,sys; o=json.load(sys.stdin); o["metadata"]={"name":sys.argv[1],"namespace":"velero"}; o.pop("status",None); o["spec"]["default"]=False; o["spec"]["objectStorage"]["prefix"]=sys.argv[1]; print(json.dumps(o))' $R | $K apply -f - >>$LOG 2>&1 || die bsl
for i in $(seq 40); do [ "$($K get backupstoragelocation $R -n velero -o jsonpath='{.status.phase}')" = Available ] && break; sleep 5; done
say "repositories ready"

python3 $B/sample.py > $D/samples.tsv 2>$D/sample.err & SAMPLER=$!; trap 'kill $SAMPLER 2>/dev/null' EXIT

declare -A ID
backup(){ # tool phase [time-metric]
  local tool=$1 ph=$2 before after t0 t1 ok=0
  before=$(size $(bucket $tool)); t0=$(date +%s)
  if [ $tool = plakar ]; then
    P "at \"@bench-$R\" backup k8s+vm:/bench/bench-1" $ph && ok=1
    t1=$(date +%s); ID[$ph]=$(grep -oE '^[0-9a-f]{8}: backup completed' $D/$ph.txt | head -1 | cut -c1-8)
    [ -n "${ID[$ph]}" ] || ok=0
  else
    velero backup create $R-$ph --include-namespaces bench --storage-location $R --snapshot-move-data --data-mover velero-block --wait > $D/velero-$ph.txt 2>&1
    t1=$(date +%s)
    velero backup describe $R-$ph --details > $D/velero-$ph.describe 2>&1
    $K get datauploads -n velero -l velero.io/backup-name=$R-$ph -o json > $D/velero-$ph.du.json
    [ "$($K get backups.velero.io $R-$ph -n velero -o jsonpath='{.status.phase}')" = Completed ] &&
      python3 -c 'import json,sys; i=json.load(open(sys.argv[1]))["items"]; sys.exit(0 if len(i)==1 and i[0]["status"]["phase"]=="Completed" and i[0]["spec"].get("datamover")=="velero-block" else 1)' $D/velero-$ph.du.json && ok=1
  fi
  after=$(size $(bucket $tool))
  echo -e "$tool\t$ph\t$t0\t$t1" >> $D/events.tsv
  if [ -n "$3" ]; then row $tool ${3}_backup_min $(mn $t0 $t1) $ok; else say "$tool $ph: $(mn $t0 $t1) min ok=$ok"; fi
  row $tool ${ph}_added_mb $(awk -v a=$before -v b=$after 'BEGIN{printf "%.1f",(b-a)/1e6}') $ok
}
for t in $ORDER; do backup $t full full; done
for t in $ORDER; do backup $t same; done
vm_start || die "start for change"
guest 'dd if=/dev/urandom of=inc bs=1M count=256 conv=notrunc status=none && sync' || die "guest write"
vm_stop || die "stop after change"
for t in $ORDER; do backup $t incr incr; done

empty(){ $K delete vm bench-1 -n bench --ignore-not-found --timeout=300s >>$LOG 2>&1 || return 1
  $K delete pvc bench-1-disk-0 -n bench --ignore-not-found --timeout=300s >>$LOG 2>&1 || return 1
  for i in $(seq 60); do [ -z "$($K get vm,vmi,pvc -n bench -o name 2>/dev/null)" ] && return 0; sleep 5; done; return 1; }
for tool in $ORDER; do
  empty || die "could not empty bench"
  t0=$(date +%s); ok=0
  if [ $tool = plakar ]; then
    P "at \"@bench-$R\" restore -to k8s+vm:/bench/bench-1 ${ID[incr]}:" restore && ok=1
  else
    velero restore create $R-restore --from-backup $R-incr --wait > $D/velero-restore.txt 2>&1
    velero restore describe $R-restore --details > $D/velero-restore.describe 2>&1
    [ "$($K get restores.velero.io $R-restore -n velero -o jsonpath='{.status.phase}')" = Completed ] && ok=1
  fi
  say "$tool restore command: $(( $(date +%s)-t0 )) s ok=$ok"
  vm_start || ok=0
  pv=$($K get pvc bench-1-disk-0 -n bench -o jsonpath='{.spec.volumeName}'); row $tool restored_gib $($K get volumes.longhorn.io $pv -n longhorn-system -o jsonpath='{.status.actualSize}' | awk '{printf "%.2f", $1/2^30}') $ok
  t1=$(date +%s); echo -e "$tool\trestore\t$t0\t$t1" >> $D/events.tsv
  row $tool restore_min $(mn $t0 $t1) $ok
  vm_stop || die "stop after $tool restore"
done

kill $SAMPLER
python3 - $D $R >> $RES 2>>$B/$LOG <<'PY'
import sys, collections
d, R = sys.argv[1:3]
samples = [l.rstrip('\n').split('\t') for l in open(f'{d}/samples.tsv')]

def worker(tool, ns, pod):
    if tool == 'plakar':
        return (ns, pod) == ('plakar', 'plakar') or (ns == 'bench' and pod.startswith('plakar-'))
    return ns == 'velero' and pod.startswith(f'{R}-')

for line in open(f'{d}/events.tsv'):
    tool, phase, t0, t1 = line.split()
    if phase != 'full':
        continue
    total, pods = collections.Counter(), set()
    for t, node, ns, pod, mem, cpu in samples:
        if int(t0) <= int(t) <= int(t1) and mem and worker(tool, ns, pod):
            total[t] += int(mem)
            pods.add(f'{ns}/{pod}@{node}')
    print(f'{tool},peak_mem_mib,{R},{max(total.values(), default=0) / 2**20:.1f},{int(bool(total))}')
    print(f'# {tool}: {len(total)} samples, pods {sorted(pods)}', file=sys.stderr)
PY
grep peak_mem $RES | tee -a $LOG
say REPDONE
