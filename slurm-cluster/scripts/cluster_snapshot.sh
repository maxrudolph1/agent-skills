#!/bin/bash
# Snapshot of what is free right now, per node, and how many jobs $USER has running.
# Usage: cluster_snapshot.sh [user]
U=${1:-$USER}
printf '%-15s %-9s %-11s %-13s %s\n' NODE GPU_FREE CPU_FREE MEM_FREE_GB PARTITIONS
for n in $(sinfo -h -N -o %N | sort -u); do
  info=$(scontrol show node -d "$n")
  gtot=$(grep -oP 'Gres=gpu:[^:]+:\K[0-9]+' <<<"$info" | head -1)
  gused=$(grep -oP 'GresUsed=gpu:[^:]+:\K[0-9]+' <<<"$info" | head -1)
  ctot=$(grep -oP 'CPUTot=\K[0-9]+' <<<"$info")
  calloc=$(grep -oP 'CPUAlloc=\K[0-9]+' <<<"$info")
  mtot=$(grep -oP 'RealMemory=\K[0-9]+' <<<"$info")
  malloc=$(grep -oP 'AllocMem=\K[0-9]+' <<<"$info")
  state=$(grep -oP 'State=\K\S+' <<<"$info" | head -1)
  parts=$(grep -oP 'Partitions=\K\S+' <<<"$info")
  printf '%-15s %-9s %-11s %-13s %s %s\n' "$n" "$((gtot-gused))/$gtot" "$((ctot-calloc))/$ctot" \
    "$(( (mtot-malloc)/1024 ))/$((mtot/1024))" "$parts" "$( [[ $state == *DRAIN* || $state == *DOWN* ]] && echo "[$state]")"
done
echo
echo "Running jobs per user (array tasks count individually):"
squeue -h -t R -o %u | sort | uniq -c | sort -rn
echo
echo "$U: $(squeue -h -u "$U" -t R | wc -l) running, $(squeue -h -u "$U" -t PD -r | wc -l) pending (incl. interactive allocations)"
