# Benchmark scripts: Plakar `k8s+vm` against Velero block mode

The scripts and results behind the post
[Plakar or Velero to back up Harvester VMs: measured](https://lafabrique.ai/blog/plakar-vs-velero-harvester-vms/).
They ran from a Linux VM next to the cluster, in `~/post1-run/bench`, and they assume the setup of this repository
(a `plakar` pod in the `plakar` namespace with a store named `harvester`) plus Velero v1.19 with the block data mover.
Read them before running them: they delete and recreate the VM `bench-1` in the namespace `bench`.

| File | What it does |
| --- | --- |
| `setup.sh` | Creates the namespace `bench`, the RBAC and the VM `bench-1` (10 GiB disk from a Harvester image, `IMAGE=default/<image>`), writes the test data, stops the VM. It also writes `vm.yaml`. |
| `reset.sh` | Deletes `bench-1` and its disk and rebuilds them from `vm.yaml`, so every repetition starts from a small disk. |
| `rep.sh` | One repetition: a new bucket or prefix per tool, then first backup, unchanged backup, backup after 256 MiB of new data, and a restore, for each tool. Appends to `results.csv`. |
| `run-all.sh` | Five repetitions with the tool order alternating. Stops below 8 GB free or on node pressure. |
| `sample.py` | Samples the memory of the worker pods every 5 s from the kubelet. |
| `lib.sh` | Shared helpers. |

The size of each repository is read with `weed shell fs.du` on a SeaweedFS container, which is specific to my lab.

## Results

- `results.csv`: the five repetitions of the post (`tool,metric,run,value,ok`). Each run also has a `peak_mem_mib`
  row with value 0 and `ok=0`: it is a placeholder, and the real value is the row with `ok=1`.
- `results-first-series.csv`: the first series, kept for the record. Each repetition started from a disk that had been restored,
  so it was fully allocated and Plakar hit its 10 minute helper pod limit (`ok=0` rows).
