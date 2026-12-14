---
name: tacc-clusters
description: Work on the TACC clusters this user runs on — Vista, Stampede3 and Horizon (hostnames *.vista/stampede3/horizon.tacc.utexas.edu, login*, c6xx-*, i6xx-*). Use for shared TACC terminal preferences (including Lonestar6 / ls6), choosing where to store files ($HOME, $WORK, $SCRATCH quotas), writing or submitting sbatch jobs, picking a partition or queue, minimizing queue wait, or when sbatch "succeeds" from an idev/compute node but no job appears.
---

# TACC clusters (Vista, Stampede3, Horizon)

The user runs jobs on three TACC systems. They share TACC conventions (`$HOME`/`$WORK`/`$SCRATCH`,
Slurm, `idev`, login nodes that need MFA) but **each has its own partitions, limits, hardware and
`$HOME`/`$SCRATCH`**. Never carry partition names or limits from one cluster to another. This is
**not** the UT mll/ents A40 cluster; for that, use the [`slurm-cluster`](../slurm-cluster/SKILL.md) skill.

| Cluster | Status of these notes | Details |
|---|---|---|
| **Vista** | Checked on 2026-11-28 | [references/vista.md](references/vista.md): quotas, `gh`/`gh-dev`/`gg`/`gb` partitions, sbatch template, fast-start rules |
| **Stampede3** | **Not checked yet** | The user has a `stampede3/` directory under the shared `$STOCKYARD`. TACC's public docs list x86 CPU queues (`skx`, `icx`, `spr`) and GPU queues (`h100`, `pvc`). Verify them before using them. |
| **Horizon** | **Not checked yet; no agent has worked on it** | Its queues differ from Vista's. Find out everything below before submitting. |

## Terminal preferences

Keep Bash and Zsh preferences in [shell/terminal.sh](../shell/terminal.sh). Source it near the end of each interactive startup file as shown in the [setup instructions](../README.md#optional-terminal-settings). Keep cluster-specific paths and queue shortcuts scoped to their system. Lonestar6 uses the Vista prompt layout and its own A100 queues.

## 1. Which cluster and which kind of node are you on?

```bash
hostname -f         # e.g. c619-041.vista.tacc.utexas.edu -> Vista; login* = login node
echo $SLURM_JOB_ID  # set = you are inside a job (for example an idev session)
uname -m            # aarch64 on Vista; check on the others before installing binaries or wheels
```

Agents usually run inside an `idev` session on a compute node. That changes what you can do.

## 2. Submitting jobs from a compute node

**User preference (Vista, Stampede3, Horizon):** when the user asks you to "launch" or "submit"
something via `sbatch` and you're on a compute node, the user already knows you can't submit it from
there. Don't try `sbatch`, don't try `ssh login1`, and don't explain why it won't work. Get the
job script and log dir ready on `$WORK`/`$SCRATCH`, then give the user a short, copy-pasteable
command to run on the login node (`cd <abs path> && sbatch <script>`, plus any `--export`/flags).
If you're actually on a login node (`hostname` starts with `login`), just submit it.

**On Vista (checked), `sbatch` does not work from compute nodes.** It prints

```
NOTIFICATION: sbatch not available on compute nodes. Use a login node.
```

and **exits with status 0**. No job ID is printed and nothing appears in `squeue`; the same goes
for `sbatch --test-only`. On Stampede3 and Horizon, test this before relying on it. Assume the same
behavior until you've seen `Submitted batch job <id>`.

- `ssh login1` from a compute node doesn't work around it: login nodes need interactive MFA
  (`Permission denied (keyboard-interactive)`).
- `squeue`, `sinfo`, `scontrol show job` and `sacct` work from compute nodes, so monitoring is fine.
- What to do instead: write the job script on a shared filesystem (`$WORK` or `$SCRATCH`, never
  `/tmp`) and `mkdir -p` its log directory. Then give the user the exact commands to run on a login
  node, e.g. `ssh <user>@vista.tacc.utexas.edu`, then `cd /work/.../repo && sbatch jobs/train.slurm`.
- Never report a job as submitted unless you saw its job ID and it shows up in `squeue`.
- Work that fits in the current allocation can run directly in the `idev` session (`srun`/`ibrun`).

## 3. Filesystems (common to all TACC clusters)

- **`$WORK` is Stockyard, shared across all TACC systems.** On Vista, `lfs quota` reported 1 TB and
  3M files for all of `/work/09312/rudolph`, which includes `vista/`, `stampede3/` and the shared
  `documents/`. Whatever you write to `$WORK` from Stampede3 or Horizon counts against the same quota.
  On 2026-11-28, usage was already 760 GB and 2.1M files.
- **`$HOME` and `$SCRATCH` belong to each system**, so their quotas and contents differ per cluster.
  `$SCRATCH` usually has no quota, but TACC purges files that haven't been accessed for a while.
  Copy anything you want to keep to `$WORK`.
- Check on each cluster (`df` shows the whole filesystem, not your quota):
  `quota -s` (home), `lfs quota -h -u $USER /work` (Stockyard), `echo $HOME $WORK $SCRATCH`.
- Slurm does not create `-o`/`-e` log directories. If one is missing, the logs are silently lost.

## 4. On a cluster that isn't documented yet (Stampede3, Horizon)

Check before you submit, then write down what you found:

```bash
hostname -f; uname -m
sinfo -s                                                       # partitions / queues
sacctmgr -nP show qos format=name,maxwall,maxtrespu,maxjobspu,maxsubmitpu
sacctmgr -nP show assoc user=$USER format=account,partition,qos  # allocations for -A
scontrol show config | grep -E 'SelectType|PriorityWeight|SchedulerType'
scontrol show partition <p> | grep -E 'QoS|MaxTime|Default'
quota -s; lfs quota -h -u $USER /work; echo $WORK $SCRATCH
nvidia-smi -L                                                  # on a compute node
sbatch --test-only -p <p> -N1 -t 00:10:00 --wrap=true; echo rc=$?   # from compute node: blocked?
```

Then add `references/<cluster>.md` next to [references/vista.md](references/vista.md), with the
check date, and update the table above. Most of the scheduling advice in the
[fast start guide](references/fast_start_guide.md) carries over to any Slurm system: short
limits, fewer nodes, priority from age rather than dependencies, racing, and packing. Its numbers
are Vista-only.
