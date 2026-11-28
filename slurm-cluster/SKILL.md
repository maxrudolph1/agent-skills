---
name: slurm-cluster
description: Launch, size, throttle and monitor Slurm jobs on the UT mll/ents A40 cluster (slurm-node-001..011). Use whenever submitting sbatch/array jobs, choosing --cpus/--mem/--time/--gres, packing several runs on one GPU, respecting the user's job cap, or checking on running or failed jobs.
---

# Launching jobs on this Slurm cluster

Goal: get the user's runs finished as fast as possible while using as little of the
shared cluster as possible. On this cluster those two goals usually point the same
way. Small, accurate requests start sooner (backfill), fit on partly used nodes, and
cost less fairshare. Cluster facts below were checked on 2026-10-31. Re-check them with
`scripts/cluster_snapshot.sh` before a big launch.

## The job cap (honor system, not enforced)

If the user gives a cap ("at most 16 jobs"), it applies to **every running job the user
has**: each array task counts as one job, and so do the user's interactive `flock`
allocations and any earlier arrays still running. Before submitting:

1. Count what is already running: `squeue -h -u $USER -t R | wc -l`.
2. Throttle each new array so the total stays at or under the cap: `--array=0-N%K`.
   With several arrays, the throttles must add up to the cap minus what is already running.
3. Change a throttle later with `scontrol update JobId=<arrayid> ArrayTaskThrottle=<K>`, for
   example raising it when an earlier array finishes.
4. To get more throughput under a cap, **pack several runs per job** (see Stacking), not
   more jobs.
5. If no cap is given, don't make one up. Use a sensible throttle (around 16–24 GPUs for a
   big sweep) and say in your report what you chose. Ask only if the sweep is large enough
   to take a big share of the 88 GPUs.

Never go over the cap, even briefly (for example, by submitting a new array before an old
one is lowered).

## Cluster facts

| Nodes | Partitions | GPUs | CPUs | RAM | Fair share per GPU |
|---|---|---|---|---|---|
| slurm-node-001..003 | `allnodes`, `ents` | 8× A40 (48 GB) | 80 | 376 GB | 10 CPU / 47 GB |
| slurm-node-004..011 | `allnodes`, `mll` | 8× A40 (48 GB) | 96 | 1 TB | 12 CPU / 125 GB |

- Use `--partition=allnodes` (the default; it covers all 11 nodes). `mll` covers only the
  big-memory nodes. `p-gdurret` is not ours.
- Max walltime is 3 days on every partition. No QOS or per-user limits are enforced.
- Scheduler: `sched/backfill` + `select/cons_tres`, `CR_CORE_MEMORY`. Priority is multifactor
  (fairshare + age + partition). Accurate `--time` lets backfill start the job in gaps.
- **Fairshare is billed on CPUs (`billing=cpu`). GPUs and memory are not counted.** Asking
  for 16 CPUs costs 16× the fairshare of 1 CPU, whatever the job actually uses.
- CPUs are given out in whole cores (hyperthread pairs), so `-c1` becomes 2 CPUs. Ask for
  even numbers.
- **The scarce resource is usually CPUs, not GPUs.** A typical snapshot: node-004 had 4 free
  GPUs and 0 free CPUs, and node-009 had 3 free GPUs and 2 free CPUs. Those GPUs can't be
  used by anyone. A 1-GPU job asking for more than about 10–12 CPUs strands GPUs and waits
  longer to start.
- A40 GPU memory is 48 GB, and there's no MIG or MPS. Several processes can share a GPU
  inside one job.

## Filesystems

