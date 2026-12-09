# Changelog

## [Unreleased]

- `octodesk`: `gh-todo inbox` lists the open issues that wait on you, every one: assigned to you, and with no assignee in your todo repository and in your own repositories. `inbox` and `list` print tab-separated rows with `# agent:` lines that tell the agent to render tables, and say whether each section is complete.

## [0.3.0]

- New plugin `octodesk`: the `gh-todo` skill lists your GitHub todos across repositories with gh (assigned to you, review requests including your teams, your pull requests, mentions), shows one, and opens, closes, assigns, labels, sets milestones or starts a branch. Every change is previewed with `--dry-run` and confirmed by you before it runs. Todos that belong to no repository go to a personal todo repository (`OCTODESK_TODO_REPO`, `git config --global octodesk.todo`, or `<you>/todo`).
- `cartographer`: the `plan` skill is now `zk-plan`, so it no longer collides with plan modes and other plan skills. Invoke it as `/zk-plan` (`cartographer:zk-plan` in Claude Code). Notes keep the `plan` tag; existing plans and the ledger work as before.
- `cartographer`: `zk-plan` takes subcommands (`help`, `list [all]`, `find`, `show`, `save`, `review`, `status`, `delete`, `history`), with a fixed help text and a table for `list`. It no longer hangs when there is no zk notebook.
- `cartographer`: `zk-plan init [<dir>]` creates a notebook when there is none, at the repository root or else `~/notes`, after the user agrees. The notebook root is now found the way zk finds it: a notebook holding the working directory wins over `ZK_NOTEBOOK_DIR`.
- `cartographer`: the mechanical part of `zk-plan` (finding the notebook, `list`, `find`, `show`, `history`, `init`, ledger lines) moved into `scripts/zk-plan.sh`. The agent runs it and shows its output instead of assembling zk commands, so answers come faster and always look the same. `SKILL.md` is half as long.
- `cartographer`: a plan title containing `: ` or quotes no longer breaks the note's frontmatter (the template quotes the title).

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
