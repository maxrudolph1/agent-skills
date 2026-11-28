# Vista details

Vista-only facts, checked on 2026-11-28 from compute node `c619-041` (an `idev` session on `gh`).
Read [the TACC clusters skill](../SKILL.md) first for what applies to every cluster, including
submitting from compute nodes. Re-check these facts with the commands shown before relying on them.

## Filesystems and quotas

| Variable | Path | Quota (block / files) | Backed up | Notes |
|---|---|---|---|---|
| `$HOME` | `/home1/09312/rudolph` | **~23 GB / 500k files** | yes | NFS. Dotfiles, small configs, scripts. Not for envs, datasets, checkpoints. |
| `$WORK` | `/work/09312/rudolph/vista` | **1 TB / 3M files** | no | Lustre ("Stockyard"). The quota covers all of `$STOCKYARD` = `/work/09312/rudolph`, which is shared with other TACC systems (for example `stampede3/`). Code, conda/venvs, datasets, models. |
| `$SCRATCH` | `/scratch/09312/rudolph` | **no quota** | no | 13 PB NFS. Job outputs, checkpoints, big temporary data. TACC purges files that haven't been accessed in a while (about 10 days on TACC systems), so copy anything you want to keep to `$WORK`. |
| `/tmp` | node-local | ~260 GB per node | no | Deleted when the job ends. Fast per-job scratch. |
| `/dev/shm` | node-local RAM | about half of node RAM | no | Counts against job memory. |

Usage on 2026-11-28: home 7.8 GB, work 760 GB and 2.1M files. **Work is the one close to its
limit**, especially the file count. Avoid many-small-file writes (for example unpacked datasets or
per-step logs) on `$WORK`.

Check quotas (`df` shows the whole filesystem, not your quota):

```bash
quota -s                            # $HOME
lfs quota -h -u $USER /work         # $WORK / $STOCKYARD (blocks and file count)
df -h $SCRATCH                      # $SCRATCH has no per-user quota
```

`~/documents` is a symlink to `/work/09312/rudolph/documents`, so repos under it count against the
`$WORK` quota, not `$HOME`.

## Partitions and limits

All nodes are **aarch64** (ARM Grace CPUs), so x86 wheels and binaries won't run. Use conda/pip
packages built for `linux-aarch64` (miniconda is at `$WORK/miniconda3`).

| Partition | Nodes | Per node | QOS limits per user |
|---|---|---|---|
| `gh` | 576 | 1× GH200 (96 GB HBM), 72 Grace cores, ~116 GB RAM | 2 days max, ≤96 nodes, 20 running / 40 submitted jobs |
| `gh-dev` (default) | 20 | same as `gh` | **2 hours max**, ≤8 nodes, 1 running / 3 submitted jobs |
| `gh-shared` | 50 | same as `gh` (nodes overlap with `gh`) | same QOS as `gh` |
| `gg` | 251 | CPU only, 144 Grace cores (2 sockets) | 2 days max, ≤96 nodes, 20 running / 40 submitted |
| `gb` | 18 | GB200: 144 cores, ~830 GB RAM (check GPUs with `nvidia-smi -L`) | 12 hours max, ≤18 nodes, 2 running / 3 submitted |

Check them with `sinfo -s` and
`sacctmgr -n show qos format=name,maxwall,maxtrespu,maxjobspu,maxsubmitpu`. The default partition
is `gh-dev`, so always pass `-p` for real runs.

- Jobs are charged against an allocation. This user has more than one (`ASC24079`, `ASC26008`), so
  pass `-A <project>` explicitly. Ask the user which one if it isn't clear from the repo.
- Nodes are allocated whole (`SelectType=select/linear`). A job that uses one GPU still pays for
  the whole node, so pack independent runs onto a node rather than requesting more nodes.
- `--mem` and `--gres` are not used. Nodes report no GRES; the GPU is just there on `gh` nodes.

## Minimal sbatch script

```bash
#!/bin/bash
#SBATCH -J train
#SBATCH -p gh                 # gh | gh-dev (<=2h tests) | gg | gb
#SBATCH -A ASC26008           # allocation to charge
#SBATCH -N 1
#SBATCH -n 1
#SBATCH -t 12:00:00           # hh:mm:ss, at most 48:00:00 on gh/gg
#SBATCH -o /scratch/09312/rudolph/logs/%x_%j.out   # directory must already exist
#SBATCH -e /scratch/09312/rudolph/logs/%x_%j.err

set -euo pipefail
export PYTHONUNBUFFERED=1
cd /work/09312/rudolph/documents/<repo>
source .venv/bin/activate      # or: conda activate <env>
python train.py --out "$SCRATCH/runs/$SLURM_JOB_ID"
```

- Slurm does not create the `-o`/`-e` directory. If it is missing, the logs are silently lost,
  so `mkdir -p` it first.
- Test short versions on `gh-dev` first (≤2 h, only 1 running job at a time).
- From a login node: `sbatch job.slurm`. Monitor with `squeue -u $USER`, and cancel with
  `scancel <id>`. For an interactive node, use `idev -p gh -N 1 -t 2:00:00` (from a login node).

## Getting results fast (queue wait + run time)

On a busy Vista, the queue wait is usually longer than the run itself. The full playbook is in
[the fast start guide](fast_start_guide.md), which includes measured scheduler settings,
race-submit and lock scripts, chunking, LPT/dynamic packing, and a wait-time stats script. Its
main rules:

- **Request the shortest safe wall time** (about 1.2× measured, rounded to 10 min). Never ask for
  the 48 h maximum "just in case". Backfill fits short limits into gaps; the tiers that fit most
  easily are ≤2 h > ≤6 h > ≤12 h > 24 h > 48 h.
- **Prefer 1 node.** With whole-node allocation, every extra node is one more gap that has to
  line up. Go multi-node only if scaling is good and `sinfo -s` shows idle nodes.
- **Priority is mostly age** (`PriorityWeightAge` 7000; fairshare and job size barely count). Jobs
  held by `--dependency`/`--begin` build up no age. So chunk long runs (for example 4 × 12 h)
  and submit the chunks **as independent jobs or as an `--array=0-3%1`** that resume from the
  latest checkpoint, not as an `afterok` chain.
- **Never cancel and resubmit a pending job to change it**, because that resets its age. Use
  `scontrol update JobId=<id> TimeLimit=...` (or change the node count or partition) instead.
- **Use CPU-only `gg` for CPU work**; its waits were much shorter than `gh`'s. `-p gh,gb` lets
  Slurm pick whichever partition starts first, as long as the script works on both.
- **Pack many small tasks** into a few 1-node jobs, preferably with a dynamic worker queue or
  TACC's `pylauncher`. This keeps you under the 20 running / 40 submitted limits (each array task
  counts as one job).
- When unsure which shape starts first, **race 2–4 variants** and let the first one to start
  cancel the others. `sbatch --test-only` comparisons also work, but only from a login node.
