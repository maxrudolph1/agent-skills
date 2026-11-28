---
name: tacc-vista
description: Work on TACC's Vista cluster (aarch64 Grace / Grace-Hopper nodes, hostnames login*, c6xx-*, i6xx-*). Use when choosing where to store files on Vista ($HOME, $WORK, $SCRATCH quotas), writing or submitting sbatch jobs, picking a partition (gh, gh-dev, gh-shared, gg, gb), or when sbatch "succeeds" from an idev/compute node but no job appears. Also read it before working on another TACC cluster such as Horizon, where the queues differ and must be checked first.
---

# TACC Vista

These facts were checked on 2026-11-28 from compute node `c619-041` (an `idev` session on `gh`).
Re-check them with the commands shown before relying on them. This is **not** the UT mll/ents A40
cluster; for that cluster, use the [`slurm-cluster`](../slurm-cluster/SKILL.md) skill.

## Other TACC clusters (Horizon, Stampede3)

The partitions, limits and node types below are **Vista only**. Vista's GPU nodes are the `gh`
(Grace-Hopper) partitions. **Horizon has different queues, and no agent has worked on it yet**, so
nothing in this skill has been checked there. On Horizon (or any other TACC system):

- Don't reuse Vista partition names (`gh`, `gh-dev`, `gg`, `gb`), limits or `-A` accounts.
- Find out the real setup first: `hostname`, `sinfo -s`,
  `sacctmgr -nP show qos format=name,maxwall,maxtrespu,maxjobspu,maxsubmitpu`,
  `sacctmgr -nP show assoc user=$USER format=account,partition,qos`,
  `scontrol show config | grep -E 'SelectType|PriorityWeight'`, and `nvidia-smi -L` on a compute node.
- Check the quotas again (`quota -s`, `lfs quota -h -u $USER /work`, `echo $WORK $SCRATCH`).
  `$WORK`/Stockyard may be shared across systems, but `$HOME` and `$SCRATCH` belong to each system.
- Test whether `sbatch` works from compute nodes there instead of assuming it does or doesn't.
  Watch for the "not available on compute nodes" notice, which comes with exit status 0.
- Then add a Horizon section (or a `tacc-horizon` skill) to this repo with what you measured
  and the date.

## First: are you on a login node or a compute node?

```bash
hostname            # login1..loginN = login node; c6xx-yyy / i6xx-yyy = compute node
echo $SLURM_JOB_ID  # set = you are inside a job (for example an idev session)
```

Agents on Vista usually run inside an `idev` session on a compute node. That changes what you can do.

## sbatch does not work from compute nodes

Running `sbatch` on a compute node **does not submit anything**. It prints

```
NOTIFICATION: sbatch not available on compute nodes. Use a login node.
```

and **exits with status 0**, so scripts that check `$?` think the submit worked. No job ID is
printed and nothing shows up in `squeue`. The same applies to `sbatch --test-only`.

- You cannot get around this by `ssh login1` from a compute node: login nodes need interactive
  MFA (`Permission denied (keyboard-interactive)`).
- `squeue`, `sinfo`, `scontrol show job` and `sacct` do work from compute nodes, so you can still
  monitor jobs.
- What to do from a compute node: write the job script (and `mkdir -p` its log directory) on a
  shared filesystem (`$WORK` or `$SCRATCH`, never `/tmp`). Then give the user the exact command to
  run from a login node, for example:
  `ssh <user>@vista.tacc.utexas.edu` then `cd /work/.../repo && sbatch jobs/train.slurm`.
  Don't report a job as submitted unless you saw `Submitted batch job <id>` and it is in `squeue`.
- Work that fits inside the current allocation can run directly in the `idev` session (or with
  `srun`/`ibrun` there) without a new job.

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
[the fast start guide](references/fast_start_guide.md), which includes measured scheduler settings,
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
