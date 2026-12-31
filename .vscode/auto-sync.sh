#!/usr/bin/env bash
set -u

repo="$(cd "$(dirname "$0")/.." && pwd)"
lock_file="${repo}/.git/auto-sync.lock"

# Avoid starting a second watcher when VS Code reloads the workspace.
exec 9>"$lock_file"
if ! flock -n 9; then
  echo "Auto-sync watcher already running for ${repo}"
  exit 0
fi

cd "$repo" || exit 1
printf 'Watching %s; saved changes will be committed and pushed after 3 seconds of quiet.\n' "$repo"

while true; do
  sleep 2
  if [[ -z "$(git status --porcelain --untracked-files=all)" ]]; then
    continue
  fi

  # Wait until edits settle, so a burst of saves becomes one commit.
  sleep 3
  if [[ -z "$(git status --porcelain --untracked-files=all)" ]]; then
    continue
  fi

  git add -A
  if git diff --cached --quiet; then
    continue
  fi

  message="Auto-sync: $(date '+%Y-%m-%d %H:%M:%S')"
  if git commit -m "$message"; then
    if ! git push; then
      echo "Auto-sync push failed; will retry on the next check."
      sleep 10
    fi
  else
    echo "Auto-sync commit failed; check Git configuration and status."
    sleep 10
  fi
done
