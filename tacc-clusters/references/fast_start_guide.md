# Getting a Slurm job done as fast as possible (Vista / Stampede3)

**Goal:** keep *time-to-result* = **queue wait + run time** as small as possible. It is not about making the job itself run fast. On a busy machine the wait is usually the larger term, so most of this guide is about the wait.

Everything marked **[Vista, measured 2026-10-31]** was read from the live scheduler (`scontrol show config`, `sacctmgr show qos`, `sinfo`, `sprio`). Policies change, so re-check them with the commands in §8. Stampede3 uses the same mechanisms, but its numbers were not checked (see §9).

---

## 0. TL;DR decision procedure

1. **Work out how big the job is:** total node-hours `W`, the time it needs at 1 node `T1`, and how well it scales to `N` nodes (`T_N`).
2. **Ask for as little wall time as safely possible.** The limit you request is the main thing that decides whether the job can backfill into gaps. Use about 1.2× the measured runtime, never the 48 h maximum "just in case".
3. **Use 1 node unless scaling clearly pays off.** Vista allocates whole nodes (`select/linear`), and backfill fits a job only where *all* N nodes are free at once. A 2-node job needs two gaps that line up.
4. **If the job is long, checkpoint it and split it into chunks** (for example 4 × 12 h instead of 1 × 48 h). Submit the chunks as **independent jobs that resume from the latest checkpoint**, not as an `afterok` chain (see §5.3 for why).
5. **If you have many small tasks, pack them** into fewer, fuller node-jobs (§6). This keeps you under the per-user job limits and makes each job's time limit tighter.
6. **When you're unsure which shape starts first, race them** (§4). Submit 2–4 variants of the same job. The first one to start takes a lock and cancels the others.
7. **Log what happens** (§7) so the next decision uses data instead of guesses.

---

## 1. How the Vista scheduler actually picks jobs  **[Vista, measured]**

| Setting | Value | What it means for you |
|---|---|---|
| `SchedulerType` | `sched/backfill` | Lower-priority jobs can jump ahead **if they fit in a gap without delaying any higher-priority job's reserved start time**. This is the main lever you control. |
| `SelectType` | `select/linear` | **Whole nodes only.** A 1-GPU, 4-core job still takes the full node. Packing several tasks into one node is up to you (§6). |
| `bf_window` | 2880 min (2 days) | Backfill plans 2 days ahead, which covers the longest allowed job. |
| `bf_resolution` | 600 s | Backfill works on a 10-minute grid. Trimming a limit by 3 min does nothing; trimming it by 30 min can. |
| `bf_max_job_test` / `bf_continue` | 3000 / on | The queue is short enough that your job will be considered. |
| `PriorityWeightAge` | **7000** (max at `PriorityMaxAge`=14 d) | **The biggest priority term.** Priority mostly comes down to how long you have been *eligible*. A job gains about 500 priority per day of waiting. |
| `PriorityWeightPartition` | 3000 | The same for gh/gg/gh-dev/gb (all `PriorityJobFactor=3`, so each gets 1500). It doesn't separate partitions. |
| `PriorityWeightQOS` | 4000 | 0 for normal QOSes. |
| `PriorityWeightFairShare` | 1000 | Small (your jobs show about 25). |
| `PriorityWeightJobSize` | 100, `PriorityFavorSmall=No` | **Close to zero.** More nodes doesn't change your priority much in either direction. The cost of asking for more nodes is only that the request is **harder to fit**. |
| `OverTimeLimit` | 0 | When the time limit hits, the job is killed immediately (after `KillWait`=30 s). Leave a margin and checkpoint. |

Per-user QOS limits (`sacctmgr show qos`):

| Partition | QOS | Max wall | Max nodes/user | Max running jobs | Max submitted jobs |
|---|---|---|---|---|---|
| `gh` (GH200: 72 cores + 1 H200-class GPU per node) | qgh | 48 h | 96 | 20 | 40 |
| `gg` (Grace-Grace CPU only, 144 cores) | qgg | 48 h | 96 | 20 | 40 |
| `gh-dev` | qdevelopment | 2 h | 8 | **1** | 3 |
| `gb` (GB200, 144 cores; check GPUs with `nvidia-smi`) | qgb | 12 h | 18 | 2 | 3 |

