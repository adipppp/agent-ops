# Command Code adapter

Tracks the Command Code harness configuration that belongs in version control:

- `settings.json` — copy of `~/.commandcode/settings.json` (permissions, hooks, compaction, disabled skills, feature models).
- `hooks/quiet_shell_guard.py` — `PreToolUse` guard for the `shell` matcher.
- `sync.sh` — pull/apply/diff adapter used by `scripts/sync.sh`.

## Why settings are copied and hooks are symlinked

- **`settings.json` is copied, never symlinked.** Command Code saves settings atomically (write temp + rename), which breaks symlinks. `sync.sh apply` backs up the live file to `settings.json.bak-<timestamp>` and copies the repo version over it.
- **Hooks are symlinked** from `~/.commandcode/hooks/` into `agents/commandcode/hooks/`, so edits in the repo take effect immediately without re-applying. Existing symlinks are replaced atomically with `ln -sfn`.

## Sync workflow

```sh
./scripts/sync.sh commandcode pull            # live -> repo (validates JSON, shows git status/diff)
./scripts/sync.sh commandcode pull --dry-run  # show what would be copied
./scripts/sync.sh commandcode diff             # diff live vs repo (read-only)
./scripts/sync.sh commandcode apply --dry-run  # show what would be applied
./scripts/sync.sh commandcode apply            # repo -> live (backup, copy settings, symlink hooks)
```

`pull` (non-dry-run) automatically runs `scripts/check-hygiene.sh`.

## Universal vs. Personal Keys

`agents/commandcode/settings.json` is the single source of truth for this adapter. When adopting the config on another machine, split its top-level keys by class:

| Key | Class | Notes |
| --- | --- | --- |
| `compactMode` | Universal optimization | Safe to adopt as-is. |
| `autoCompact` | Universal optimization | `autoCompact.default: 256000` is tuned for 1M-window models; keep an existing stricter value. |
| `subagentMaxTurns` | Universal optimization | Keep an existing stricter value. |
| `permissions.deny` | Universal optimization | Union-append without duplicating existing entries. |
| `hooks` | Universal optimization | `PreToolUse` guard on `shell`; requires `python3`. |
| `mods.sources` | Personal machine keys (do not copy to adopters) | Source list is specific to the author's setup. |
| `disabledSkills` | Personal machine keys (do not copy to adopters) | Tailored to the author's installed skill catalog. |

## Uninstall / Revert

```sh
# Restore the timestamped settings backup (use the path printed at apply time)
cp ~/.commandcode/settings.json.bak-<timestamp> ~/.commandcode/settings.json
python3 -m json.tool ~/.commandcode/settings.json > /dev/null

# Remove the guard hook (works for copied or symlinked installs)
rm -f ~/.commandcode/hooks/quiet_shell_guard.py
```

## Manual TUI Rebuild Checklist

Some settings live outside `settings.json` and must be restored from the TUI after a fresh machine or reset:

- `/effort <level>` *(optional, per model)* — only set for models that support it; Command Code stores this per model ID under `reasoningEffort` in `config.json` and falls back to the provider default when unset. Do not set a global `effort` string in `settings.json`, since it applies to every model.
- `/config` → Feature models → Sub-agent model: `meta/muse-ember-1.1`.
- `/statusline` → enable `Context used` and `Auto-compact point`.
- Keep project-specific MCP servers scoped to the repo's `.mcp.json` — never install them globally.

Third-party skills are not vendored here; only per-agent config (`disabledSkills`) is tracked.
