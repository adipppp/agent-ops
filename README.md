# agent-ops

Standalone, harness-agnostic Git repository for AI coding-agent operations: token-optimization playbooks, audits, hygiene tooling, and thin per-agent configuration adapters.

## Adopter Quickstart

```sh
git clone <repo-url> agent-ops
cd agent-ops
```

No remote URL is baked into this guide — substitute the URL of your clone or fork for `<repo-url>`. Then paste the prompt block below into your coding agent pointed at the local clone. It handles inspection, a selective merge, and verification in one approval step, and can be re-run after `git pull`. (The same prompt is available standalone in [`SETUP_PROMPT.md`](./SETUP_PROMPT.md).)

```text
You are helping me adopt the agent-ops token-optimization setup on this machine. Follow these steps in order.

## Hard boundaries
- Never read, copy, modify, or print credentials or runtime state: `auth.json`, `config.json`, `telemetry-install-id`, `trusted-projects.json`, `notify.json`, `history.jsonl`, `projects/`, `file-history/`, `cache/`, `logs/`, `taste/`.
- Never copy the author's personal `disabledSkills` or `mods.sources` values.
- Never hardcode usernames or absolute home paths — use `$HOME` or `~`.
- Keep all diagnostics and skill counts in-chat only — never write personal stats, paths, or repo names into tracked files inside the cloned repo. Only save raw output to gitignored `audits/local/` if I explicitly ask.
- Never require me to run `/context` manually or look up specs before starting.

## Step 1 — Preflight & read-only inspect
- Confirm the path to the local clone. If you are not already inside it, ask me for the clone path rather than fetching files from remote URLs.
- Detect the active coding-agent harness, the OS/shell, and whether `python3` is available.
- Check whether the active model's context window can be read directly from local config (do not stop to ask me to look it up).
- Inspect global user config only (e.g., `~/.commandcode/` or the detected agent's global equivalent). Touch project-level config (such as `.commandcode/settings.local.json` and `.git/info/exclude`) only if I am inside a project repo and explicitly opt in.
- Audit my installed skills read-only (counts, obvious overlap, frontmatter size) to propose tailored disable candidates.

## Step 2 — Harness routing & merge plan
- Command Code: read `agents/commandcode/settings.json`, `agents/commandcode/hooks/quiet_shell_guard.py`, and the key-classification table in `agents/commandcode/README.md`. Plan a conservative, non-destructive additive merge:
  - Union-append `permissions.deny` and `hooks.PreToolUse` without duplicating existing entries.
  - Preserve all unrelated existing keys (`mods`, existing `disabledSkills`, allow rules, etc.).
  - Keep any stricter existing threshold (`autoCompact`, `subagentMaxTurns`) instead of loosening it, and flag any conflicts.
  - Apply `autoCompact.default: 256000` only if a 1M context window is confirmed locally; otherwise leave `autoCompact` unset (or keep the existing value) with a one-line note that `256000` is tuned for 1M-window models.
  - If `python3` is missing, skip installing `quiet_shell_guard.py` and warn why.
  - Default to copying `agents/commandcode/hooks/quiet_shell_guard.py` (preserving `+x`) into `~/.commandcode/hooks/`. Mention symlinking only as an opt-in if I explicitly confirm I am keeping a permanent clone.
  - Idempotent re-runs after `git pull`: skip keys/rules already present, diff any existing copied `quiet_shell_guard.py` against the repo copy, and propose only new or changed items.
- Any other harness (no `agents/<name>/` folder yet): stay advisory by default. Map the levers from `playbooks/token-optimization.md` onto that agent's verified official docs (never invent config keys), make any native edits strictly opt-in, and never blindly port Command Code's hook I/O contract.

## Step 3 — One single approval checkpoint
Bundle everything into one concise message and wait for a single reply (e.g., `yes`, or `yes, skip skills`) before writing any file:
- Exact proposed diff (plus any conflicts flagged)
- Short optional list of skill-disable picks tailored to my installed catalog
- Hook mode: copy by default (or symlink if I confirm a permanent clone)
- Exact backup path that will be created before writing
- Practical side effects (e.g., bare `git diff` and direct lockfile reads will be intentionally blocked once the hook and deny rules are active)

## Step 4 — Apply, verify & hand off
- Back up the live config to a timestamped backup file (e.g., `~/.commandcode/settings.json.bak-<timestamp>`) before editing, validate JSON with `python3 -m json.tool`, apply the approved merge, and install the hook if approved.
- If `quiet_shell_guard.py` was installed, run the 7-case stdin smoke test against the installed hook and report exact pass/fail results:
  - `git diff` → DENY
  - `git diff | head -50` → PASS
  - `git diff | tail -n 40` → PASS
  - `git diff --stat` → PASS
  - `CMD_RAW_OUTPUT=1 git diff` → PASS
  - `cat pnpm-lock.yaml` → DENY
  - `cat pnpm-lock.yaml | head -n 20` → PASS
- Print the exact backup path and a copy-paste rollback command (restore the backup config and remove the copied or symlinked hook).
- For Command Code, print the out-of-`settings.json` tweaks from `agents/commandcode/README.md` (sub-agent model, `/statusline`, optional per-model `/effort`) as an optional, non-blocking "finish whenever you want" block — do not ask me to complete them during setup.
- End with a single line pointing to `playbooks/token-optimization.md` for optional Phase 2 levers (shell compressor, tighter compaction, extra MCPs) only after 2–3 real coding sessions — do not install Phase 2 tools during initial setup.
```

Prefer manual setup? See [`agents/commandcode/README.md`](./agents/commandcode/README.md) for Command Code keys and sync commands, and [`playbooks/token-optimization.md`](./playbooks/token-optimization.md) for harness-agnostic levers.

## Layout

```text
.
├── .gitignore
├── README.md
├── SETUP_PROMPT.md
├── audits/
│   └── 2026-12-23-phase-1.md
├── playbooks/
│   └── token-optimization.md
├── scripts/
│   ├── sync.sh
│   └── check-hygiene.sh
└── agents/
    └── commandcode/
        ├── README.md
        ├── sync.sh
        ├── settings.json
        └── hooks/
            └── quiet_shell_guard.py
```

## Design principles

- **Harness-agnostic core + thin per-agent adapters.** Playbooks and audit methodology stay generic; `agents/<name>/` holds only the adapter for that harness.
- **Public-ready hygiene from commit #1.** No secrets, usernames, absolute home paths, or private repo names in Git history. `scripts/check-hygiene.sh` enforces this.
- **No vendored third-party skills.** Only per-agent config (such as `disabledSkills`) is tracked; skills are never copied into this repo.

## Quickstart

```sh
# Sync configuration for an agent (pull from live, apply to live, or diff)
./scripts/sync.sh commandcode pull
./scripts/sync.sh commandcode diff
./scripts/sync.sh commandcode apply --dry-run
./scripts/sync.sh commandcode apply

# All adapters at once
./scripts/sync.sh all pull

# Public-ready hygiene gate (tracked + untracked non-ignored, or --staged)
./scripts/check-hygiene.sh
./scripts/check-hygiene.sh --staged
```

`pull` validates JSON, copies live config into the repo, prints `git status -s` + `git diff --stat`, and automatically runs the hygiene check.