Each **array task counts as a job** toward these limits. An array of 30 tasks on `gh` can only run 20 at once, and with other jobs pending you can hit the 40-submitted cap.

**The practical consequence:** you can't do much about priority. It is mostly your wait time. You *can* control **how easy your job is to fit**: fewer nodes, a shorter limit, and the right partition.

---

## 2. Profile the job before you size it

Measure these on a short dev run (`gh-dev`, or `idev -p gh-dev -t 0:30:00`):

| Quantity | How to get it |
|---|---|
| Throughput per node (steps/s, samples/s) | Run about 5 minutes after warmup and read your logs |
| Startup overhead `S` (env setup, data staging, compile, first batch) | Timestamp at script start vs. first training step |
| Scaling efficiency `E_N = T1 / (N · T_N)` | Run 1 node and 2 nodes for the same number of steps |
| Checkpoint cost and restart cost | Time one save and one resume |
| GPU/CPU utilisation of one task | `nvidia-smi dmon -s um`, `top`. If one task uses less than about 50% of a GPU, packing (§6) pays off |

Then for a job of total work `W` node-hours:

```
run_time(N)  ≈ S + W / (N · E_N)
time_limit   = ceil_to_10min( 1.15 · run_time(N) + checkpoint_margin )
```

**Rule of thumb for 1 vs N nodes.** Going to N nodes saves `run_time(1) − run_time(N)` of run time and **costs** `wait(N) − wait(1)` of extra queue time. On a busy machine the 1-node wait is usually much shorter, because 1-node requests make up most of the queue (when measured, 299 of about 500 pending `gh` jobs were 1-node) and are what backfill fits most easily. Measure it (§4, §7) rather than assuming, especially when the machine is quiet (`sinfo -s` shows idle nodes), when multi-node may start just as quickly.

---

## 3. Levers, ordered by impact

### 3.1 Wall-time limit (biggest lever)
- Backfill fits a job into a gap only if `your_limit ≤ gap length`. Gaps open whenever a running job ends earlier than its *limit*, which happens all the time.
- Common limits in the `gh` queue when measured: 48 h (116 jobs), 24 h (60), 1:15 (40), 10 h (37), 12 h (30). **A short limit puts you in a much less crowded part of the backfill search.**
- Rough ordering of how easily jobs fit: `≤2 h` > `≤6 h` > `≤12 h` > `24 h` > `48 h`. The sweet spot is usually the **shortest limit that still gets a useful chunk of work done between checkpoints**.

### 3.2 Node count
- With `select/linear` plus backfill, each extra node is one more gap that has to line up at the same time. Prefer **1 node × longer** over **N nodes × shorter**, unless E_N is high *and* the machine has idle nodes.
- If you do go multi-node, **2 and 4 nodes** fit much more easily than 8+.

### 3.3 Partition
- Use the cheapest partition that can do the work:
  - CPU-only work (data processing, eval without a GPU) goes to **`gg`**. When the user's past jobs were checked, `gg` 1-node/48 h waits were about 6–9 h, while `gh` waits were about 16–24 h. A different user pool means a different queue.
  - Anything ≤ 2 h on 1–8 nodes can use **`gh-dev`**, but you may only have **one running** there, and dev waits were sometimes longer than expected (1.5–9 h observed). Race it against `gh` (§4) instead of relying on it.
  - **`gb`** is small (18 nodes), with a 12 h max and 2 running jobs. Worth racing if your code runs there.
- A job can list several partitions, `#SBATCH -p gh,gb`, and Slurm starts it in whichever one it can start in first. Only do this if the script works in all of them, so check the arch, venv, and GPU count at runtime.

### 3.4 Eligibility time (age)
- Age only builds up while a job is **eligible**. A job held by `--dependency` or `--begin` builds up **nothing**. A long `afterok` chain therefore restarts its age from zero at every link.
- To keep age building, **submit early, as independent jobs**, and make the job logic itself enforce ordering (§5.3).

### 3.5 Things that don't help (here)
- Asking for fewer cores or less memory: the whole node is allocated anyway.
- `--nice`: it only lowers priority.
- Re-submitting a pending job: this resets age. **Never cancel and resubmit just to change something.** Use `scontrol update JobId=<id> TimeLimit=08:00:00` instead. You can lower the limit, the node count and the partition of a *pending* job, and the job keeps its age.

