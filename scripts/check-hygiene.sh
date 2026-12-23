#!/usr/bin/env bash
# Public-ready hygiene gate. Scans tracked + untracked non-ignored files
# (or staged files with --staged) for forbidden filenames, hardcoded home
# paths, the current username, and common secret patterns.
set -uo pipefail

MODE="all"
if [ "${1:-}" = "--staged" ]; then
  MODE="staged"
elif [ -n "${1:-}" ]; then
  echo "usage: $0 [--staged]" >&2
  exit 2
fi

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT" || exit 1

if [ "$MODE" = "staged" ]; then
  FILES="$(git diff --cached --name-only --diff-filter=ACM)"
else
  FILES="$(git ls-files --cached --others --exclude-standard)"
fi

FAILED=0

fail() {
  echo "FAIL: $1" >&2
  FAILED=1
}

check_filename() {
  f="$1"
  base="${f##*/}"
  case "$base" in
    auth.json|config.json|telemetry-install-id|trusted-projects.json)
      fail "$f: forbidden filename ($base)" ;;
    *.jsonl)
      fail "$f: forbidden filename (*.jsonl)" ;;
    *.bak*)
      fail "$f: forbidden filename (*.bak*)" ;;
  esac
}

# Built without writing the literal macOS home prefix into this script,
# so the scanner does not trip on its own definitions.
HOME_PREFIX="/$(printf '%s' 'Users')/"

SECRET_PATTERNS=(
  'AKIA[0-9A-Z]{16}'
  'gh[pousr]_[A-Za-z0-9]{30,}'
  'github_pat_[A-Za-z0-9_]{20,}'
  'glpat-[A-Za-z0-9_-]{20,}'
  'sk-ant-[A-Za-z0-9_-]{20,}'
  'sk-[A-Za-z0-9]{32,}'
  'xox[baprs]-[A-Za-z0-9-]{10,}'
  'AIza[0-9A-Za-z_-]{35}'
  '-----BEGIN [A-Z ]*PRIVATE KEY-----'
)

check_content() {
  f="$1"
  [ -f "$f" ] || return 0
  if grep -qFI -- "$HOME_PREFIX" "$f" 2>/dev/null; then
    fail "$f: contains a hardcoded macOS home path"
  fi
  if [ -n "${USER:-}" ] && grep -qFI -- "$USER" "$f" 2>/dev/null; then
    fail "$f: contains the current username"
  fi
  for pat in "${SECRET_PATTERNS[@]}"; do
    if grep -EqI -- "$pat" "$f" 2>/dev/null; then
      fail "$f: matches secret pattern ($pat)"
    fi
  done
}

while IFS= read -r f; do
  [ -z "$f" ] && continue
  check_filename "$f"
  check_content "$f"
done <<EOF
$FILES
EOF

if [ "$FAILED" -ne 0 ]; then
  echo "hygiene check FAILED" >&2
  exit 1
fi

echo "hygiene check passed"
