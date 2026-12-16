# AGENTS.md

Lab setup to back up Harvester VMs with the Plakar community CLI from a pod. See `README.md`.

## Rules
- Never commit `secrets/stores.yml`, tokens, keys, passphrases, IPs or internal host names.
  Use `<PLACEHOLDERS>`.
- Never print a secret value. Pipe it, as `secrets/create-secrets.sh` does.
- Pin what was tested: Plakar 1.1.8, `k8s` v1.1.16, `s3` v1.1.14.
- The image is unofficial. Do not name or label it as a PlakarKorp image.

## Context
- The image holds no package: `entrypoint.sh` downloads them with `PLAKAR_TOKEN`.
- `k8s/rbac.yaml` Roles are copied from Plakar's Kubernetes RBAC guide.
- Outside the cluster, backups hung over the port-forward path. Cause unknown.
- Related write-up: the lafabrique.ai blog post on backing up Harvester VMs with Plakar.
