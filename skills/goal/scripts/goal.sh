#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  goal.sh start [--budget TOKENS] "objective"
  goal.sh status
  goal.sh plan "plan item"
  goal.sh note "note text"
  goal.sh account [--tokens N] [--seconds N]
  goal.sh complete "verification summary"
  goal.sh block "blocker text"
  goal.sh pause "reason"
  goal.sh resume "reason"
  goal.sh archive
  goal.sh db-path

Creates and updates:
  .copilot-goals/current.md
  .copilot-goals/goals.sqlite

The SQLite table intentionally mirrors Codex's local thread_goals shape.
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

db_file() {
  printf '%s/goals.sqlite\n' "$(goal_dir)"
}

thread_id_file() {
  printf '%s/thread_id\n' "$(goal_dir)"
}

timestamp() {
  date -u +"%Y-%m-%dT%H:%M:%SZ"
}

now_ms() {
  printf '%s000\n' "$(date -u +%s)"
}

new_id() {
  if command -v uuidgen >/dev/null 2>&1; then
    uuidgen | tr '[:upper:]' '[:lower:]'
  else
    printf '%s-%s\n' "$(date -u +"%Y%m%d%H%M%S")" "$$"
  fi
}

slugify() {
  printf '%s' "$1" |
    tr '[:upper:]' '[:lower:]' |
    sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//; s/-{2,}/-/g' |
    cut -c 1-60
}

sql_escape() {
  printf '%s' "$1" | sed "s/'/''/g"
}

require_text() {
  if [ "$#" -lt 1 ] || [ -z "${1:-}" ]; then
    usage >&2
    exit 2
  fi
}

is_non_negative_integer() {
  case "$1" in
    ''|*[!0-9]*)
      return 1
      ;;
    *)
      return 0
      ;;
  esac
}

is_positive_integer() {
  is_non_negative_integer "$1" && [ "$1" -gt 0 ]
}

require_goal_file() {
  file="$(current_file)"
  if [ ! -f "$file" ]; then
    echo "No active goal at $file" >&2
    exit 1
  fi
}

ensure_goal_dir() {
  mkdir -p "$(goal_dir)" "$(goal_dir)/archive"
}

sqlite_available() {
  command -v sqlite3 >/dev/null 2>&1
}

ensure_thread_id() {
  ensure_goal_dir
  if [ "${COPILOT_GOAL_THREAD_ID:-}" != "" ]; then
    printf '%s\n' "$COPILOT_GOAL_THREAD_ID"
    return
  fi

  file="$(thread_id_file)"
  if [ -f "$file" ]; then
    sed -n '1p' "$file"
    return
  fi

  id="$(new_id)"
  printf '%s\n' "$id" > "$file"
  printf '%s\n' "$id"
}

current_thread_id() {
  ensure_thread_id
}

current_goal_id() {
  require_goal_file
  awk -F': ' '/^Goal ID:/ { print $2; exit } /^ID:/ { print $2; exit }' "$(current_file)"
}

current_status() {
  require_goal_file
  awk -F': ' '/^State:/ { print $2; exit }' "$(current_file)"
}

db_init() {
  sqlite_available || return 0
  ensure_goal_dir
  sqlite3 "$(db_file)" <<'SQL' >/dev/null
CREATE TABLE IF NOT EXISTS thread_goals (
    thread_id TEXT PRIMARY KEY NOT NULL,
    goal_id TEXT NOT NULL,
    objective TEXT NOT NULL,
    status TEXT NOT NULL CHECK(status IN (
        'active',
        'paused',
        'blocked',
        'usage_limited',
        'budget_limited',
        'complete'
    )),
    token_budget INTEGER,
    tokens_used INTEGER NOT NULL DEFAULT 0,
    time_used_seconds INTEGER NOT NULL DEFAULT 0,
    created_at_ms INTEGER NOT NULL,
    updated_at_ms INTEGER NOT NULL
);
SQL
}

db_exec() {
  sqlite_available || return 0
  db_init
  if ! sqlite3 "$(db_file)" "$1" >/dev/null; then
    echo "warning: failed to update SQLite goal ledger" >&2
  fi
}

