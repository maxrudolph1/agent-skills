# Agent skills

This repository collects reusable instructions for coding agents that support research projects. The skills cover three recurring workflows: keeping research logbooks up to date, running experiments on the UT mll/ents A40 Slurm cluster, and working on TACC's Vista cluster.

| Skill | What it covers |
| --- | --- |
| [`research-logbooks`](research-logbooks/SKILL.md) | Sets up and maintains experiment and agent logbooks in a research repository. The [setup guide](research-logbooks/references/logbook_setup_guide.md) covers entry templates, historical backfilling, and links between related records. |
| [`slurm-cluster`](slurm-cluster/SKILL.md) | Covers submitting, sizing, throttling, and monitoring jobs on the UT mll/ents A40 cluster. It includes scripts for [checking cluster capacity](slurm-cluster/scripts/cluster_snapshot.sh) and [measuring job efficiency](slurm-cluster/scripts/job_efficiency.sh), plus an [array job template](slurm-cluster/templates/array_stacked.slurm) for running several experiments on one GPU. |
| [`tacc-vista`](tacc-vista/SKILL.md) | Covers TACC Vista: the quotas on `$HOME`, `$WORK` and `$SCRATCH`, the partitions and their per-user limits, a minimal sbatch script, a [fast start guide](tacc-vista/references/fast_start_guide.md) for keeping queue wait plus run time low, and the fact that `sbatch` silently does nothing (exit 0) when run from a compute node or `idev` session, so jobs must be submitted from a login node. Horizon has different queues and hasn't been documented yet. |

Start with the relevant `SKILL.md` for when to use the skill, the workflow it follows, and links to its supporting files.