---

## 4. Empirically testing which configuration starts first

### 4.1 Cheap estimate: `sbatch --test-only` (login node only)
This asks the scheduler when the job *would* start, without submitting it. The estimate assumes current jobs run to their limits, so it is pessimistic and noisy. It is still useful for **comparing** shapes side by side at a single moment.

```bash
# run on a LOGIN node (sbatch is blocked on compute nodes)
for cfg in "gh 1 48:00:00" "gh 1 12:00:00" "gh 1 04:00:00" "gh 2 06:00:00" \
           "gh 4 03:00:00" "gg 1 12:00:00" "gh-dev 1 02:00:00" "gb 1 12:00:00"; do
  set -- $cfg
  est=$(sbatch --test-only -p $1 -N $2 -n $2 -t $3 -A <ALLOC> --wrap=true 2>&1 \
        | grep -oE 'start at [^ ]+' )
  printf '%-8s N=%-2s t=%-9s  %s\n' $1 $2 $3 "$est"
done
```

`squeue --start -u $USER` shows backfill's estimate for jobs you have *already* submitted. It shows `N/A` until backfill has planned the job, which can take a few minutes.

### 4.2 Reliable answer: race several shapes, keep the winner
Submit the **same job** in several shapes. The first one to start takes an atomic lock (`mkdir` is atomic on Lustre/NFS) and cancels its siblings. The losers lose nothing, because they never ran.

`race_submit.sh` (run on a login node):
```bash
#!/bin/bash
# usage: race_submit.sh <name> <job_script.sbatch> "<sbatch opts 1>" "<sbatch opts 2>" ...
# job_script must call:  source race_lock.sh   as its first line after #SBATCH headers
set -euo pipefail
name=$1; script=$2; shift 2
race_dir=$SCRATCH/races/$name.$(date +%s); mkdir -p "$race_dir"
ids=()
for opts in "$@"; do
  id=$(sbatch --parsable $opts --job-name="race_$name" \
       --export=ALL,RACE_DIR="$race_dir" "$script")
  ids+=("$id"); echo "$id  $opts" | tee -a "$race_dir/variants.txt"
done
echo "${ids[*]}" > "$race_dir/ids"
echo "race dir: $race_dir"
```

`race_lock.sh` (sourced at the top of the job script):
```bash
# first variant to start wins; others exit immediately and the loser jobs get cancelled
if [[ -n "${RACE_DIR:-}" ]]; then
  if mkdir "$RACE_DIR/winner" 2>/dev/null; then
    echo "$SLURM_JOB_ID $SLURM_JOB_PARTITION N=$SLURM_NNODES $(date -Is)" > "$RACE_DIR/winner/info"
    for id in $(cat "$RACE_DIR/ids"); do
      [[ $id != "$SLURM_JOB_ID" ]] && scancel "$id" 2>/dev/null || true
    done
  else
    echo "lost race to $(cat $RACE_DIR/winner/info)"; exit 0
  fi
fi
```
`scancel` works from compute nodes even though `sbatch` doesn't. If it didn't, the losers would still exit at once via the `else` branch.

Example: does 1×12 h, 2×6 h, or `gb` start first?
```bash
race_submit.sh train_v3 train.sbatch \
  "-p gh -N 1 -t 12:00:00" \
  "-p gh -N 2 -t 06:30:00" \
  "-p gb -N 1 -t 12:00:00"
```
The job script has to adapt to whatever it was given. Read `$SLURM_NNODES` and `$SLURM_JOB_PARTITION` and scale the steps or launcher to match (§5.2).

Etiquette and limits: every variant counts toward *max submitted* (40 on gh/gg, 3 on gh-dev/gb). Keep a race to 2–4 variants, and don't race dozens of jobs at a time. Losers that never start cost no SUs.

### 4.3 Controlled probing (to learn the queue, not to run work)
To build intuition about the current queue, race **tiny probe jobs** (`--wrap="date"`, `-t 0:10:00` vs. the real limit, etc.) and record the wait (§7). Short probes backfill almost immediately. **A probe only predicts the wait for the limit it actually requested**, so give the probe the same limit and node count as the real job.

