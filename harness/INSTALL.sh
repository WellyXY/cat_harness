#!/usr/bin/env bash
# Install the Catnip Harness into another Claude Code project.
#
# Usage:
#   ./INSTALL.sh <path-to-target-project> [--force]
#
# Copies:
#   agents/*.md   → <target>/.claude/agents/
#   skills/*      → <target>/.claude/skills/
#   bin/*.py      → <target>/bin/
#
# By default, refuses to overwrite existing files (prints a list and exits).
# Pass --force to overwrite.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="${1:-}"
FORCE=0

if [[ "${2:-}" == "--force" ]]; then
  FORCE=1
fi

if [[ -z "$TARGET" ]]; then
  echo "Usage: $0 <path-to-target-project> [--force]" >&2
  exit 1
fi

if [[ ! -d "$TARGET" ]]; then
  echo "✗ Target does not exist or is not a directory: $TARGET" >&2
  exit 1
fi

TARGET="$(cd "$TARGET" && pwd)"

echo "Installing Catnip Harness into: $TARGET"
echo "  source: $HERE"
echo

# 1. Collect what would be installed and what already exists.
declare -a planned conflicts

collect() {
  local src_dir="$1"
  local dest_dir="$2"
  while IFS= read -r -d '' f; do
    local rel="${f#$src_dir/}"
    local dest="$dest_dir/$rel"
    planned+=("$src_dir|$rel|$dest")
    if [[ -e "$dest" ]]; then
      conflicts+=("$dest")
    fi
  done < <(find "$src_dir" -type f -print0)
}

collect "$HERE/agents"  "$TARGET/.claude/agents"
collect "$HERE/skills"  "$TARGET/.claude/skills"
collect "$HERE/bin"     "$TARGET/bin"

echo "Files to install: ${#planned[@]}"
echo "Existing files in target that would be overwritten: ${#conflicts[@]}"
if (( ${#conflicts[@]} > 0 )); then
  for c in "${conflicts[@]}"; do echo "  ! $c"; done
  if (( FORCE == 0 )); then
    echo
    echo "Refusing to overwrite. Re-run with --force to proceed." >&2
    exit 2
  fi
fi

echo

# 2. Actually copy.
for entry in "${planned[@]}"; do
  IFS='|' read -r src_dir rel dest <<< "$entry"
  mkdir -p "$(dirname "$dest")"
  cp "$src_dir/$rel" "$dest"
  echo "  + $dest"
done

echo
echo "✓ Installed ${#planned[@]} file(s)."
echo
echo "Next steps in $TARGET:"
echo "  1. export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1"
echo "  2. Open Claude Code in that project."
echo "  3. Type a Catnip trigger sentence — the catnip-flow skill will auto-load."
