#!/usr/bin/env bash
set -euo pipefail

RAW_BASE="https://raw.githubusercontent.com/brandonbryant12/copilot-goal/main"
TARGET_REPO="."
INSTALL_PROMPT=1
INSTALL_SKILL=1
OVERWRITE=1

usage() {
  cat <<'EOF'
Usage:
  install.sh [--repo PATH] [--prompt-only | --skill-only] [--no-overwrite]
             [--raw-base URL]

Installs copilot-goal into a repository:
  .github/prompts/goal.prompt.md
  .github/skills/goal/SKILL.md
  .github/skills/goal/scripts/goal.sh
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --repo)
      TARGET_REPO="${2:-}"
      shift 2
      ;;
    --prompt-only)
      INSTALL_SKILL=0
      shift
      ;;
    --skill-only)
      INSTALL_PROMPT=0
      shift
      ;;
    --no-overwrite)
      OVERWRITE=0
      shift
      ;;
    --raw-base)
      RAW_BASE="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [ -z "$TARGET_REPO" ]; then
  echo "--repo requires a path" >&2
  exit 2
fi

TARGET_REPO="$(cd "$TARGET_REPO" && pwd)"
SCRIPT_PATH="$0"
if [ "${BASH_SOURCE+set}" = "set" ] && [ "${BASH_SOURCE[0]-}" != "" ]; then
  SCRIPT_PATH="${BASH_SOURCE[0]}"
fi
SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" 2>/dev/null && pwd || pwd)"
LOCAL_ROOT="$(cd "$SCRIPT_DIR/.." 2>/dev/null && pwd || pwd)"

copy_asset() {
  rel="$1"
  dest="$2"
  mkdir -p "$(dirname "$dest")"
  if [ -f "$dest" ] && [ "$OVERWRITE" -eq 0 ]; then
    echo "skip existing $dest"
    return
  fi
  if [ -f "$LOCAL_ROOT/$rel" ]; then
    cp "$LOCAL_ROOT/$rel" "$dest"
  else
    curl -fsSL "$RAW_BASE/$rel" -o "$dest"
  fi
}

if [ "$INSTALL_PROMPT" -eq 1 ]; then
  copy_asset ".github/prompts/goal.prompt.md" "$TARGET_REPO/.github/prompts/goal.prompt.md"
fi

if [ "$INSTALL_SKILL" -eq 1 ]; then
  copy_asset "skills/goal/SKILL.md" "$TARGET_REPO/.github/skills/goal/SKILL.md"
  copy_asset "skills/goal/scripts/goal.sh" "$TARGET_REPO/.github/skills/goal/scripts/goal.sh"
  chmod +x "$TARGET_REPO/.github/skills/goal/scripts/goal.sh"
fi

echo "Installed copilot-goal into $TARGET_REPO"
echo "Use it in VS Code Copilot Chat with: /goal <objective>"
