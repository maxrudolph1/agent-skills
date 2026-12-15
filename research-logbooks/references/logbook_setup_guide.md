# Instructions for setting up research and agent logbooks

Give this entire file to an agent working in another repository. It is standalone;
no access to the source repository is required.

## Requested outcome

Create `docs/experiment_logbook.md` and `docs/agent_logbook.md`, each with a table
of contents and dated, timed entries. Create persistent repository instructions
so that future requests such as “update log books” record substantive agent
work and add experiment entries only at the user’s explicit request. Add discoverable links from the repository README.
Proceed with the documentation work without launching new experiments.

## Setup procedure

1. Read applicable repository instructions and inspect README, Git history,
   experiment scripts, saved results, figures, and existing documentation.
2. Preserve existing documentation. Create the two logbooks under `docs/` and
   add or merge the maintenance rules below into the root `AGENTS.md`; do not
   overwrite unrelated instructions.
3. Backfill meaningful agent tasks supported by evidence. Add historical experiment
   entries only when the user explicitly asks to log the work as an experiment.
   Group related runs into studies when useful, listing individual runs in a table
   or auxiliary document.
   If original prompts or agent identities are missing, label task entries as
   reconstructions from commits rather than claiming knowledge of agent activity.
4. Label backfilled timestamps explicitly: author commit timestamps are recording
   milestones, not experiment start/end times. State the backfill date and sources.
   Use actual timestamps for new work and explicit numeric UTC offsets. Use the
   user's timezone when known, otherwise UTC. Never fabricate exact run times.
5. Embed saved experiment plots and figures with relative Markdown image links,
   meaningful alt text, and an explanation of what they show. Include failures
   and negative results. If no figures exist, say so; do not fabricate evidence.
   Label any new figure generated from historical data with its source and date.
6. Cross-link related experiment and task entries. Put extensive analyses,
   derivations, and large result tables in auxiliary files under `docs/`, retaining
   a concise finding and a link in the logbook.
7. Validate relative links, image existence, unique IDs/anchors, and TOC coverage.
   Do not rerun expensive training or claim old checks as fresh checks. Report
   files created, the historical scope covered, and validation actually performed.

## Persistent maintenance rules

Place these rules in the repository's existing agent-instruction convention:

- For “update log books” and spelling variants, inspect recent conversation,
  changes, commits, and artifacts for substantive agent tasks to record.
- Add an experiment entry only when the user explicitly asks to log the work
  as an experiment. A general logbook update request is insufficient, including
  during setup or backfill. Logbook maintenance does not authorize new runs.
- Keep entries and their TOCs newest first. Use permanent sequential IDs, independently for
  experiments (`E001`) and tasks (`A001`). Include a stable explicit anchor for
  every entry and update the TOC when adding entries.
- Start every entry with a single sentence summarizing its task or finding, then
  provide details. Headings contain date, time, numeric UTC offset, ID, and title.
- Distinguish completed, running, failed, interrupted, and planned work. Report
  evidence, configurations, commands, limitations, and outcomes truthfully.
- End each agent entry with a handoff that works without the chat history.
  Record the last verified step, blockers or pending decisions, and the first
  concrete next action, or state that the task is complete. Include relevant
  working directories, branches or commits, uncommitted changes, job IDs,
  checkpoint paths, and exact commands to check progress or resume.
- When resuming, read the latest relevant entries in both logs and any later
  corrections. Check the working tree, job status, and saved outputs against
  the handoff before repeating work or submitting another run.
- Preserve history. Add dated corrections or status updates instead of silently
  rewriting prior findings. Avoid duplicate entries; link related records.
- Embed at least one representative plot directly in each experiment entry
  when plots are available. Use a relative image link, meaningful alt text,
  and a brief interpretation. Link to raw data, configuration, checkpoints, and
  reproduction commands when available.
- When a study needs a longer write-up, put the detailed methods, analysis,
  additional plots, or result tables in a separate Markdown file under `docs/`.
  Link it from the entry and keep the representative plot and key finding in
  the logbook.
- Check links and TOCs before finishing. Run implementation tests when warranted
  by code changes, not merely for prose edits.

### Merging agent and experiment logbooks

1. Compare both versions with their common ancestor, even when Git merges cleanly. Keep every distinct task and experiment. Combine duplicate accounts of the same event, retaining evidence from both sides and dating later corrections.
2. Resolve ID collisions separately in each logbook. Preserve the ID and anchor already on the target branch. Give the other distinct entry the next unused number above the highest ID on either side. Update its heading, anchor, and references across both logbooks and supporting files. Check which entry each reference means before changing it.
3. Sort complete entries newest first by the time of the work or experiment. Compare heading timestamps in UTC and preserve their original offsets. Use descending numeric ID only to break exact ties. Keep backfills in their historical position and record the backfill date in the body. Merge and commit times never determine placement.
4. Rebuild each table of contents in entry order. Verify that timestamps descend, each entry appears exactly once, and links and plots still point to the intended records.

## Experiment logbook template

Replace placeholders with evidence-backed values. Duplicate the entry structure
for each study, assigning the next ID and adding its TOC link. Entries should be in reverse chronological order.

```markdown
# Experiment logbook

Scope, timezone convention, historical backfill provenance, and links to related logs.

## Table of contents

- [E001 — Short title](#e001)

<a id="e001"></a>

## E001 — YYYY-MM-DD HH:MM:SS ±HH:MM — Short title

One sentence stating the experiment and its main finding or current status.

**Question:** What hypothesis or comparison motivated this experiment?

**Timing and status:** Actual start/end if known, or explicitly labeled recording
 time; completed/running/failed/interrupted/planned.

**Setup:** Environment, dataset/coverage, model, objective, seeds, hyperparameters,
 budgets, baseline, and evaluation protocol.

**Results:** Quantitative metrics with denominators, horizons, and seed variability;
 distinguish saved historical results from fresh measurements.

![Description of the actual figure](visualizations/study/figure.png)

Explain the figure and link raw data, including failures. If no figure exists,
 replace the image with an explicit statement that none is available.

**Interpretation and limits:** What the result supports and what remains unresolved.

**Artifacts and reproduction:** Relative links and the actual invocation or script.

**Related task:** [A001](agent_logbook.md#a001). Follow the latest related
agent entry for the current handoff.
```

## Agent logbook template

```markdown
# Agent logbook

Scope, timezone convention, and historical reconstruction provenance.

## Table of contents

- [A001 — Short title](#a001)

<a id="a001"></a>

## A001 — YYYY-MM-DD HH:MM:SS ±HH:MM — Short title

One sentence describing the task and outcome or current status.

**Scope:** Requested work and relevant constraints.

**Work and decisions:** Changes, investigation, and rationale.

**Deliverables:** Relative file links, commits, or other reviewable artifacts.

**Validation:** Commands/checks actually performed, results, and verification limits.

**Related experiment:** [E001](experiment_logbook.md#e001), if applicable.

**Handoff:** Last verified step, relevant repository or run state, and blockers.
Give the next action with the exact command and working directory when applicable,
or state that the task is complete.
```
