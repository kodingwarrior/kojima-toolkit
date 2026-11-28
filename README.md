# kojima-toolkit

A plugin marketplace for AI coding agents. It ships one plugin, `shipit`.

## shipit

Minimal git workflow skills for AI coding agents: commit messages from staged changes, GitHub pull requests and issues, release notes and tags, and saved plans. One plugin for Pi, Claude Code, Codex and Cursor.

```sh
/plugin marketplace add kodingwarrior/kojima-toolkit   # Claude Code
/plugin install shipit@kojima-toolkit

codex plugin marketplace add kodingwarrior/kojima-toolkit   # Codex
codex plugin add shipit@kojima-toolkit
```

| Skill | What it does |
|---|---|
| `commit` | Commit staged changes with a generated message |
| `ghpr` | Open a pull request with a title and body from the commits |
| `gh-issue-filer` | File a GitHub issue after exploring the codebase |
| `gh-release-note` | Write release notes from commits since the last tag and create the GitHub release |
| `store-release-note` | Shorten the latest release notes for the App Store and Play Store |
| `release-tag` | Tag the current commit from the project's version file |
| `save-plan`, `load-plan`, `list-plans`, `cleanup-plans` | Keep plans and specs per project in a plan vault |

## Develop

The plugin is developed with [plugsmith](https://github.com/jaeyeol-yee/calliopi/tree/main/packages/plugsmith). The directory is its own marketplace for Claude Code (`.claude-plugin/marketplace.json`) and Codex (`.agents/plugins/marketplace.json`).

```bash
plugsmith lint                 # check every client's manifest and the skills
plugsmith install --yes        # install this working copy in Pi, Claude Code, Codex and Cursor
plugsmith reload               # after edits: copy again where a client copies, reload Pi
plugsmith status               # what each client has installed
plugsmith uninstall --yes      # put back what install replaced
```
