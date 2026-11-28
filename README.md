# Agent skills

This repository collects reusable instructions for coding agents that support research projects. The skills cover two recurring workflows: keeping research logbooks up to date and running experiments on the UT mll/ents A40 Slurm cluster.

| Skill | What it covers |
| --- | --- |
| [`research-logbooks`](research-logbooks/SKILL.md) | Sets up and maintains experiment and agent logbooks in a research repository. The [setup guide](research-logbooks/references/logbook_setup_guide.md) covers entry templates, historical backfilling, and links between related records. |
| [`slurm-cluster`](slurm-cluster/SKILL.md) | Covers submitting, sizing, throttling, and monitoring jobs on the UT mll/ents A40 cluster. It includes scripts for [checking cluster capacity](slurm-cluster/scripts/cluster_snapshot.sh) and [measuring job efficiency](slurm-cluster/scripts/job_efficiency.sh), plus an [array job template](slurm-cluster/templates/array_stacked.slurm) for running several experiments on one GPU. |

Start with the relevant `SKILL.md` for when to use the skill, the workflow it follows, and links to its supporting files.
