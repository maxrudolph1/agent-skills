#!/usr/bin/env bash
# Link every skill in this repo into the user-level skill directories that coding agents scan:
#   ~/.claude/skills  (Claude Code)
#   ~/.agents/skills  (Codex and other agents that read the shared ~/.agents location)
# The links point at this checkout, so a `git pull` updates all agents. Rerun after adding a skill.
# Safe to rerun: existing links are replaced; a real (non-link) directory of the same name is left alone.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
targets=("$HOME/.claude/skills" "$HOME/.agents/skills")

for target in "${targets[@]}"; do
  mkdir -p "$target"
  for skill in "$repo"/*/; do
    skill="${skill%/}"
    [ -f "$skill/SKILL.md" ] || continue
    name="$(basename "$skill")"
    dest="$target/$name"
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
      echo "skip  $dest (exists and is not a symlink)" >&2
      continue
    fi
    ln -sfn "$skill" "$dest"
    echo "link  $dest -> $skill"
  done
  # Remove links into this repo whose skill no longer exists (renamed or deleted skills).
  for link in "$target"/*; do
    [ -L "$link" ] || continue
    dest="$(readlink "$link")"
    case "$dest" in "$repo"/*) [ -e "$link" ] || { rm "$link"; echo "prune $link"; } ;; esac
  done
done
