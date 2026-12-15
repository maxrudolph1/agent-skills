---
name: research-logbooks
description: Set up, merge, or update a research repository's experiment and agent logbooks. Use when asked to resume research from the logs, update logbooks, explicitly log a study as an experiment, or document substantive agent progress.
---

# Research logbooks

Follow the target repository's logbook conventions. For setup, historical backfilling, and entry templates, read the [logbook setup guide](references/logbook_setup_guide.md).

Add an entry to `docs/experiment_logbook.md` only when the user explicitly asks to log the work as an experiment. This applies to setup and historical backfill as well as ongoing maintenance.

For “update log books,” use the conversation, repository changes, and saved artifacts to record substantive tasks in `docs/agent_logbook.md`. A general request to update logbooks is insufficient to add experiment entries.

Keep entries and their tables of contents newest first. Use independent permanent IDs (`E001` and `A001`), stable anchors, and timestamps with numeric UTC offsets. Begin each entry with a one-sentence summary and cross-link related records. Check the links, images, and table of contents after editing.

Embed at least one representative plot directly in each experiment entry when plots are available. Use a relative Markdown image link, meaningful alt text, and a sentence explaining what the plot shows. If no plot is available, say so. When the methods, analysis, additional plots, or result tables need more room, put them in a separate Markdown file under `docs/` and link it from the entry. Keep the representative plot and concise finding in the logbook itself.

## Handing off and resuming work

Write each agent entry so another agent can continue without the chat history. End with the last verified step, any blockers or pending decisions, and the first concrete action to take next, or state that the task is complete. Include the working directory, branch or commit, uncommitted changes, job IDs, checkpoint paths, and exact check or resume command where relevant. Link related experiment entries so the next agent can trace the evidence behind decisions.

When resuming, read the latest relevant entries in both logs and any later corrections. Verify the working tree, job status, and saved outputs against the handoff before continuing so you avoid repeating completed work or launching duplicate runs.

## Merging agent and experiment logbooks

1. Compare both versions with their common ancestor, even when Git merges cleanly. Keep every distinct task and experiment. Combine duplicate accounts of the same event, retaining evidence from both sides and dating later corrections.
2. Resolve ID collisions separately in each logbook. Preserve the ID and anchor already on the target branch. Give the other distinct entry the next unused number above the highest ID on either side. Update its heading, anchor, and references across both logbooks and supporting files. Check which entry each reference means before changing it.
3. Sort complete entries newest first by the time of the work or experiment. Compare heading timestamps in UTC and preserve their original offsets. Use descending numeric ID only to break exact ties. Keep backfills in their historical position and record the backfill date in the body. Merge and commit times never determine placement.
4. Rebuild each table of contents in entry order. Verify that timestamps descend, each entry appears exactly once, and links and plots still point to the intended records.
