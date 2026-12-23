#!/usr/bin/env bash
# Command Code adapter: pull/apply/diff live settings and hooks.
# usage: ./agents/commandcode/sync.sh <pull|apply|diff> [--dry-run]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_SETTINGS="$SCRIPT_DIR/settings.json"
REPO_HOOKS_DIR="$SCRIPT_DIR/hooks"
LIVE_DIR="$HOME/.commandcode"
LIVE_SETTINGS="$LIVE_DIR/settings.json"
LIVE_HOOKS_DIR="$LIVE_DIR/hooks"

usage() {
  echo "usage: $0 <pull|apply|diff> [--dry-run]" >&2
  exit 2
}

ACTION=""
DRY_RUN=0
for arg in "$@"; do
  case "$arg" in
    pull|apply|diff)
      [ -z "$ACTION" ] || usage
      ACTION="$arg"
      ;;
    --dry-run)
      DRY_RUN=1
      ;;
    *)
      usage
      ;;
  esac
done
[ -n "$ACTION" ] || usage

validate_settings() {
  python3 -m json.tool "$1" > /dev/null
}

repo_hooks() {
  shopt -s nullglob
  HOOKS=("$REPO_HOOKS_DIR"/*.py)
  shopt -u nullglob
}

do_pull() {
  if [ ! -f "$LIVE_SETTINGS" ]; then
    echo "missing live settings: $LIVE_SETTINGS" >&2
    exit 1
  fi
  validate_settings "$LIVE_SETTINGS"

  shopt -s nullglob
  live_hooks=("$LIVE_HOOKS_DIR"/*.py)
  shopt -u nullglob

  if [ "$DRY_RUN" -eq 1 ]; then
    echo "would copy $LIVE_SETTINGS -> $REPO_SETTINGS"
    if [ "${#live_hooks[@]}" -gt 0 ]; then
      for h in "${live_hooks[@]}"; do
        echo "would copy $h -> $REPO_HOOKS_DIR/$(basename "$h")"
      done
    fi
    return
  fi

  cp "$LIVE_SETTINGS" "$REPO_SETTINGS"
  validate_settings "$REPO_SETTINGS"
  mkdir -p "$REPO_HOOKS_DIR"
  if [ "${#live_hooks[@]}" -gt 0 ]; then
    for h in "${live_hooks[@]}"; do
      cp "$h" "$REPO_HOOKS_DIR/$(basename "$h")"
      chmod +x "$REPO_HOOKS_DIR/$(basename "$h")"
    done
  fi
  echo "pulled live Command Code config into $SCRIPT_DIR"
  (cd "$REPO_DIR" && git status -s && echo "---" && git diff --stat)
}

do_apply() {
  if [ ! -f "$REPO_SETTINGS" ]; then
    echo "missing repo settings: $REPO_SETTINGS" >&2
    exit 1
  fi
  validate_settings "$REPO_SETTINGS"
  repo_hooks

  if [ "$DRY_RUN" -eq 1 ]; then
    echo "would copy $REPO_SETTINGS -> $LIVE_SETTINGS (copy, never symlink)"
    if [ -f "$LIVE_SETTINGS" ]; then
      echo "would back up existing live settings to $LIVE_SETTINGS.bak-<timestamp>"
    fi
    if [ "${#HOOKS[@]}" -gt 0 ]; then
      for h in "${HOOKS[@]}"; do
        echo "would symlink $LIVE_HOOKS_DIR/$(basename "$h") -> $h"
      done
    fi
    return
  fi

  mkdir -p "$LIVE_DIR" "$LIVE_HOOKS_DIR"
  if [ -f "$LIVE_SETTINGS" ]; then
    backup="$LIVE_SETTINGS.bak-$(date +%Y%m%d-%H%M%S)"
    cp "$LIVE_SETTINGS" "$backup"
    echo "backed up live settings to $backup"
  fi
  cp "$REPO_SETTINGS" "$LIVE_SETTINGS"
  echo "copied settings.json -> $LIVE_SETTINGS"
  if [ "${#HOOKS[@]}" -gt 0 ]; then
    for h in "${HOOKS[@]}"; do
      name="$(basename "$h")"
      ln -sfn "$h" "$LIVE_HOOKS_DIR/$name"
      echo "symlinked $LIVE_HOOKS_DIR/$name -> $h"
    done
  fi
}

show_diff() {
  live="$1"
  repo="$2"
  label="$3"
  if [ -f "$live" ] || [ -L "$live" ]; then
    if diff -u "$live" "$repo"; then
      echo "identical: $label"
    fi
  else
    echo "missing live file: $live"
  fi
}

do_diff() {
  show_diff "$LIVE_SETTINGS" "$REPO_SETTINGS" "settings.json"
  repo_hooks
  if [ "${#HOOKS[@]}" -gt 0 ]; then
    for h in "${HOOKS[@]}"; do
      name="$(basename "$h")"
      show_diff "$LIVE_HOOKS_DIR/$name" "$h" "hooks/$name"
    done
  fi
  exit 0
}

case "$ACTION" in
  pull) do_pull ;;
  apply) do_apply ;;
  diff) do_diff ;;
esac
