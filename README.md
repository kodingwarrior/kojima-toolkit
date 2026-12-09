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
| [`cartographer`](#cartographer) | Plans in a zk notebook, reviewed in vim with CriticMarkup |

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

One skill, `plan`: save, find and load plans as notes in your [zk](https://github.com/zk-org/zk) notebook (`plans/<repo>/`), and review them in vim beside the agent.

1. The agent opens the plan in vim in a pane beside it (Rex, tmux or herdr).
2. You mark it up with [CriticMarkup](https://github.com/CriticMarkup/CriticMarkup-toolkit) (`{>>comment<<}`, `{--delete--}`, `{++add++}`, `{~~old~>new~~}`) and finish with `:Approve`, `:RequestChanges` or `:Dismiss`.
3. vim writes the decision into the note's frontmatter and types one line into the agent's pane; the agent reads the note and revises the plan.

Needs `zk`, and `vim` (8 or later; `review.vim` also runs in `nvim`, but reviews open in `vim` unless you ask). Without a terminal multiplexer the agent gives you the vim command and you tell it when you are done. Status and project are tags (`status/draft|active|done`, `project/<owner>/<repo>`), so `zk list plans --tag …` finds them from the shell too.

## Develop

Plugins are developed with [plugsmith](https://github.com/jaeyeol-yee/calliopi/tree/main/packages/plugsmith), one plugin at a time:

```bash
plugsmith doctor plugins/porter          # what each client loads
plugsmith lint plugins/porter            # check every client's manifest and the skills
plugsmith install plugins/porter --yes   # install this working copy in Pi, Claude Code, Codex and Cursor
plugsmith reload plugins/porter          # after edits: copy again where a client copies, reload Pi
plugsmith uninstall plugins/porter --yes # put back what install replaced
```

To add a plugin, create `plugins/<name>/` with its manifests, then add an entry to each of the three marketplace files. Pi needs no change: the root `package.json` loads `plugins/*/skills`, so every plugin's skills load in Pi (turn some off with `pi config`). Keep the version the same in the plugin's manifests and the marketplace entries.
