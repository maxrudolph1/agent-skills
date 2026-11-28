# Agent skills

This repository collects reusable instructions for coding agents that support research projects. The skills cover three recurring workflows: keeping research logbooks up to date, running experiments on the UT mll/ents A40 Slurm cluster, and working on the TACC clusters (Vista, Stampede3 and Horizon).

| Skill | What it covers |
| --- | --- |
| [`research-logbooks`](research-logbooks/SKILL.md) | Sets up and maintains experiment and agent logbooks in a research repository. The [setup guide](research-logbooks/references/logbook_setup_guide.md) covers entry templates, historical backfilling, and links between related records. |
| [`slurm-cluster`](slurm-cluster/SKILL.md) | Covers submitting, sizing, throttling, and monitoring jobs on the UT mll/ents A40 cluster. It includes scripts for [checking cluster capacity](slurm-cluster/scripts/cluster_snapshot.sh) and [measuring job efficiency](slurm-cluster/scripts/job_efficiency.sh), plus an [array job template](slurm-cluster/templates/array_stacked.slurm) for running several experiments on one GPU. |
| [`tacc-clusters`](tacc-clusters/SKILL.md) | Covers the TACC clusters the user runs on: Vista, Stampede3 and Horizon. It explains that `$WORK` is shared across all of them while `$HOME` and `$SCRATCH` belong to each system, and that `sbatch` silently does nothing (exit 0) on Vista compute nodes, so jobs must be submitted from a login node. It lists the checks to run on a cluster that isn't documented yet. [Vista details](tacc-clusters/references/vista.md) cover quotas, partitions and an sbatch template, and the [fast start guide](tacc-clusters/references/fast_start_guide.md) covers keeping queue wait plus run time low. Stampede3 and Horizon haven't been checked yet. |

Start with the relevant `SKILL.md` for when to use the skill, the workflow it follows, and links to its supporting files.
