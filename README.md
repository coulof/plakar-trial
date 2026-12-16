# plakar-trial

Back up and restore Harvester / SUSE Virtualization VMs with [Plakar](https://www.plakar.io/),
running in a pod in the cluster. Unofficial lab setup.

| File | Role |
| --- | --- |
| `Containerfile`, `build.sh` | Plakar 1.1.8 CLI on `bci-base:16.0`, linux/amd64 |
| `entrypoint.sh` | Pulls the `k8s` and `s3` packages, imports the store, then runs the command |
| `k8s/rbac.yaml` | Namespaces, ServiceAccount, Roles for VM backup and restore |
| `k8s/pod.yaml` | The Plakar pod |
| `secrets/` | Store file example and the script that creates both Secrets |

## Token

Downloading pre-built packages needs a free Plakar account. A pod cannot do a browser
login, so it uses a token
([documentation](https://www.plakar.io/docs/community/v1.1.0/guides/logging-in-to-plakar/#non-interactive-login)).

On a machine with `plakar` installed:

```sh
plakar login -github -no-spawn   # or: plakar login -email you@example.com
plakar login -status             # logged in
```

`secrets/create-secrets.sh` then runs `plakar token create` and stores the result in the
`plakar-token` Secret as `PLAKAR_TOKEN`, without printing it. Each run creates a new token.

The token is a credential for your Plakar account. Anyone who can read Secrets in the
`plakar` namespace can use it. Token lifetime and revocation: not checked.

## Deploy

```sh
kubectl apply -f k8s/rbac.yaml
cp secrets/stores.yml.example secrets/stores.yml   # fill it in
secrets/create-secrets.sh
rm secrets/stores.yml
kubectl apply -f k8s/pod.yaml
kubectl wait --for=condition=Ready pod/plakar -n plakar --timeout=300s
kubectl exec -it plakar -n plakar -- sh
```

In the pod:

```sh
plakar at "@harvester" create        # first time only
plakar at "@harvester" backup k8s+vm:/default/<VM>
plakar at "@harvester" ls
plakar at "@harvester" restore -to k8s+vm:/vms-restore/<VM> <SNAPSHOT_ID>:
```

A restore next to the original VM is refused by Harvester (duplicate MAC address):
extract `<SNAPSHOT_ID>:/vm.yaml`, edit it and apply it yourself.

## Build and push

```sh
./build.sh                       # podman; ENGINE=docker ./build.sh
```

Push needs a GitHub token with `write:packages`:

```sh
gh auth refresh -h github.com -s write:packages
gh auth token | podman login ghcr.io -u <GITHUB_USER> --password-stdin
podman push ghcr.io/coulof/plakar-k8s:1.1.8
```

A new ghcr.io package is private. Make it public in the package settings, or give the pod
an `imagePullSecrets` entry.

## Run Plakar inside the cluster

Backups run from a Linux VM outside the cluster hung every time (9 runs, cause unknown).
From a pod they completed.
