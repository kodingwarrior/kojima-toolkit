# kojima-toolkit

A plugin marketplace for AI coding agents (Pi, Claude Code, Codex, Cursor). Each plugin lives in its own directory under `plugins/`.

```
.claude-plugin/marketplace.json     # Claude Code marketplace
.agents/plugins/marketplace.json    # Codex marketplace
.cursor-plugin/marketplace.json     # Cursor marketplace
package.json                        # Pi package: loads the skills of every plugin
plugins/
  porter/                           # each plugin has its own manifests and skills
  cartographer/
```

| Plugin | What it does |
|---|---|
| [`porter`](#porter) | Git workflow: commits, pull requests, issues, release notes and tags |
| [`cartographer`](#cartographer) | Plans in a zk notebook, reviewed in vim with inline marks |

## Install

```sh
/plugin marketplace add kodingwarrior/kojima-toolkit   # Claude Code
/plugin install porter@kojima-toolkit
/plugin install cartographer@kojima-toolkit
# Claude Code 2.1.275 or later, in one step:
/plugin install porter --marketplace kodingwarrior/kojima-toolkit

codex plugin marketplace add kodingwarrior/kojima-toolkit   # Codex
codex plugin add porter@kojima-toolkit
codex plugin add cartographer@kojima-toolkit

pi install git:github.com/kodingwarrior/kojima-toolkit   # Pi
```

## porter

| Skill | What it does |
|---|---|
| `commit` | Commit staged changes with a generated message |
| `ghpr` | Open a pull request with a title and body from the commits |
| `gh-issue-filer` | File a GitHub issue after exploring the codebase |
| `gh-release-note` | Write release notes from commits since the last tag and create the GitHub release |
| `store-release-note` | Shorten the latest release notes for the App Store and Play Store |
| `release-tag` | Tag the current commit from the project's version file |

## cartographer

One skill, `zk-plan`: save, find and load plans as notes in your [zk](https://github.com/zk-org/zk) notebook, and review them in vim beside the agent. The notebook stays yours: the skill does not change its configuration or templates and does not create directories; plans are ordinary notes told apart by tags.

1. The agent opens the plan in vim in a pane beside it (Rex, tmux or herdr).
2. You mark it up with inline review marks (`{>>comment<<}`, `{--delete--}`, `{++add++}`, `{~~old~>new~~}`, highlighted in vim). Every `:w` is sent to the agent; `:Approve`, `:RequestChanges` or `:Dismiss` sends a decision; `:q` closes (without a decision, the agent hears that too).
3. vim types one line into the agent's pane for each of these. On `:RequestChanges` the agent revises the note, and vim shows the revision in the same window for another round.

Needs `zk`, and `vim` (8 or later; `review.vim` also runs in `nvim`, but reviews open in `vim` unless you ask). Without a terminal multiplexer the agent gives you the vim command and you tell it when you are done. Status and project are tags (`status/draft|active|done`, `project/<owner>/<repo>`), so `zk list --tag plan …` finds them from the shell too.

Every change to a plan (saved, revised, review requested or decided, status, deleted) is appended to a ledger, `${XDG_DATA_HOME:-~/.local/share}/cartographer/ledger.jsonl`, outside the notebook; vim writes the review decisions itself. The agent reads the project's recent entries when it uses the skill, and a `SessionStart` hook puts them in the context of every new session in Claude Code (verified). Codex reads the same `hooks/hooks.json` by its documentation (trust it in `/hooks`); this has not been tried.

### Inspired by

cartographer borrows ideas, not code, from these projects; it is not compatible with them and not affiliated with them.

- [plannotator](https://github.com/backnotprop/plannotator): the plan review loop, where the user annotates a plan and the decision goes back to the agent. cartographer does it in vim instead of a browser.
- [plannotator-tui](https://github.com/plannotator/plannotator-tui): sending a review to the agent's pane in a terminal multiplexer.
- [Beads](https://github.com/gastownhall/beads) and [Backlog.md](https://github.com/MrLesk/Backlog.md): telling the agent what changed at the start of a session.
- [CriticMarkup](https://github.com/CriticMarkup/CriticMarkup-toolkit): the look of the review marks. cartographer reads only five of them, its own way, and implements no CriticMarkup processor.

It uses [zk](https://github.com/zk-org/zk) for the notebook, and the command-line tools of Rex, tmux and [herdr](https://herdr.dev) to open panes and type into them.

## Develop

Plugins are developed with [plugsmith](https://github.com/jaeyeol-yee/calliopi/tree/main/packages/plugsmith), one plugin at a time:

```bash
plugsmith doctor plugins/porter          # what each client loads
plugsmith lint plugins/porter            # check every client's manifest and the skills
plugsmith install plugins/porter --yes   # install this working copy in Pi, Claude Code, Codex and Cursor
plugsmith reload plugins/porter          # after edits: copy again where a client copies, reload Pi
plugsmith uninstall plugins/porter --yes # put back what install replaced
```

The whole repository has one version: `scripts/version.sh check` verifies it (CI runs it on every push and pull request) and `scripts/version.sh set X.Y.Z` changes it everywhere. Adding a plugin, versioning and releasing are described in [CONTRIBUTING.md](CONTRIBUTING.md); `AGENTS.md` and `CLAUDE.md` link to it for coding agents. Pi loads every plugin's skills through the root `package.json` (`plugins/*/skills`); turn some off with `pi config`.
