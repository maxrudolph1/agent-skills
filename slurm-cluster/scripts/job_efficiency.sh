#!/bin/bash
# Requested vs used resources for finished (or running) jobs. There is no `seff` on this cluster.
# Usage: job_efficiency.sh <jobid>[,<jobid>...]     (array ids like 101909 cover every task)
# CPU_CORES_USED = TotalCPU / Elapsed (average busy cores). MaxRSS is the peak of the largest step.
sacct -j "$1" -n -P -o JobID,State,Elapsed,TotalCPU,MaxRSS,ReqMem,AllocCPUS,Timelimit | awk -F'|' '
function secs(t,  d,a,n){ d=0; if (t ~ /-/) { split(t,a,"-"); d=a[1]; t=a[2] }
  n=split(t,a,":"); if (n==3) return d*86400+a[1]*3600+a[2]*60+a[3]; if (n==2) return a[1]*60+a[2]; return a[1] }
function gb(m){ if (m ~ /K$/) return m/1048576; if (m ~ /M$/) return m/1024; if (m ~ /G$/) return m+0; if (m ~ /T$/) return m*1024; return m/1073741824 }
{ split($1, id, "."); j=id[1]
  if (id[2]=="") { cpu[j]=secs($4); state[j]=$2; el[j]=$3; req[j]=$6; cpus[j]=$7; lim[j]=$8; order[++n]=j }
  else if (id[2]!="extern") { r=gb($5); if (r>rss[j]) rss[j]=r } }
END { printf "%-14s %-11s %-11s %-11s %-6s %-8s %-8s %-8s\n","JOB","STATE","ELAPSED","LIMIT","CPUS","CORES","MAXRSS","REQMEM"
  for (i=1;i<=n;i++) { j=order[i]; e=secs(el[j]); u=(e>0)?cpu[j]/e:0
    printf "%-14s %-11s %-11s %-11s %-6s %-8.1f %-8s %-8s\n", j, substr(state[j],1,11), el[j], lim[j], cpus[j], u, sprintf("%.1fG",rss[j]), req[j] } }'
echo "GPU usage is not accounted: measure it live with"
echo "  srun --jobid=<id> --overlap -n1 nvidia-smi --query-gpu=utilization.gpu,memory.used --format=csv"
