#!/usr/bin/env python3
"""PreToolUse guard: deny noisy shell commands and coach quieter retries."""
import json
import re
import shlex
import sys

LOCKFILES = {
    "package-lock.json", "pnpm-lock.yaml", "yarn.lock", "npm-shrinkwrap.json",
    "poetry.lock", "uv.lock", "Pipfile.lock", "Cargo.lock", "composer.lock",
    "Gemfile.lock", "go.sum", "bun.lockb", "bun.lock", "flake.lock",
}
BIG_SUFFIXES = (".min.js", ".min.css", ".js.map", ".css.map")

PIPE_TO_FILTER = re.compile(
    r"\|&?\s*(?:tail|head|grep|egrep|fgrep|rg|wc|jq|awk|sed|cut|sort|uniq|less|more|python3?)\b"
)
STDOUT_REDIRECT = re.compile(
    r"(?:^|\s)(?:(?:1)?>>?(?!&)|&>>?|>&(?!\d|-))\s*\S"
)
COMPOUND_SPLIT = re.compile(r"&&|\|\||;|\n")


def emit_deny(reason):
    payload = {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }
    }
    print(json.dumps(payload))
    sys.exit(0)


def is_filtered(seg):
    s = seg.replace("2>&1", "").replace("2>/dev/null", "").replace("2> /dev/null", "")
    if PIPE_TO_FILTER.search(s):
        return True
    if STDOUT_REDIRECT.search(s):
        return True
    return False


def tokenize(seg):
    try:
        return shlex.split(seg)
    except ValueError:
        return seg.split()


def flag_present(args, names):
    for a in args:
        for n in names:
            if a == n or a.startswith(n + "="):
                return True
    return False


def deny(seg, suggestion):
    reason = (
        "Command is likely to flood context: `%s`. Retry with: %s "
        "(prefix with CMD_RAW_OUTPUT=1 only if you truly need the full output)."
        % (seg.strip(), suggestion)
    )
    emit_deny(reason)


def check_segment(seg):
    tokens = tokenize(seg)
    if not tokens:
        return
    cmd = tokens[0]
    args = tokens[1:]

    # 1. cat/bat/more/less on lockfiles or minified/maps
    if cmd in ("cat", "bat", "more", "less"):
        for a in args:
            if a.startswith("-"):
                continue
            base = a.rsplit("/", 1)[-1]
            if base in LOCKFILES or base.endswith(BIG_SUFFIXES):
                deny(seg, "rg -n '<pattern>' %s | head -n 40  (or: head -n 40 %s | cut -c1-200)" % (a, a))
        return

    # 2. ls -R
    if cmd == "ls":
        for a in args:
            if a.startswith("-") and "R" in a:
                deny(seg, "rg --files | head -n 100  (or: find . -maxdepth 2 -type d)")
        return

    # 3/4. git diff / git log
    if cmd == "git":
        sub = None
        for i, a in enumerate(args):
            if not a.startswith("-"):
                sub = a
                break
        if sub == "diff":
            allow = flag_present(args, ("--stat", "--shortstat", "--numstat", "--name-only",
                                        "--name-status", "--summary", "--check", "-s"))
            if "--" in args:
                allow = True
            if not allow:
                deny(seg, "git diff --stat  (or: git diff -- <path>)")
            return
        if sub == "log":
            allow = flag_present(args, ("--oneline", "--stat", "--max-count", "-n"))
            if re.search(r"(?:^|\s)-\d+", seg):
                allow = True
            if not allow:
                deny(seg, "git log --oneline -n 20")
            return
        return

    # 5. pytest
    if cmd == "pytest" or (cmd.startswith("python") and "pytest" in args):
        allow = flag_present(args, ("-q", "--quiet", "--tb", "--maxfail", "-x"))
        if any(re.fullmatch(r"-[A-Za-z]*[qx][A-Za-z]*", a) for a in args):
            allow = True
        if not allow:
            deny(seg, "pytest -q --tb=short --maxfail=1")
        return

    # 6. vitest / jest / npm|pnpm|yarn|bun [run] test
    runner = None
    if cmd in ("vitest", "jest"):
        runner = cmd
    elif cmd in ("npx", "pnpm", "yarn", "bun", "npm") and len(args) >= 1:
        rest = args[1:] if args and args[0] in ("vitest", "jest") else None
        if rest is not None:
            runner = args[0]
        elif cmd in ("npm", "pnpm", "yarn", "bun"):
            if args[0] == "run" and len(args) >= 2 and args[1] == "test":
                runner = "test"
            elif args[0] == "test":
                runner = "test"
    if runner is not None:
        allow = flag_present(args, ("--silent", "--reporter", "--bail", "-q", "--quiet",
                                    "--testNamePattern", "-t"))
        if not allow:
            deny(seg, "npx vitest run --reporter=dot --bail=1  (or: pnpm test --silent)")
        return

    # 7. cargo test
    if cmd == "cargo" and args and args[0] == "test":
        if not flag_present(args, ("-q", "--quiet")):
            deny(seg, "cargo test -q")
        return

    # 8. go test -v ./...
    if cmd == "go" and args and args[0] == "test":
        if "-v" in args and any("..." in a for a in args):
            deny(seg, "go test ./...")
        return

    # 9. npm/pnpm/yarn install
    if cmd in ("npm", "pnpm", "yarn") and args:
        sub = args[0]
        if (cmd == "npm" and sub in ("install", "i", "ci")) or (cmd in ("pnpm", "yarn") and sub == "install"):
            if not flag_present(args, ("--silent", "--loglevel", "-q", "--quiet")):
                deny(seg, "%s %s --silent --loglevel=error" % (cmd, sub))
        return

    # 10. docker [compose] build
    if cmd == "docker":
        idx = 1
        if idx < len(args) and args[idx] == "compose":
            idx += 1
        if idx < len(args) and args[idx] == "build":
            if not flag_present(args, ("-q", "--quiet", "--progress=plain")):
                deny(seg, "docker %sbuild -q" % ("compose " if "compose" in args else ""))
        return


def main():
    try:
        raw = sys.stdin.read()
        payload = json.loads(raw) if raw.strip() else {}
    except Exception:
        return
    tool_input = payload.get("tool_input") or {}
    command = tool_input.get("command") if isinstance(tool_input, dict) else None
    if not isinstance(command, str) or not command.strip():
        return
    for seg in COMPOUND_SPLIT.split(command):
        seg = seg.strip()
        if not seg:
            continue
        if "CMD_RAW_OUTPUT=1" in seg:
            continue
        if is_filtered(seg):
            continue
        check_segment(seg)


if __name__ == "__main__":
    main()
