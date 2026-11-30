---
name: research-logbooks
description: Set up or update a research repository's experiment and agent logbooks. Use when asked to update logbooks, explicitly log a study as an experiment, or document substantive agent progress in the two logs.
---

# Research logbooks

Follow the target repository's logbook conventions. For setup, historical backfilling, and entry templates, read the [logbook setup guide](references/logbook_setup_guide.md).

Add an entry to `docs/experiment_logbook.md` only when the user explicitly asks to log the work as an experiment. This applies to setup and historical backfill as well as ongoing maintenance.

For “update log books,” use the conversation, repository changes, and saved artifacts to record substantive tasks in `docs/agent_logbook.md`. A general request to update logbooks is insufficient to add experiment entries.

Keep entries and their tables of contents newest first. Use independent permanent IDs (`E001` and `A001`), stable anchors, and timestamps with numeric UTC offsets. Begin each entry with a one-sentence summary and cross-link related records. Check the links, images, and table of contents after editing.

Embed at least one representative plot directly in each experiment entry when plots are available. Use a relative Markdown image link, meaningful alt text, and a sentence explaining what the plot shows. If no plot is available, say so. When the methods, analysis, additional plots, or result tables need more room, put them in a separate Markdown file under `docs/` and link it from the entry. Keep the representative plot and concise finding in the logbook itself.
