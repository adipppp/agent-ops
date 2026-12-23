#!/usr/bin/env bash
# Top-level dispatcher: ./scripts/sync.sh <agent|all> <pull|apply|diff> [--dry-run]
set -euo pipefail

usage() {
  echo "usage: $0 <agent|all> <pull|apply|diff> [--dry-run]" >&2
  exit 2
}

[ $# -ge 2 ] && [ $# -le 3 ] || usage

AGENT="$1"
ACTION="$2"
FLAG="${3:-}"

case "$ACTION" in
  pull|apply|diff) ;;
  *) usage ;;
esac

case "$FLAG" in
  ""|--dry-run) ;;
  *) usage ;;
esac

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

run_agent() {
  name="$1"
  script="agents/$name/sync.sh"
  if [ ! -f "$script" ]; then
    echo "unknown agent: $name (missing $script)" >&2
    exit 2
  fi
  if [ -n "$FLAG" ]; then
    "$script" "$ACTION" "$FLAG"
  else
    "$script" "$ACTION"
  fi
}

case "$AGENT" in
  all)
    found=0
    for script in agents/*/sync.sh; do
      [ -f "$script" ] || continue
      found=1
      name="$(basename "$(dirname "$script")")"
      run_agent "$name"
    done
    if [ "$found" -eq 0 ]; then
      echo "no agent sync scripts found" >&2
      exit 2
    fi
    ;;
  *)
    run_agent "$AGENT"
    ;;
esac

if [ "$ACTION" = "pull" ] && [ "$FLAG" != "--dry-run" ]; then
  "$REPO_ROOT/scripts/check-hygiene.sh"
fi