| Path | Per-user quota | Size / free (2026-10-31) | Use |
|---|---|---|---|
| `/u/mrudolph` (home, NFS) | **about 20 GB** | 3 TB / 1.3 TB (filesystem, not yours) | code, venvs, small configs |
| `/scratch/cluster/mrudolph` (NFS) = `~/documents` (symlink) | **about 300 GB** | 300 GB / 62 GB | repos |
| `/datastor1`, `/datastor2`, `/datashelf1` (NFS) | none | datastor1 full; datastor2 181 TB, about 100% used (559 GB free on 2026-11-28) | run outputs, checkpoints, big artifacts. Writes can stall badly |
| `/tmp` (node-local) | none | about 24 GB per node, shared with everyone | per-run scratch only |

- **Quotas, not `df`, are the limit on home and `/scratch`.** `df` on `/u/mrudolph` shows TBs
  free on the shared filesystem, but your home quota is about 20 GB. A full quota fails
  writes with `[Errno 122] Disk quota exceeded`. Put run outputs and checkpoints on
  `/datastor2` (or `/datastor1` or `/datashelf1` if they have room), never in home. Before a
  long sweep, estimate its total checkpoint size (checkpoints holding a full replay buffer are
  far bigger than pilot checkpoints) and compare it with the target's quota and free space.
  Hit on 2026-11-27: six air-hockey FB runs writing to `~/air-hockey-rl-runs` all died after
  about 2 h when home hit its quota, and their `afterany` continuations failed immediately on
  the same full disk.
- **NFS write stalls are real.** An afr DrQ+BC run writing wandb and checkpoints straight to
  `/datastor2` ran at 8–10 steps/s instead of about 60. Small-file reads took about 17 s each.
  Fix: run in a node-local dir `/tmp/$USER_${SLURM_JOB_ID}_${SLURM_ARRAY_TASK_ID}`, point
  `WANDB_DIR` there, rsync results to the real store every 10–20 min and at exit, then
  delete the tmp dir (pattern: `afr/launch_scripts/mll/run_local_then_sync.sh`). `/tmp` is
  small, so keep only outputs there, not datasets.
- `/datastor2` is mounted on the `mll` nodes (checked on node-006). BC-IB once found a
  compute node without it. If a job reads from `/datastor*`, check with `ls` first or stage
  the data under `/scratch/cluster/mrudolph` (home is only about 20 GB).

## sbatch gotchas (all hit before)

- **Slurm does not create log directories.** If `--output` points at a directory that doesn't
  exist, the job runs and its stdout/stderr are silently lost (verified with job 115600).
  `mkdir -p` the log dir before `sbatch`. Use a fixed per-sweep dir such as
  `slurm_jobs/<sweep>/%A_%a.out`, not `job_%j/`, which can't be created ahead of time.
- **Submit from, and point every path at, a shared filesystem.** Jobs run on other nodes, so
  task files, scripts and log dirs under node-local `/tmp` don't exist there. A test array
  submitted from `/tmp` came back `COMPLETED 0:0` with no output at all.
- `#SBATCH` lines must come before the first command. Command-line flags override them.
- Activate the env explicitly: `cd <repo> && source .venv/bin/activate` (repos use `uv`, at
  `~/.local/bin/uv`). Don't depend on `.zshrc`/`.bashrc` side effects beyond that.
- Headless rendering: `MUJOCO_GL=egl` works on the A40 nodes (afr). LIBERO/robosuite in
  BC-IB used `MUJOCO_GL=osmesa PYOPENGL_PLATFORM=osmesa`. Use whatever the repo already uses.
- Set `OMP_NUM_THREADS` / `MKL_NUM_THREADS` to the CPUs per run. Otherwise torch/numpy start
  one thread per node core (96) inside a 4-CPU cgroup and thrash.
- Set `PYTHONUNBUFFERED=1` so logs show progress live.
- A data loader with many workers multiplies RAM. An afr pretrain with
  `load_to_memory=True` and 16 workers was OOM-killed at 105 GB. With 4 workers it was fine.
- Index padding: if task files are `task_007.sh`, use `$(printf '%03d' $SLURM_ARRAY_TASK_ID)`.
  An unpadded mismatch once broke a whole array.