---

## 5. Long jobs: chunking and checkpointing

### 5.1 Why chunk
A 48 h request needs a 48 h gap, or a wait until enough jobs have drained. Four 12 h requests each need only a 12 h gap. Chunking costs `restart_cost × (#chunks − 1)` and often saves many hours of queue time.

Choose the chunk length `C` from the menu in §3.1 (for example 12 h or 6 h) so that `restart_cost / C < ~3%`.

### 5.2 Make the job script shape-agnostic
```bash
# inside the sbatch script
# limit in seconds, read from Slurm so the same script works for any -t
LIMIT_SECONDS=$(squeue -h -j $SLURM_JOB_ID -o %l | awk -F'[-:]' \
  '{n=NF; s=$n+60*$(n-1); if(n>=3) s+=3600*$(n-2); if(n==4) s+=86400*$1; print s}')
python train.py --resume latest \
  --stop-after-seconds $(( LIMIT_SECONDS - 15*60 ))  # leave 15 min to checkpoint
```
Have the trainer **save a checkpoint and exit cleanly** before the limit. Alternatively, catch a signal: `#SBATCH --signal=B:USR1@600` makes Slurm send `USR1` to the batch shell 10 minutes before the limit, and you `trap` it to trigger a checkpoint.

### 5.3 Submitting the chunks
**Avoid** `sbatch --dependency=afterok:$prev` for all chunks. Each link builds up no age until the previous link ends, so every chunk queues from scratch.

**Better:** submit all K chunks **at once as independent jobs** (or as an array `--array=0-3%1`). Make them safe to run in any order:
- Each chunk takes a lock on start (`mkdir $RUN/lock || exit 0`), resumes from the latest checkpoint, and removes the lock when it ends (`trap 'rmdir $RUN/lock' EXIT`).
- If the run is already finished (`$RUN/DONE` exists), the chunk exits immediately.
- With `%1` on an array, Slurm runs only one task at a time, but the pending tasks **still accrue age** (array throttling is not a dependency). This is usually the simplest correct option.

`--dependency=singleton` (one job with this name at a time) is an alternative, but it also holds the jobs, so they build up no age either. Prefer `%1` or the lock pattern.

---

## 6. Packing many tasks into few jobs

Because nodes are allocated whole (`select/linear`), packing is **your** job. Pack when:
- tasks use well under a full node (for example small GPU models, evals, CPU preprocessing), or
- you have more tasks than the per-user running/submitted limits allow (20/40 on gh/gg), or
- task runtimes differ a lot, so a separate job per task wastes time and queue slots.

### 6.1 How many tasks per node
- **gh** (1 GPU, 72 cores, about 96 GB LPDDR + GPU HBM): put `k` processes on the one GPU while `k × GPU_mem_per_task < ~90%` of HBM **and** throughput still improves. Measure `k = 1, 2, 4`. Set `CUDA_MPS` (start `nvidia-cuda-mps-control -d`) for k ≥ 2 if the tasks launch many small kernels. Pin CPUs: `taskset -c $((i*72/k))-$(((i+1)*72/k-1))`.
- **gg** (144 cores, no GPU): `k = 144 / cores_per_task`. Watch memory.
- **gb**: check the GPU count (`nvidia-smi -L`) and give each task one GPU with `CUDA_VISIBLE_DEVICES`.

### 6.2 Static packing for known durations (LPT bin-packing)
This assigns tasks with estimated durations to `S = nodes × k` slots so that the **longest slot** (the makespan, which sets the time limit) is as short as possible. Longest-Processing-Time-first greedy gets within 4/3 of optimal and is good enough in practice.