db_insert_goal() {
  thread_id="$(sql_escape "$1")"
  goal_id="$(sql_escape "$2")"
  objective="$(sql_escape "$3")"
  token_budget="${4:-}"
  created_at_ms="$5"
  budget_sql="NULL"
  if [ "$token_budget" != "" ]; then
    budget_sql="$token_budget"
  fi

  db_exec "INSERT OR REPLACE INTO thread_goals (
      thread_id,
      goal_id,
      objective,
      status,
      token_budget,
      tokens_used,
      time_used_seconds,
      created_at_ms,
      updated_at_ms
    ) VALUES (
      '$thread_id',
      '$goal_id',
      '$objective',
      'active',
      $budget_sql,
      0,
      0,
      $created_at_ms,
      $created_at_ms
    );"
}

db_set_state() {
  status="$1"
  thread_id="$(sql_escape "$(current_thread_id)")"
  updated_at_ms="$(now_ms)"
  db_exec "UPDATE thread_goals
    SET status = '$status',
        updated_at_ms = $updated_at_ms
    WHERE thread_id = '$thread_id';"
}

db_account_usage() {
  tokens_delta="$1"
  seconds_delta="$2"
  thread_id="$(sql_escape "$(current_thread_id)")"
  updated_at_ms="$(now_ms)"
  db_exec "UPDATE thread_goals
    SET tokens_used = tokens_used + $tokens_delta,
        time_used_seconds = time_used_seconds + $seconds_delta,
        updated_at_ms = $updated_at_ms,
        status = CASE
          WHEN status = 'active'
            AND token_budget IS NOT NULL
            AND token_budget > 0
            AND tokens_used + $tokens_delta >= token_budget
          THEN 'budget_limited'
          ELSE status
        END
    WHERE thread_id = '$thread_id';"
}

db_status_value() {
  sqlite_available || return 0
  db_init
  thread_id="$(sql_escape "$(current_thread_id)")"
  sqlite3 "$(db_file)" "SELECT status FROM thread_goals WHERE thread_id = '$thread_id' LIMIT 1;" 2>/dev/null || true
}

db_print_status() {
  sqlite_available || return 0
  db_init
  thread_id="$(sql_escape "$(current_thread_id)")"
  sqlite3 -header -column "$(db_file)" "
    SELECT
      thread_id,
      goal_id,
      status,
      token_budget,
      tokens_used,
      time_used_seconds,
      datetime(created_at_ms / 1000, 'unixepoch') AS created_at,
      datetime(updated_at_ms / 1000, 'unixepoch') AS updated_at
    FROM thread_goals
    WHERE thread_id = '$thread_id'
    LIMIT 1;
  "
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

set_markdown_state() {
  state="$1"
  require_goal_file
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
  touch_updated
}

append_to_section() {
  section="$1"
  entry="$2"
  require_goal_file
  file="$(current_file)"
  tmp="${file}.tmp"
  awk -v heading="## ${section}" -v entry="$entry" '
    $0 == heading {
      print
      in_section=1
      next
    }
    in_section && /^## / && !inserted {
      print entry
      print ""
      inserted=1
      in_section=0
    }
    { print }
    END {
      if (in_section && !inserted) {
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

parse_start_args() {
  token_budget=""
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --budget)
        token_budget="${2:-}"
        shift 2
        ;;
      --budget=*)
        token_budget="${1#--budget=}"
        shift
        ;;
      *)
        break
        ;;
    esac
  done
  if [ "$token_budget" != "" ] && ! is_positive_integer "$token_budget"; then
    echo "--budget must be a positive integer token budget" >&2
    exit 2
  fi
  START_TOKEN_BUDGET="$token_budget"
  START_OBJECTIVE="$*"
}

start_goal() {
  parse_start_args "$@"
  objective="$START_OBJECTIVE"
  token_budget="$START_TOKEN_BUDGET"
  require_text "$objective"
  ensure_goal_dir
  file="$(current_file)"
  if [ -f "$file" ]; then
    echo "An active goal already exists at $file" >&2
    echo "Run 'goal.sh archive' first if you want to replace it." >&2
    exit 1
  fi

  thread_id="$(current_thread_id)"
  goal_id="$(new_id)"
  created_at_ms="$(now_ms)"
  slug="$(slugify "$objective")"
  if [ "$slug" = "" ]; then
    slug="goal"
  fi

  cat > "$file" <<EOF
# Copilot Goal

Thread ID: $thread_id
Goal ID: $goal_id
Created: $(timestamp)
Updated: $(timestamp)
State: active
Token Budget: ${token_budget:-unbounded}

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
- Use the SQLite ledger for structured status, token budget, token usage, and elapsed time.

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
  db_insert_goal "$thread_id" "$goal_id" "$objective" "$token_budget" "$created_at_ms"
  echo "$file"
}

