# zk notebook

Plans live in the user's [zk](https://github.com/zk-org/zk) notebook, next to their other notes.
The skill uses the notebook as it is: it never edits `.zk/config.toml` or `.zk/templates/`, never
adds groups, and never creates directories. zk stays the user's general note tool.

zk finds the notebook from `--notebook-dir`, then `ZK_NOTEBOOK_DIR`, then `[notebook] dir` in
`~/.config/zk/config.toml`, then a `.zk/` in the working directory or a parent.

## Check

```sh
zk list --quiet --no-pager --limit 1 >/dev/null 2>&1 && echo ok
```

Exit status 1 means no notebook. Do not create one: tell the user to run `zk init <dir>` and set
`ZK_NOTEBOOK_DIR` (or `[notebook] dir`).

## What a plan note looks like

`<skill-dir>/template.md`, passed with `zk new --template`:

```markdown
---
title: {{title}}
date: {{format-date now "%Y-%m-%d"}}
project: {{extra.project}}
tags: [plan, status/draft, project/{{extra.project}}]
---

{{content}}
```

The file name and directory come from the user's `[note]` configuration (by default a random
id such as `sfji.md` at the notebook root), or from a directory the user names.

## Facts the skill relies on

- `zk new --template <absolute path>` renders that template without touching the notebook's own
  templates; `--extra key=value` fills `{{extra.key}}`.
- `zk new` refuses to overwrite an existing note. With `--no-input` it opens the existing note
  instead and the piped content is dropped; check the printed file after saving.
- `zk new <dir>` needs `<dir>` to exist.
- `zk list` cannot filter on frontmatter values, only on tags. Status and project are therefore
  tags: `status/draft`, `status/active`, `status/done`, `project/<owner>/<repo>`.
- `--match` uses SQLite full-text search by default, which splits words on spaces and
  punctuation: `세션` does not find `세션을`. `--match-strategy re` (regular expression) and
  `exact` find substrings. zk has no lookup by note id; the id is the file name.
- zk re-indexes before each command, so notes edited in vim show up at once.
- Links between notes are `[[path]]` when the notebook's `link-format` is `wiki`, and
  `[title](path)` by default.
