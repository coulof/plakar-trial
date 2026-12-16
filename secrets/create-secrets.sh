#!/bin/sh
# Create or update the two Secrets the pod needs. Prints no secret value.
# Needs: kubectl on the cluster, secrets/stores.yml, and a logged-in local plakar.
set -eu
cd "$(dirname "$0")"
NS=${NS:-plakar}
[ -f stores.yml ] || { echo "secrets/stores.yml is missing, see stores.yml.example" >&2; exit 1; }
plakar login -status | grep -q '^logged in' || { echo "run 'plakar login' first" >&2; exit 1; }

kubectl create secret generic plakar-store -n "$NS" --from-file=stores.yml \
    --dry-run=client -o yaml | kubectl apply -f -

token=$(plakar token create | tr -d '\n')
[ -n "$token" ] || { echo "no token returned" >&2; exit 1; }
printf %s "$token" |
    kubectl create secret generic plakar-token -n "$NS" --from-file=PLAKAR_TOKEN=/dev/stdin \
        --dry-run=client -o yaml | kubectl apply -f -
