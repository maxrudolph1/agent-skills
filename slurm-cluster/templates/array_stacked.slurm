#!/bin/bash
# Array job template: each array task gets ONE GPU and runs RUNS_PER_JOB runs of a task list
# concurrently on it. Task i = line i (0-based) of TASK_FILE, one full shell command per line.
#
#   N=$(wc -l < tasks.txt); R=2
#   mkdir -p slurm_jobs/<name>            # Slurm will NOT create this; output is silently lost otherwise
#   sbatch --array=0-$(( (N + R - 1) / R - 1 ))%<cap> \
#          --export=ALL,TASK_FILE=$PWD/tasks.txt,RUNS_PER_JOB=$R,LOG_DIR=$PWD/slurm_jobs/<name> \
#          -o slurm_jobs/<name>/%A_%a.out -e slurm_jobs/<name>/%A_%a.err template.slurm
#
# Size the #SBATCH lines below from a pilot run (see SKILL.md "Sizing"); these are placeholders.
#SBATCH --job-name=CHANGE_ME
#SBATCH --partition=allnodes
#SBATCH --gres=gpu:1
#SBATCH --cpus-per-task=4
#SBATCH --mem=40G
#SBATCH --time=06:00:00

set -u
: "${TASK_FILE:?set TASK_FILE}" "${LOG_DIR:?set LOG_DIR}"
# Paths must be on a shared filesystem (/u, /scratch/cluster, /datastor*), never node-local /tmp.
[ -r "$TASK_FILE" ] || { echo "TASK_FILE $TASK_FILE not readable on $(hostname)" >&2; exit 2; }
mkdir -p "$LOG_DIR" || exit 2
RUNS_PER_JOB=${RUNS_PER_JOB:-1}
REPO=${REPO:-$(dirname "$TASK_FILE")}

echo "node=$(hostname) job=${SLURM_ARRAY_JOB_ID}_${SLURM_ARRAY_TASK_ID} gpu=${CUDA_VISIBLE_DEVICES:-none} start=$(date)"
cd "$REPO"
[ -f .venv/bin/activate ] && source .venv/bin/activate
export PYTHONUNBUFFERED=1 MUJOCO_GL=${MUJOCO_GL:-egl}
# Keep math libraries from spawning one thread per *node* core inside a small allocation.
export OMP_NUM_THREADS=${OMP_NUM_THREADS:-$(( SLURM_CPUS_PER_TASK / RUNS_PER_JOB > 0 ? SLURM_CPUS_PER_TASK / RUNS_PER_JOB : 1 ))}
export MKL_NUM_THREADS=$OMP_NUM_THREADS

N=$(wc -l < "$TASK_FILE")
pids=()
for slot in $(seq 0 $(( RUNS_PER_JOB - 1 ))); do
  i=$(( SLURM_ARRAY_TASK_ID * RUNS_PER_JOB + slot ))
  [ "$i" -lt "$N" ] || continue
  cmd=$(sed -n "$(( i + 1 ))p" "$TASK_FILE")
  log=$LOG_DIR/run_$(printf '%04d' "$i").log
  echo "run $i -> $log : $cmd"
  ( RUN_INDEX=$i bash -c "$cmd"; rc=$?; echo "Run finished exit=$rc"; exit $rc ) > "$log" 2>&1 &
  pids+=($!)
done
rc=0
for p in "${pids[@]}"; do wait "$p" || rc=1; done
echo "end=$(date) exit=$rc"
exit $rc
