# Agent skills

This repository collects reusable instructions for coding agents that support research projects. The skills cover three recurring workflows: keeping research logbooks up to date, running experiments on the UT mll/ents A40 Slurm cluster, and working on the TACC clusters (Vista, Stampede3 and Horizon).

| Skill | What it covers |
| --- | --- |
| [`research-logbooks`](research-logbooks/SKILL.md) | Sets up and maintains experiment and agent logbooks in a research repository. The [setup guide](research-logbooks/references/logbook_setup_guide.md) covers entry templates, historical backfilling, and links between related records. |
| [`slurm-cluster`](slurm-cluster/SKILL.md) | Covers submitting, sizing, throttling, and monitoring jobs on the UT mll/ents A40 cluster. It includes scripts for [checking cluster capacity](slurm-cluster/scripts/cluster_snapshot.sh) and [measuring job efficiency](slurm-cluster/scripts/job_efficiency.sh), plus an [array job template](slurm-cluster/templates/array_stacked.slurm) for running several experiments on one GPU. |
| [`tacc-clusters`](tacc-clusters/SKILL.md) | Covers the TACC clusters the user runs on: Vista, Stampede3 and Horizon. It explains that `$WORK` is shared across all of them while `$HOME` and `$SCRATCH` belong to each system, and that `sbatch` silently does nothing (exit 0) on Vista compute nodes, so jobs must be submitted from a login node. It lists the checks to run on a cluster that isn't documented yet. [Vista details](tacc-clusters/references/vista.md) cover quotas, partitions and an sbatch template, and the [fast start guide](tacc-clusters/references/fast_start_guide.md) covers keeping queue wait plus run time low. Stampede3 and Horizon haven't been checked yet. |

Start with the relevant `SKILL.md` for when to use the skill, the workflow it follows, and links to its supporting files.

## Installing on a new machine

Clone the repo somewhere permanent and run the install script:

```bash
git clone git@github.com:maxrudolph1/agent-skills.git ~/documents/agent-skills
~/documents/agent-skills/install.sh
```

[`install.sh`](install.sh) symlinks every skill folder (any directory with a `SKILL.md`) into the user-level skill directories that agents load at the start of each session:

- `~/.claude/skills/` for Claude Code
- `~/.agents/skills/` for Codex (checked with codex-cli 0.175) and other agents that read the shared location

The links point back to this checkout, so `git pull` updates every agent on the machine. Rerun `install.sh` after adding, renaming or deleting a skill. It replaces its own links, removes links to skills that no longer exist, and never overwrites a real directory. On TACC, `$WORK` is shared across Vista, Stampede3 and Horizon, so one clone serves all three. `$HOME` belongs to each system, though, so run `install.sh` once on each cluster.

## Optional terminal settings

For the colored prompt and aliases, add this line near the end of `~/.bashrc` or `~/.zshrc` on each server. Adjust the path if you cloned elsewhere.

```bash
source "$HOME/documents/agent-skills/shell/terminal.sh"
```

Run the same line to try it in your current shell. You can also copy [terminal.sh](shell/terminal.sh) on its own. The file skips noninteractive shells. It shows the host, current directory and prompt symbol, with special labels for Horizon nodes. It leaves modules alone. On Lonestar6 it defaults unset cache and logging paths to the TACC layout described below.

- `cdc` uses `$CODE`, then `$STOCKYARD/code`, then `~/code`. Set `CODE="$HOME/documents"` before sourcing if that's where you keep projects. `cds` and `cdw` use `$SCRATCH` and `$WORK`.
- `cs`, `cdd`, `smr` and `smc` use the current username. `tdev` expects your own `~/dev_session.sh`.
- On Lonestar6, `cdc` defaults to `~/documents`, `cdd` opens that directory, and `cs` and `cw` mirror `cds` and `cdw`. The defaults for `XDG_CACHE_HOME`, `HF_HOME` and `WANDB_DIR` are `$STOCKYARD/ls6/cache`, `$STOCKYARD/cache/huggingface` and `$SCRATCH/wandb`. With `idev`, use `gpu` for A100 development, `a100s` for the small queue or `a100f` for a full node.
- On other systems the nine `idev` shortcuts load only where `idev` is available. Check the partition names on that cluster. There, `gh` requests a GPU session. Use `command gh` for the GitHub CLI.
- `cdsp` runs Claude with permission checks disabled. Use it only in an isolated environment you trust.
