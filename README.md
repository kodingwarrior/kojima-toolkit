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
| [`octodesk`](#octodesk) | Your GitHub todos across repositories, handled with gh after a dry-run preview |

## Install

```sh
/plugin marketplace add kodingwarrior/kojima-toolkit   # Claude Code
/plugin install porter@kojima-toolkit
/plugin install cartographer@kojima-toolkit
/plugin install octodesk@kojima-toolkit
# Claude Code 2.1.275 or later, in one step:
/plugin install porter --marketplace kodingwarrior/kojima-toolkit

codex plugin marketplace add kodingwarrior/kojima-toolkit   # Codex
codex plugin add porter@kojima-toolkit
codex plugin add cartographer@kojima-toolkit
codex plugin add octodesk@kojima-toolkit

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

## octodesk

One skill, `gh-todo`: your GitHub issues and pull requests across every repository, read live with [gh](https://cli.github.com). Nothing is stored locally.

| Command | What it does |
|---|---|
| `inbox [here\|<owner>\|<owner/repo>]` | The open issues that wait on you, every one (no limit): assigned to you, and with no assignee in your todo repository and in your own repositories. Pull requests are left to `list` |
| `list [here\|<owner>\|<owner/repo>] [assigned\|review\|mine\|mentions]` | Every open item in four sections: assigned to me, review requested (me or my teams), my pull requests, mentioning me; 20 per section unless `--limit N`. Each item appears once; the current repository's items come first |
| `show <ref>` | An issue or pull request with its state, checks and conversation |
| `add`, `done`, `assign`, `unassign`, `label`, `milestone` | Open an issue assigned to you, close, change assignees, labels or milestone |
| `start <ref>` | Create a branch linked to the issue (`gh issue develop`) and check it out |

`<ref>` is `#12` (current repository), `owner/repo#12` or a GitHub URL.

`inbox` and `list` print tab-separated rows under `#` lines: `# section:` names each section with its count and whether it is complete, `# note:` says what was left out, and `# agent:` tells the coding agent to show each section as a Markdown table. Run from a shell, the rows read as they are.

Todos that belong to no repository go to your **todo repository**: `OCTODESK_TODO_REPO`, else `git config --global octodesk.todo owner/repo`, else `<you>/todo` if it exists (a private repository is a good fit). `add` uses it outside a repository, or anywhere with `--todo`, and `#12` outside a repository refers to it. Its issues are assigned to you, so `list` shows them under "Assigned to me".

**Nothing reaches GitHub without your yes.** Every writing command first runs with `--dry-run`, which changes nothing and prints the target, the change, the full text to be published and the exact gh command. The agent shows it, asks, and runs the same command without `--dry-run` only after you confirm, in a later turn. Text you publish goes through a file (`--body-file`, `--comment-file`), so what you approved is what is sent.

For a second guard, let your agent run the script's reading commands and `--dry-run` without asking, and keep asking for everything else: in Claude Code, `permissions.ask` for `Bash` commands containing `gh-todo.sh` and an `allow` only for `list`, `show` and `--dry-run`; in Codex, its approval policy. The permission prompt then shows the exact command before it runs. Pi has no per-command approval and relies on the skill's rule.

Needs `gh`, logged in (`gh auth login`; `GH_HOST` for GitHub Enterprise). `list` runs four searches at once; GitHub allows 30 searches a minute, and each section shows at most 20 items unless you pass `--limit N` (it says when it cut the list).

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
