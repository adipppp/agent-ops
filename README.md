# agent-ops

Standalone, harness-agnostic Git repository for AI coding-agent operations: token-optimization playbooks, audits, hygiene tooling, and thin per-agent configuration adapters.

## Layout

```text
.
├── .gitignore
├── README.md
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
