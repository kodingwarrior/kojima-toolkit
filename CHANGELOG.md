# Changelog

## [0.2.0]

- Renamed the plugin `shipit` to `porter`. Reinstall it as `porter@kojima-toolkit`.
- The repository is now a marketplace only: each plugin lives under `plugins/<name>/` with its own manifests, and `porter` is the first.
- Added a Cursor marketplace (`.cursor-plugin/marketplace.json`). The root `package.json` is the Pi package and loads the skills of every plugin (`plugins/*/skills`).
- New plugin `cartographer`: the `plan` skill keeps plans in a zk notebook and hands them to the user for review in vim with inline review marks (inspired by CriticMarkup); vim types the decision back into the agent's pane (Rex, tmux, herdr). Plans are ordinary notes told apart by tags; the notebook's configuration and templates are left alone. Every change is appended to a ledger in `~/.local/share/cartographer/`, shown to the agent at session start in Claude Code and Codex.
- `porter` no longer has `save-plan`, `load-plan`, `list-plans` and `cleanup-plans`: plans moved to `cartographer`. Plans in `~/.planvault` are not migrated.
- One version for the whole repository: every plugin and marketplace entry is `0.2.0`. `scripts/version.sh` checks and sets it, CI checks it, and `CONTRIBUTING.md` (linked as `AGENTS.md` and `CLAUDE.md`) describes versioning and releases.
- Codex `defaultPrompt` now points at `/gh-release-note` (was `/release-note`, which does not exist).

## [0.1.0]

- Skills: commit, ghpr, gh-issue-filer, gh-release-note, store-release-note, release-tag, save-plan, load-plan, list-plans, cleanup-plans.
- Manifests for Pi (package.json), Claude Code, Codex (plugin.json) and Cursor (.cursor-plugin/plugin.json, which Grok Bot also reads), aligned with plugsmith.