- A job that is `COMPLETED` doesn't mean the runs inside it succeeded. A wrapper running
  several commands returns the last command's exit code. Track each run's exit code (the
  template prints `Run finished exit=<rc>` per run) and check for a success marker in the log.
- Array size is at most 1001 tasks. Each job writes its own logs, so for more runs use
  stacking or several arrays.

## Sizing: measure first, then request about 1.3× what you measured

Old defaults in the user's repos (`--cpus-per-task=16 --mem=128GB --time=24:00:00` for
every job) waste a lot. The afr DrQ+BC sweep 101909, after resizing, still requested
6 CPU / 40 GB / 8 h per job of 2 runs and used **2.0 cores, about 20 GB and about 3 h**.
`4 CPU / 28 GB / 5 h` would have fit on more nodes, started sooner and cost a third of the
fairshare.

Procedure for any new kind of job:

1. **Pilot**: submit 1 task (or 2–3 if speed may vary by config) with generous limits.
   For sweeps whose runs differ (model size, dataset), pilot the most expensive config.
2. While it runs, measure the GPU:
   `srun --jobid=<id> --overlap -n1 nvidia-smi --query-gpu=utilization.gpu,memory.used --format=csv`
   and CPU/RAM: `srun --jobid=<id> --overlap -n1 top -bn1 -u $USER | head -20`.
   Check progress speed (steps/s from the log) to estimate total runtime.
3. After it finishes (or for jobs that already finished): `scripts/job_efficiency.sh <jobid>`.
   This gives average busy cores (TotalCPU/Elapsed), peak RSS, and elapsed vs limit.
   There is no `seff` here.
