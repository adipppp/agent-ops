# Adopter Setup Prompt

Clone this repository locally before starting. If you want to receive updates later, keep the clone somewhere permanent — re-running the same prompt after `git pull` is safe and idempotent. Point your coding agent at the local clone and paste the prompt block below.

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
