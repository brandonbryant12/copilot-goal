#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  goal.sh start "objective"
  goal.sh status
  goal.sh plan "plan item"
  goal.sh note "note text"
  goal.sh complete "verification summary"
  goal.sh block "blocker text"
  goal.sh archive

Creates and updates .copilot-goals/current.md at the workspace root.
EOF
}

repo_root() {
  git rev-parse --show-toplevel 2>/dev/null || pwd
}

goal_dir() {
  printf '%s/.copilot-goals\n' "$(repo_root)"
}

current_file() {
  printf '%s/current.md\n' "$(goal_dir)"
}

timestamp() {
  date -u +"%Y-%m-%dT%H:%M:%SZ"
}

slugify() {
  printf '%s' "$1" |
    tr '[:upper:]' '[:lower:]' |
    sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//; s/-{2,}/-/g' |
    cut -c 1-60
}

require_text() {
  if [ "$#" -lt 1 ] || [ -z "${1:-}" ]; then
    usage >&2
    exit 2
  fi
}

ensure_goal_dir() {
  mkdir -p "$(goal_dir)" "$(goal_dir)/archive"
}

touch_updated() {
  file="$(current_file)"
  tmp="${file}.tmp"
  awk -v ts="$(timestamp)" '
    /^Updated:/ && !done {
      print "Updated: " ts
      done=1
      next
    }
    { print }
  ' "$file" > "$tmp"
  mv "$tmp" "$file"
}

append_to_section() {
  section="$1"
  entry="$2"
  file="$(current_file)"
  tmp="${file}.tmp"
  if [ ! -f "$file" ]; then
    echo "No active goal at $file" >&2
    exit 1
  fi
  awk -v heading="## ${section}" -v entry="$entry" '
    $0 == heading {
      print
      in_section=1
      next
    }
    in_section && /^## / && !inserted {
      print ""
      print entry
      print ""
      inserted=1
      in_section=0
    }
    { print }
    END {
      if (in_section && !inserted) {
        print ""
        print entry
        inserted=1
      }
      if (!inserted) {
        print ""
        print heading
        print ""
        print entry
      }
    }
  ' "$file" > "$tmp"
  mv "$tmp" "$file"
  touch_updated
}

set_state() {
  state="$1"
  file="$(current_file)"
  tmp="${file}.tmp"
  awk -v state="$state" '
    /^State:/ && !done {
      print "State: " state
      done=1
      next
    }
    { print }
  ' "$file" > "$tmp"
  mv "$tmp" "$file"
}

start_goal() {
  require_text "$@"
  objective="$*"
  ensure_goal_dir
  file="$(current_file)"
  if [ -f "$file" ]; then
    echo "An active goal already exists at $file" >&2
    echo "Run 'goal.sh archive' first if you want to replace it." >&2
    exit 1
  fi
  id="$(date -u +"%Y%m%dT%H%M%SZ")-$(slugify "$objective")"
  cat > "$file" <<EOF
# Copilot Goal

ID: $id
Created: $(timestamp)
Updated: $(timestamp)
State: active

## Objective

$objective

## Completion Criteria

- [ ] The requested outcome is implemented or delivered.
- [ ] Relevant validation has passed, or any validation gap is documented.
- [ ] The final response summarizes changes, evidence, and residual risk.

## Assumptions

- The objective is clear enough to begin without another user prompt.

## Budget Policy

- Prefer local tools, repository search, and tests over user follow-up prompts.
- Batch clarifying questions if external input becomes necessary.
- Keep this file compact so future continuations are cheap.

## Plan

- [ ] Define the concrete completion criteria for this repository or task.
- [ ] Inspect the minimum local context needed.
- [ ] Make the required change or perform the required work.
- [ ] Validate the result.
- [ ] Report outcome and mark the goal complete or blocked.

## Evidence

- $(timestamp): Goal created.

## Blockers

- None.

## Notes

- Keep durable context here. Avoid pasting large files or command logs.
EOF
  echo "$file"
}

status_goal() {
  file="$(current_file)"
  if [ ! -f "$file" ]; then
    echo "No active goal at $file" >&2
    exit 1
  fi
  sed -n '1,120p' "$file"
}

plan_goal() {
  require_text "$@"
  append_to_section "Plan" "- [ ] $*"
}

note_goal() {
  require_text "$@"
  append_to_section "Notes" "- $(timestamp): $*"
}

complete_goal() {
  require_text "$@"
  file="$(current_file)"
  if [ ! -f "$file" ]; then
    echo "No active goal at $file" >&2
    exit 1
  fi
  set_state "complete"
  append_to_section "Evidence" "- $(timestamp): Completed: $*"
  echo "$file"
}

block_goal() {
  require_text "$@"
  file="$(current_file)"
  if [ ! -f "$file" ]; then
    echo "No active goal at $file" >&2
    exit 1
  fi
  set_state "blocked"
  append_to_section "Blockers" "- $(timestamp): $*"
  echo "$file"
}

archive_goal() {
  file="$(current_file)"
  if [ ! -f "$file" ]; then
    echo "No active goal at $file" >&2
    exit 1
  fi
  ensure_goal_dir
  id="$(awk -F': ' '/^ID:/ { print $2; exit }' "$file")"
  if [ -z "$id" ]; then
    id="$(date -u +"%Y%m%dT%H%M%SZ")-goal"
  fi
  dest="$(goal_dir)/archive/${id}.md"
  mv "$file" "$dest"
  echo "$dest"
}

cmd="${1:-}"
if [ -z "$cmd" ]; then
  usage
  exit 2
fi
shift || true

case "$cmd" in
  start) start_goal "$@" ;;
  status) status_goal ;;
  plan) plan_goal "$@" ;;
  note) note_goal "$@" ;;
  complete) complete_goal "$@" ;;
  block) block_goal "$@" ;;
  archive) archive_goal ;;
  help|-h|--help) usage ;;
  *)
    usage >&2
    exit 2
    ;;
esac