4. Set the requests:
   - `--cpus-per-task` = ceil(busy cores × runs per job) + 1 to 2, rounded to even. Stay at
     or under 12 per GPU (10 on node-001..003) unless measured need is higher.
   - `--mem` = 1.3 × peak RSS × runs per job, rounded up. RSS can grow over a run (replay
     buffers), so use the end-of-run peak, not an early reading.
   - `--time` = 1.5 × measured runtime (2× if runs share a GPU with others or speed varies),
     well under the 3-day max. Too short means TIMEOUT and lost work: 8 tasks of afr array
     85710 died at a 6 h limit. Too long hurts backfill. Long runs should save checkpoints
     and be able to resume.
   - `--gres=gpu:1` per job unless the code really uses several GPUs (most RL / BC code here
     doesn't). Multi-GPU jobs wait for whole free GPUs on one node, which is rare.
   - CPU-only work (rendering, data processing, augmentation) gets **no `--gres`**.

## Stacking runs on one GPU

Many RL/BC runs here use a small share of an A40 (afr DrQ+BC: about 1 core, about 1 GB GPU
memory, 38–64% GPU utilization). Packing R runs into one job:

- multiplies throughput under a job cap by up to R,
- uses 1 GPU instead of R, and leaves CPUs/GPUs free for others.

Rules of thumb: stack when the pilot shows GPU utilization under about 50% and GPU memory
under about 40 GB / R. Expect each run to slow down. 4 DrQ+BC runs on one GPU each ran at
about 34 steps/s versus about 60 alone: 2.3× total throughput. Two per GPU took about 3.2 h
per run versus about 1.75–3.5 h alone. Measure with R=2 before going to R=4. Scale CPU and
memory requests by R. Give each run its own log file, output dir and `/tmp` dir.

`templates/array_stacked.slurm` implements this: a task file with one command per line,
`RUNS_PER_JOB` runs per array task, a log and exit code per run, and a non-zero job exit if
any run fails.

## Launch checklist

1. Smoke test the exact command (1 short epoch / a few thousand steps) on a GPU node: in an
   existing interactive allocation, or as a tiny `--time=00:15:00` job. Never put real load
   on the login node.
2. Pilot and size (above). Include disk: (checkpoint size at full buffer) × (checkpoints kept)
   × (runs), checked against the output filesystem's quota and free space (see Filesystems).
3. Write the task file / generated scripts into the repo (e.g. `launch_scripts/.../sweep_tasks/<sweep>/`)
   so each run can be reproduced and rerun on its own.
4. `mkdir -p` the log dir. Submit with `--array=0-N%K` respecting the cap. Use
   `--dependency=afterok:<id>` (or `afterany`) for pipelines such as pretrain followed by
   finetune, rather than polling.
5. Record in the repo's logbook/experiment notes: job IDs, what each array is, sizes,
   throttle, log paths, how to rerun a failed run.
6. Report to the user: job IDs, number of runs, resources per job, cap usage
   (`running + new ≤ cap`), and expected finish time.

## Monitoring and recovery

- Status: `squeue -u $USER -r` (`-r` lists array tasks); `sacct -j <id> -X -o JobID,State,Elapsed,ExitCode,NodeList`.
- Why pending: the `NODELIST(REASON)` column. `Resources`/`Priority` are normal. If a job
  stays pending while GPUs show free, the CPU or memory request is too large for any node:
  run `scripts/cluster_snapshot.sh` and compare free CPU/memory on nodes with free GPUs.
  Lower the request in place with
  `scontrol update JobId=<id> NumCPUs=<n> MinMemoryNode=<mem> TimeLimit=<t>`.
- Event watcher for long sweeps: `afr/launch_scripts/mll/watch_slurm_jobs.sh <seen_file> <jobids...>`.
  It exits on the first FAILED/OOM/TIMEOUT/NODE_FAIL, on a COMPLETED task with a
  traceback in `.err`, or on a RUNNING task whose log hasn't updated in 30 min. Run it in the
  background (or under a Monitor/loop) and re-arm it after each event. Adjust its `REPO` and
  log paths for other repos.
- Verify success per run, not by job state: grep each run log for the success marker / `exit=0`.
- Failure types: `OUT_OF_MEMORY` → raise `--mem` (or cut workers / batch), `TIMEOUT` → raise
  `--time` or resume from a checkpoint, `NODE_FAIL` → just resubmit. A crash at startup on
  every task means a code or env bug: cancel the array (`scancel <id>`) instead of letting it
  burn through.
- Rerun only failed tasks: `sbatch --array=3,17,42%K ...`. Requeued or resubmitted tasks lose
  age priority. Push them forward with `scontrol top <jobid>_<task>`.
- Cancel only the user's own jobs, and only those this task launched, unless told otherwise.

## Interactive allocations (`flock`)

The user often holds interactive allocations named `flock` (1 A40 / 16 CPU / 128 GB, up to
3 days). The current shell may be running inside one (`$SLURM_JOB_ID`). They count toward
the cap. To run work in another of the user's allocations:

```bash
env -u SLURM_CPU_BIND -u SLURM_CPU_BIND_LIST -u SLURM_CPU_BIND_TYPE -u SLURM_CPUS_PER_TASK \
    -u SLURM_JOB_ID -u SLURM_JOBID -u SLURM_STEP_ID \
  srun --jobid=<alloc> --overlap --cpu-bind=none -n1 <command>
```

Use them for smoke tests and pilots, or a handful of sequential runs
(`afr/launch_scripts/mll/run_on_dev_alloc.sh`) when the user asks. Don't fill the user's
own dev GPU with background work without saying so.

## Helper files in this skill

- `scripts/cluster_snapshot.sh [user]`: free GPU/CPU/memory per node, running jobs per user,
  and the user's running/pending count (for the cap).
- `scripts/job_efficiency.sh <jobid>[,...]`: requested vs used CPU cores, peak RSS, elapsed
  vs limit, for every task of an array.
- `templates/array_stacked.slurm`: array template with runs stacked per GPU, a log and exit
  code per run, and thread caps.
