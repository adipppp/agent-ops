# Token Optimization Playbook

Harness-agnostic operating playbook for keeping context lean while preserving coding quality. Apply changes in the order below; measure at each gate before escalating.

## 1. Audit first

1. **Measure the baseline context floor** — startup system prompt, tool catalog, skill catalog, memory, and MCP definitions.
2. **Apply lossless / low-risk cuts:**
   - Prune skill and tool catalogs (disable skills not used in this project, scope MCP to the repo).
   - Add read-deny globs for lockfiles, minified bundles, source maps, and generated directories.
   - Bound shell output at the tool layer (guards/hooks that deny unbounded commands and suggest filtered retries).
   - Set compaction caps (`compactMode`, `autoCompact` threshold, sub-agent turn limits).
   - Route read-only sub-agents to a cheaper model.
3. **Re-measure** the context floor and confirm the win.
4. Only after re-measuring, consider lossy compression.

## 2. Prompt-cache hygiene

- Avoid mid-session changes to model, reasoning effort, system prompt, or MCP configuration — each change invalidates the cached prefix.
- Keep stable settings (permissions, hooks, skills) fixed for the duration of a session; change them between sessions.
- Prefer starting a fresh session over mutating config mid-conversation when a change is unavoidable.

## 3. Session habits

- Clear context between unrelated tasks.
- Compact at clean milestones (after a plan is complete, before starting a new phase), not mid-edit.
- Use side-lookup commands / read-only sub-agents for exploratory breadth when the harness supports them.
- Reference file paths and line ranges instead of pasting large files.
- Route bulky command output to scratch/temp files and read only the relevant slices.
- Avoid unnecessary screenshots; describe or extract text when possible.

## 4. Phase 2 escalation gates

Trigger only if real sessions still show heavy mid-session context burn after Phase 1:

- Shell output compressor (e.g. `rtk`).
- Tighter auto-compact threshold (`128k`).
- Deduplicate overlapping global vs. project skills.
- Local AST / code-graph MCP server for structural queries instead of broad file reads.
- On-demand terse output mode.

## Model-Specific Notes

### DeepSeek V4.1 Flash: Reasoning-Token Overhead

- **Default behavior:** Thinking mode is enabled by default (`reasoning_effort: high` on DeepSeek's API, including `V4.1-Flash-1214`). Reasoning traces bill at the output-token rate and share the same `max_tokens` budget as the visible reply.
- **Failure mode:** Long reasoning chains can exhaust `max_tokens` (e.g., 16K–64K) before emitting visible output, returning empty `content` with `finish_reason: "length"`.
- **Mitigation:**
  - Set `reasoning_effort` explicitly per model rather than relying on provider defaults, which have shifted across checkpoints (`V4.1-Flash` / `1017` / `1214`).
  - Default to `low` for routine coding and edits; escalate to `high` or `max` only on hard debugging or architecture tasks.
  - When using `high`/`max`, ensure `max_tokens` is high enough (64K+, or 256K where supported) so reasoning does not starve the final answer.
