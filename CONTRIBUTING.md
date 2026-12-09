# Contributing to kojima-toolkit

Rules for people and coding agents working on this repository. `AGENTS.md` and `CLAUDE.md` are
symlinks to this file: edit `CONTRIBUTING.md` only.

## Layout

```
.claude-plugin/marketplace.json     Claude Code marketplace
.agents/plugins/marketplace.json    Codex marketplace
.cursor-plugin/marketplace.json     Cursor marketplace
package.json                        Pi package (loads plugins/*/skills) and the repository version
plugins/<name>/                     one plugin: plugin.json, package.json, .claude-plugin/,
                                    .codex-plugin/, .cursor-plugin/, skills/, hooks/
scripts/version.sh                  check or set the one version
.github/workflows/check.yml         CI: scripts/version.sh check
```

The root is a marketplace only; nothing at the root is a plugin.

## Adding a plugin

1. Create `plugins/<name>/` with the five manifests (`plugin.json`, `package.json`,
   `.claude-plugin/plugin.json`, `.codex-plugin/plugin.json`, `.cursor-plugin/plugin.json`) and
   `skills/`. Give them the repository's current version (`scripts/version.sh check` prints it).
2. Add an entry to each of the three marketplace files. Pi needs nothing: the root `package.json`
   loads `plugins/*/skills`.
3. Add the plugin to the table and a section in `README.md`, and a line in `CHANGELOG.md`.

## Checks before every commit

```bash
plugsmith doctor plugins/<name>    # what each client loads
plugsmith lint plugins/<name>      # manifests and skills, for every changed plugin
claude plugin validate .           # the marketplace
scripts/version.sh check           # one version everywhere (also run by CI)
```

## Versioning

**One version for the whole repository.** Every plugin's five manifests, every version in
`.claude-plugin/marketplace.json`, and the root `package.json` carry the same literal string. A
release of any plugin is a release of all of them, even those that did not change. The Codex and
Cursor marketplaces carry no version.

Never edit a version by hand. Use:

```bash
scripts/version.sh set X.Y.Z       # writes every file above, then checks
```

Which part moves, decided by what changed for someone who already installed the plugins:

- **Major (`X`)**: something installed stops working the same way: a plugin or skill is renamed
  or removed, or a skill's behaviour or files change incompatibly. While the version is `0.x`, such
  a change moves `Y` instead.
- **Minor (`Y`)**: a new plugin, or a new skill a user invokes.
- **Patch (`Z`)**: a fix or wording change in an existing skill, script, hook or reference.
- **Prerelease**: `X.Y.Z-alpha.N`, `-beta.N` or `-rc.N` for a build published for testing before
  `X.Y.Z`; the stable release drops the suffix.

## Releasing

1. `scripts/version.sh set X.Y.Z`
2. Add `## [X.Y.Z]` to `CHANGELOG.md` with what changed, by plugin.
3. Commit the version and changelog together, in one commit.
4. Tag the repository once, `vX.Y.Z` (porter's `release-tag` skill reads the root
   `package.json`), and push the tag. No per-plugin tags.
5. Create the GitHub release from the changelog (porter's `gh-release-note` skill).

## Writing skills

- Quote a frontmatter `description` that contains `: ` (colon and space); otherwise the YAML does
  not parse and every client silently skips the skill. `plugsmith lint` catches it.
- Keep scripts short, and prefer tools the user already has to new ones.
- A skill works on the user's data as the user's own: cartographer never changes the zk notebook's
  configuration or templates and creates nothing named after itself in the notebook.
- Test with throwaway locations, never the user's: `ZK_NOTEBOOK_DIR=$(mktemp -d)`,
  `XDG_DATA_HOME=$(mktemp -d)`, a temporary git repository. A pane opened with `rex split` or
  `tmux split-window` does not inherit your environment: pass what it needs explicitly.
- Verify a workflow with a real agent (for example `claude --plugin-dir plugins/<name>` in a
  terminal pane) before calling it done.

## Commits

- Imperative summary of 50 characters or less, then a short body on why.
- Write the message to a file and commit with `git commit -F <file>` (porter's `commit` skill).
- Agents add `Co-authored-by:` and `Assisted-By:` trailers naming the tool and model.