`pack.py`:
```python
#!/usr/bin/env python3
"""LPT-pack tasks into slots.  input: tasks.tsv with  <est_minutes>\t<command>
usage: pack.py tasks.tsv --slots 8 [--margin 1.2]  -> writes slot_<i>.sh, prints time limit"""
import argparse, heapq, math
ap = argparse.ArgumentParser(); ap.add_argument("tasks"); ap.add_argument("--slots", type=int, required=True)
ap.add_argument("--margin", type=float, default=1.2); a = ap.parse_args()
tasks = [l.rstrip("\n").split("\t", 1) for l in open(a.tasks) if l.strip() and not l.startswith("#")]
tasks = sorted(((float(m), c) for m, c in tasks), reverse=True)
heap = [(0.0, i, []) for i in range(a.slots)]; heapq.heapify(heap)
for m, c in tasks:
    load, i, cmds = heapq.heappop(heap); cmds.append(c); heapq.heappush(heap, (load + m, i, cmds))
for load, i, cmds in sorted(heap, key=lambda x: x[1]):
    open(f"slot_{i}.sh", "w").write("set -x\n" + "\n".join(cmds) + "\n")
    print(f"slot {i}: {load:7.1f} min, {len(cmds)} tasks")
mk = max(l for l, _, _ in heap); lim = math.ceil(mk * a.margin / 10) * 10
print(f"makespan {mk:.0f} min -> request -t {lim // 60:02d}:{lim % 60:02d}:00")
```

How to choose `S` (and from it the node count) by trying a few values:
- Total work `ΣT`. With S slots the makespan is ≥ `max(ΣT / S, longest task)`.
- Once the makespan is down to the **longest single task**, more slots don't help. Stop there.
- Otherwise choose `S` so the makespan lands on a backfill-friendly limit (§3.1). For example, choose 2 nodes × 4 slots giving a 5.5 h makespan (`-t 06:30:00`) over 1 node giving 11 h (`-t 13:00:00`), but only if a race (§4) shows that 2-node 6.5 h starts no later than 1-node 13 h.
- **Good default:** several **1-node jobs**, each running a packed set of tasks, rather than one N-node job. Each 1-node job backfills on its own and starts as soon as it fits.

### 6.3 Dynamic packing (unknown or noisy durations) — preferred
Workers pull from a shared queue, so fast slots take more tasks. There's no need to estimate durations, and an early failure doesn't leave a slot idle.

Minimal, file-lock based. It works within one node or across several nodes and jobs:
```bash
# tasks.txt: one command per line.  Each worker claims lines atomically via mkdir.
worker() {
  local n=0
  while IFS= read -r cmd; do
    n=$((n+1))
    mkdir "$Q/claim.$n" 2>/dev/null || continue          # someone else has it
    [[ -e "$Q/done.$n" ]] && continue
    if bash -c "$cmd" > "$Q/log.$n" 2>&1; then touch "$Q/done.$n"; else rmdir "$Q/claim.$n"; fi
    # stop taking new tasks if < 1.2x a typical task remains in the job
    (( $(squeue -h -j $SLURM_JOB_ID -o %L | awk -F'[-:]' '{s=0;for(i=1;i<=NF;i++)s=s*60+$i;print s}') < MIN_LEFT )) && break
  done < "$Q/tasks.txt"
}
export Q=$SCRATCH/queues/myq MIN_LEFT=3600
for i in $(seq 0 $((K-1))); do CUDA_VISIBLE_DEVICES=... worker & done; wait
```
(The `%L` parsing above is approximate for `D-HH:MM:SS`. A cleaner way is to record `$SECONDS` at job start and compare it with the limit you passed in.)

With this pattern you can **submit several independent 1-node jobs against the same queue**. Whichever start first drain the queue, and later ones exit if nothing is left. This combines the racing idea (§4) with packing: you get parallelism when the machine has room and sequential progress when it doesn't. Tasks that are claimed but unfinished when a job is killed keep their `claim.N` without `done.N`. Re-run them by deleting stale claims (`for c in claim.*; do [[ -e done.${c#claim.} ]] || rmdir $c; done`) before resubmitting.

For larger task farms, TACC ships **pylauncher** (`module load pylauncher`, available as 4.6 and 5.3.1 on Vista). It does dynamic scheduling across all cores/GPUs of a multi-node job, e.g. `pylauncher.ClassicLauncher("tasks.txt", cores=4)` or `GPULauncher`.

### 6.4 Mixing long and short tasks
- **Put long tasks in their own jobs**, then pack the short ones around them. Packing one 10 h task with forty 10 min tasks into one job forces the whole job to request 10 h.
- **Group tasks into duration tiers** that match the backfill menu (≤2 h, ≤6 h, ≤12 h, ≤24 h) and submit one packed job per tier. The short tiers start (and finish) quickly, while the long tier waits for its larger gap.
- Run the short tiers **first** when possible. Fast feedback catches bugs before the long tier starts.

