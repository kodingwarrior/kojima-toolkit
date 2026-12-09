# zk notebook setup

Plans live in a [zk](https://github.com/zk-org/zk) notebook, outside any repository. zk finds
the notebook from `--notebook-dir`, then `ZK_NOTEBOOK_DIR`, then `[notebook] dir` in
`~/.config/zk/config.toml`, then a `.zk/` in the working directory or a parent.

## Check

```sh
zk list --quiet --no-pager --limit 1 >/dev/null 2>&1 && echo ok
```

Exit status 1 means no notebook. Do not create one silently: tell the user to run
`zk init <dir>` and set `ZK_NOTEBOOK_DIR` (or `[notebook] dir`).

## The `plans` group (once per notebook)

Ask before changing the user's notebook. Append to `<notebook>/.zk/config.toml`:

```toml
[group.plans]
paths = ["plans", "plans/**"]

[group.plans.note]
filename = "{{slug title}}-{{id}}"
template = "plan.md"
```

Write `<notebook>/.zk/templates/plan.md`:

```markdown
---
title: {{title}}
date: {{format-date now "%Y-%m-%d"}}
project: {{extra.project}}
tags: [plan, status/draft, project/{{extra.project}}]
---

{{content}}
```

## Facts the skill relies on

- `zk new` refuses to overwrite an existing note. With `--no-input` it opens the existing note
  instead and the piped content is dropped; the random `{{id}}` in the filename avoids that.
- `zk new` needs the directory to exist: `mkdir -p` it first.
- Titles are slugged into the filename (Korean is romanized); the title itself stays in the
  frontmatter.
- `zk list` cannot filter on frontmatter values, only on tags. Status and project are therefore
  tags: `status/draft`, `status/active`, `status/done`, `project/<owner>/<repo>`.
- `--match` uses SQLite full-text search by default, which splits words on spaces and
  punctuation: `세션` does not find `세션을`. `--match-strategy re` (regular expression) and
  `exact` find substrings. zk has no lookup by note id; the id is the end of the filename.
- zk re-indexes before each command, so notes edited in vim show up at once.
- Links between notes are `[[path]]` when the notebook's `link-format` is `wiki`.
