export KUBECONFIG=~/.kube/config-admin
B=~/post1-run/bench; mkdir -p $B/raw; cd $B
K="kubectl --request-timeout=90s"
say(){ echo "$(date -u +%FT%TZ) $*" | tee -a $B/${LOG:-run.log}; }
die(){ say "STOP: $*"; exit 1; }
SSH="ssh -i $B/id -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 -o BatchMode=yes -o LogLevel=ERROR"
agent(){ $K get vmi bench-1 -n bench -o jsonpath='{.status.conditions[?(@.type=="AgentConnected")].status}' 2>/dev/null; }
wait_agent(){ for i in $(seq 200); do [ "$(agent)" = True ] && return 0; sleep 3; done; return 1; }
vm_start(){ $K patch vm bench-1 -n bench --type merge -p '{"spec":{"runStrategy":"RerunOnFailure"}}' >/dev/null && wait_agent; }
vm_stop(){ $K patch vm bench-1 -n bench --type merge -p '{"spec":{"runStrategy":"Halted"}}' >/dev/null || return 1
  for i in $(seq 120); do [ -z "$($K get vmi -n bench -o name 2>/dev/null)" ] && return 0; sleep 3; done; return 1; }
guest(){ local ip
  for i in $(seq 60); do ip=$($K get vmi bench-1 -n bench -o jsonpath='{.status.interfaces[0].ipAddress}'); $SSH bench@$ip true 2>/dev/null && break; sleep 4; done
  $SSH bench@$ip "$@"; }