status_goal() {
  require_goal_file
  sed -n '1,160p' "$(current_file)"
  if sqlite_available; then
    printf '\n## SQLite Ledger\n\n'
    db_print_status
  fi
}

plan_goal() {
  require_text "$@"
  append_to_section "Plan" "- [ ] $*"
}

note_goal() {
  require_text "$@"
  append_to_section "Notes" "- $(timestamp): $*"
}

account_goal() {
  tokens_delta=0
  seconds_delta=0
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --tokens)
        tokens_delta="${2:-0}"
        shift 2
        ;;
      --tokens=*)
        tokens_delta="${1#--tokens=}"
        shift
        ;;
      --seconds)
        seconds_delta="${2:-0}"
        shift 2
        ;;
      --seconds=*)
        seconds_delta="${1#--seconds=}"
        shift
        ;;
      *)
        echo "Unknown account option: $1" >&2
        usage >&2
        exit 2
        ;;
    esac
  done

  if ! is_non_negative_integer "$tokens_delta"; then
    echo "--tokens must be a non-negative integer" >&2
    exit 2
  fi
  if ! is_non_negative_integer "$seconds_delta"; then
    echo "--seconds must be a non-negative integer" >&2
    exit 2
  fi

  require_goal_file
  db_account_usage "$tokens_delta" "$seconds_delta"
  ledger_status="$(db_status_value)"
  if [ "$ledger_status" = "budget_limited" ]; then
    set_markdown_state "budget_limited"
    append_to_section "Blockers" "- $(timestamp): Token budget reached. Wrap up without starting new substantive work."
  else
    touch_updated
  fi
  append_to_section "Evidence" "- $(timestamp): Accounting update: +${tokens_delta} tokens, +${seconds_delta} seconds."
  db_print_status
}

complete_goal() {
  require_text "$@"
  set_markdown_state "complete"
  db_set_state "complete"
  append_to_section "Evidence" "- $(timestamp): Completed: $*"
  echo "$(current_file)"
}

block_goal() {
  require_text "$@"
  set_markdown_state "blocked"
  db_set_state "blocked"
  append_to_section "Blockers" "- $(timestamp): $*"
  echo "$(current_file)"
}

pause_goal() {
  require_text "$@"
  set_markdown_state "paused"
  db_set_state "paused"
  append_to_section "Notes" "- $(timestamp): Paused: $*"
  echo "$(current_file)"
}

resume_goal() {
  require_text "$@"
  status="$(current_status)"
  if [ "$status" = "complete" ]; then
    echo "Cannot resume a complete goal." >&2
    exit 1
  fi
  if [ "$status" = "budget_limited" ]; then
    echo "Cannot resume a budget-limited goal without changing the budget." >&2
    exit 1
  fi
  set_markdown_state "active"
  db_set_state "active"
  append_to_section "Notes" "- $(timestamp): Resumed: $*"
  echo "$(current_file)"
}

archive_goal() {
  require_goal_file
  ensure_goal_dir
  status="$(current_status)"
  if [ "$status" = "active" ]; then
    set_markdown_state "paused"
    db_set_state "paused"
  fi

  goal_id="$(current_goal_id)"
  if [ -z "$goal_id" ]; then
    goal_id="$(date -u +"%Y%m%dT%H%M%SZ")-goal"
  fi
  dest="$(goal_dir)/archive/${goal_id}.md"
  mv "$(current_file)" "$dest"
  echo "$dest"
}

db_path_goal() {
  ensure_goal_dir
  printf '%s\n' "$(db_file)"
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
  account) account_goal "$@" ;;
  complete) complete_goal "$@" ;;
  block) block_goal "$@" ;;
  pause) pause_goal "$@" ;;
  resume) resume_goal "$@" ;;
  archive) archive_goal ;;
  db-path) db_path_goal ;;
  help|-h|--help) usage ;;
  *)
    usage >&2
    exit 2
    ;;
esac