---

## 7. Measure your own wait times (and keep doing it)

`wait_stats.sh` prints the wait (start − eligible) per partition, node count and limit for your recent jobs. `eligible` excludes time spent held by dependencies.
```bash
#!/bin/bash
# usage: wait_stats.sh [days=30]
d=${1:-30}
sacct -u $USER -S now-${d}days -X -n -P \
  -o jobid,partition,nnodes,timelimit,eligible,start,state |
awk -F'|' '$6!="Unknown" && $5!="Unknown" && $6!="None" {
  cmd="date -d " $5 " +%s"; cmd|getline e; close(cmd)
  cmd="date -d " $6 " +%s"; cmd|getline s; close(cmd)
  key=$2" N="$3" t="$4; w=(s-e)/3600; n[key]++; tot[key]+=w; if(w>mx[key])mx[key]=w
} END { printf "%-32s %4s %8s %8s\n","partition/nodes/limit","n","mean_h","max_h"
        for(k in n) printf "%-32s %4d %8.1f %8.1f\n",k,n[k],tot[k]/n[k],mx[k] }' | sort
```

To see the queue right now:
```bash
sinfo -s                                          # A/I/O/T per partition: idle nodes => just submit
squeue -p gh -t PD -h -o '%D' | sort -n | uniq -c # pending jobs by node count
squeue -p gh -t PD -h -o '%l' | sort | uniq -c | sort -rn | head   # pending by limit
squeue -p gh -t R  -h -o '%L' | sort | head        # running jobs ending soonest => upcoming gaps
sprio -u $USER                                    # your priority breakdown
squeue -u $USER --start                           # backfill's estimated start for your jobs
```
If `sinfo` shows **idle** nodes in a partition and the pending queue there is small, the shape barely matters. Submit the largest useful shape.

---

## 8. Re-verifying the policy (run when results look off)
```bash
scontrol show config | grep -iE 'SchedulerParameters|PriorityWeight|PriorityMaxAge|PriorityFavorSmall|SelectType'
sacctmgr -nP show qos format=name,maxwall,maxtrespu,maxjobspu,maxsubmitpu,priority
scontrol show partition gh | grep -E 'QoS|PriorityJobFactor|MaxTime'
sacctmgr -nP show assoc user=$USER format=account,partition,qos
```

## 9. Stampede3 notes
These are the same Slurm mechanisms, but the numbers were **not** checked for this guide. Run §8 there before relying on §1's table. Expect different partitions (CPU `skx`/`icx`/`spr`, GPU `h100`/`pvc`) with their own per-user limits. Check GPUs per node with `nvidia-smi -L` on a compute node and adjust `k` in §6.1. Everything in §3–§7 carries over: whether nodes are allocated whole (check `SelectType`), what backfill favours, the age-vs-dependency issue, racing, and packing.

---

## 10. Worked example

*Train 40k steps at a measured 1.1 steps/s on 1 `gh` node (about 10.1 h), with 2-node efficiency of 0.85; plus 60 eval tasks of 5–25 min each, using about 20% of a GPU.*

1. **Training.** At 1 node the run is 10.1 h, so the limit is `-t 12:00:00` (one chunk, inside the 12 h tier). At 2 nodes it is 5.9 h, so the limit is `-t 07:00:00`. **Race** `"-p gh -N1 -t 12:00:00"` vs `"-p gh -N2 -t 07:00:00"` with `train.sbatch` handling resume and `$SLURM_NNODES`. Optionally add `"-p gb -N1 -t 12:00:00"`.
2. **Evals.** About 15 h of total work. With k=4 per GPU, 3 nodes × 4 slots = 12 slots gives an LPT makespan of about 80 min, so `-t 01:40:00`. Submit as **three independent 1-node jobs** running the dynamic worker (§6.3) on a shared queue. They start whenever 1-node, 1.7 h gaps appear (which is often), and any that start late find the queue already empty and exit.
3. Afterwards, run `wait_stats.sh` and update your mental table of which shapes start fast.
