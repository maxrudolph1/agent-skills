# Notes for agents working in this repo

- This repo is the user's shared skill library. Each top-level folder with a `SKILL.md` is a skill.
- Skills reach agents through symlinks made by `install.sh` (into `~/.claude/skills` and `~/.agents/skills`). If those links are missing on this machine, for example right after a fresh clone, run `./install.sh`.
- After adding, renaming or removing a skill folder, run `./install.sh` again and update the skill table in `README.md`.
