---
name: plan
description: 'Save, find, load and review plans and specs in the user''s zk notebook, and hand a plan to the user for review in vim with inline review marks. Use when the user wants to save or persist a plan, recall or list saved plans, mark a plan done or delete it, ask for a review of a plan, or says the review is done ("review done", "리뷰 끝", "반영해줘"), or when a line starting with "cartographer: review" arrives.'
---

# Plan

Plans are Markdown notes in the user's [zk](https://github.com/zk-org/zk) notebook, told apart
from other notes by their tags (`plan`, `project/<owner>/<repo>`), not by a directory. The user
reads and edits them in vim; you save, find and revise them with `zk`.
Review happens in vim beside you: the user marks the plan up with inline review marks, and vim types one
line back into your pane when they decide.

Needs `zk`, and `vim` (8 or later) for reviews. If `zk` is missing or there is no notebook (cloud
agents, CI), say so and stop: do not fall back to another place.

The notebook is the user's own: never change its `.zk/config.toml` or `.zk/templates/`, and do not
create directories in it. The note template is passed with each command (`<skill-dir>/template.md`);
file names and the default directory follow the user's notebook configuration.

## Commands

The user may invoke the skill with a command word (`/plan list`, `$plan help`, "plan list").
Take the first word as the command and the rest as its arguments:

| Command | Does | Section |
|---|---|---|
| `help` | Print the help below, nothing else | here |
| `list [all]` | This project's open plans; `all`: every project, done included | List |
| `find <words>` | Plans containing every word | Find and load |
| `show <id>` | Summarize a plan; `show <id> full` prints it | Find and load |
| `save [<title>]` | Save the plan from this conversation | Save |
| `review [<id>]` | Open a review in vim; without an id, the plan at hand | Review |
| `status <id> <draft\|active\|done>` | Change the status tag | Status and delete |
| `delete <id>` | Remove a plan, after the user confirms | Status and delete |
| `history <id>` | The plan's ledger lines, as a short timeline | Ledger |

No command: act on what the user asked; with nothing to go on, run `list`. An unknown command:
say so in one line, then print the help.

`help` needs no notebook and runs nothing: print this, in the user's language, and end the turn.

```text
plan: plans in your zk notebook, reviewed in vim

  list [all]                   open plans of this project (all: every project)
  find <words>                 plans containing every word
  show <id> [full]             a plan, summarized or in full
  save [<title>]               save the plan from this conversation
  review [<id>]                open a review in vim beside the agent
  status <id> draft|active|done
  delete <id>
  history <id>                 what happened to a plan

Review marks: {++add++} {--delete--} {~~old~>new~~} {>>comment<<} {==text==}{>>comment<<}
In vim: :w sends your edits, :Approve, :RequestChanges, :Dismiss decide, :q closes.
Notebook: $ZK_NOTEBOOK_DIR, or [notebook] dir in ~/.config/zk/config.toml.
```

Every other command starts with "Before anything".

## Before anything

1. Check the notebook: [references/zk.md](references/zk.md). If there is none, stop and give
   the user the fix from that page, with the command they ran so they can repeat it.
2. The project is the git remote, as `owner/repo`; outside git or without a remote, the
   directory name:

   ```sh
   git remote get-url origin 2>/dev/null | sed -E 's#^(ssh://[^/]+/|git@[^:]+:|https?://[^/]+/)##; s#\.git$##'
   ```
3. The notebook root, `$root` below. A dry run prints, on stderr, where a new note would go,
   which may be a subdirectory; walk up to the directory holding `.zk/`. Stop if there is none:

   ```sh
   root=${ZK_NOTEBOOK_DIR:-$(zk new --dry-run --print-path --title probe 2>&1 >/dev/null </dev/null | head -n 1)}
   case $root in /*) ;; *) root= ;; esac   # an error message, not a path
   while [ -n "$root" ] && [ "$root" != / ] && [ ! -d "$root/.zk" ]; do root=$(dirname "$root"); done
   test -d "$root/.zk" || echo "not a zk notebook" >&2
   ```
4. Read what happened to this project's plans: the last entries of the ledger (below). Mention a
   review the user decided since, or a plan another session changed, before going on.

   ```sh
   ledger=${XDG_DATA_HOME:-$HOME/.local/share}/cartographer/ledger.jsonl
   grep -F '"<owner>/<repo>"' "$ledger" 2>/dev/null | grep -v '"op": *"edit"' | tail -n 10
   ```

   Lines written by vim on `:w` (`edit`) carry a diff; read them only for the plan at hand.

## Ledger

Every change to a plan appends one JSON line to `$ledger`, outside the notebook. vim writes its
own lines (`by: vim`, with a diff); you write the rest, right after the change. Fill every value,
quoted, from the table only: no free text, so the line stays valid JSON.

```sh
op=<op> detail=<detail> id=<id> path=<absolute-path> project=<owner>/<repo>
ts=$(date +%Y-%m-%dT%H:%M:%S%z)
mkdir -p "${ledger%/*}"
printf '{"ts":"%s","op":"%s","detail":"%s","id":"%s","path":"%s","project":"%s","by":"agent"}\n' \
  "$ts" "$op" "$detail" "$id" "$path" "$project" >> "$ledger"
```

| `op` | Written by | When | `detail` |
|---|---|---|---|
| `save` | you | a new plan | `""` |
| `revise` | you | you changed a plan's content | `""` |
| `request-review` | you | you opened a review | `""` |
| `status` | you | you changed the status tag | `draft`, `active`, `done` |
| `delete` | you | you removed a plan | `""` |
| `edit` | vim | the user saved (`:w`) | `saved` |
| `review` | vim | the user decided, or closed vim without deciding | `approved`, `changes`, `dismissed`, `closed` |

Never rewrite or trim the ledger. Asked for a plan's history, `grep -F '"<id>"' "$ledger"`.

## List

```sh
zk list -W "$root" --tag "plan, project/<owner>/<repo>, NOT status/done" --sort modified- \
  --quiet --no-pager --format '{{filename-stem}}	{{title}}	{{join tags ","}}	{{format-date modified "%Y-%m-%d"}}'
```

For `list all`, use `--tag plan` alone. Show a table: id, title, status (from the `status/` tag),
modified, and the project for `list all`. Mark a plan whose review is open (`review: pending`, or
an open `request-review` in the ledger). No plans: say so for `<owner>/<repo>` and mention
`list all` and `save`. End with one line on what the user can do next (`show <id>`, `review <id>`).

## Save

1. Look for plans of this project first; offer to update one that covers the same work instead
   of adding another:

   ```sh
   zk list --tag "plan, project/<owner>/<repo>, NOT status/done" --sort modified- \
     --quiet --no-pager --format '{{path}}	{{title}}	{{join tags ","}}'
   ```

2. Write the plan to a temporary file, then:

   ```sh
   zk new [<dir>] -W "$root" --template "<skill-dir>/template.md" --title "<title>" \
     --extra project=<owner>/<repo> --interactive --print-path < <temp-file>
   ```

   Without `<dir>` the note goes where the user's notebook puts new notes. Give `<dir>` (relative to
   `$root`, existing) only when the user names one.
3. Read the printed file and check that it contains the plan; `zk new` never overwrites, so a
   name clash would leave the old note and drop yours. Report its path and its id, the file name
   without `.md`: the user can ask for the plan by that id later. Log `save`.

Link related notes when they help, in the notebook's link format (`[[path]]` for `wiki`, else
`[title](path)`; see `link-format` in `.zk/config.toml`).

## Find and load

Look a plan up by what the user gives you:

| The user gives | Command |
|---|---|
| Nothing (this project) | the `zk list` in List |
| Words | `zk list --tag plan --match "<word>" [--match "<word>" …] --match-strategy re --quiet --no-pager --format '{{path}}	{{title}}'` |
| An id (`qgwe`) | `zk list --tag plan --quiet --no-pager --format '{{filename-stem}} {{abs-path}}' \| grep '^<id> '` |
| "the latest" | add `--sort modified- --limit 1` |
| A related note | `--link-to <path>` (plans linking to it), `--linked-by <path>` |

Always search words with `--match-strategy re`: the default full-text search splits on spaces
only, so `세션` does not find `세션을` (Korean particles). Each `--match` must match (AND). Drop
the project tag to search every project. Add `{{filename-stem}}` to `--format` to show ids.

Load: read the file. Summarize it unless the user asked for the full text.

## Status and delete

Status is a tag in the frontmatter: `status/draft` → `status/active` (approved, being worked on)
→ `status/done`. Edit the `tags:` line in place and log `status`. Delete a note only after the user confirms,
with `rm`, and log `delete`; never delete a plan whose review is open (`review: pending`). Log
`revise` whenever you change a plan's content.

## Review

1. If the ledger shows a `request-review` for this plan with no `review` after it, a vim may
   still have it open: ask the user instead of opening a second one (vim would stop at its
   swap-file prompt, which you cannot see). Otherwise set `review: pending` in the frontmatter (add
   the line after `title:` if absent) and log `request-review`.
2. Open the note beside you in vim with `<skill-dir>/review.vim`, set up so vim types its result
   into your pane: [references/multiplexers.md](references/multiplexers.md).
3. Tell the user the review is open and how it works, then end your turn:
   - Mark up the plan with review marks (below); vim highlights them.
   - Every `:w` sends you the change; `:Approve`, `:RequestChanges` or `:Dismiss` sends a
     decision. vim stays open after a decision, and shows your revisions as you write them.
   - `:q` closes the review.

vim types `cartographer: review <event> for <path>` into your pane, and logs every event with
its diff to the ledger (`grep -F '"<id>"' "$ledger" | tail -n 1` for the latest). If a line went
elsewhere, arrives mixed with text the user was typing, or the user says the review is done, the
ledger and the note are what count.

| `<event>` | What to do |
|---|---|
| `saved` | The user saved while reviewing. Read the diff; do not edit the note (they may have unsaved changes, and vim would ask them to choose). Answer in one line, or only when their marks ask you something. |
| `changes` | Revise the note in place: keep additions, drop deletions, take the new side of substitutions, and answer every comment by changing the plan (or ask the user when a comment is a question for them). Remove all marks, set `review: pending`, log `revise`. vim reloads the note; tell the user it is ready for another round in the same window. |
| `approved` | Remove any marks left (approved with notes: act on them) and delete the `review:` line; log `revise`. Set the tag to `status/active`; log `status`. |
| `dismissed` | Leave the plan as it is; ask what the user wants. |
| `closed` | vim was closed without a decision; the note keeps `review: pending`. Ask. |

### Review marks

The marks borrow the look of [CriticMarkup](https://github.com/CriticMarkup/CriticMarkup-toolkit);
only these five are used, read as described here.

| Mark | Meaning |
|---|---|
| `{++text++}` | Add `text` |
| `{--text--}` | Delete `text` |
| `{~~old~>new~~}` | Replace `old` with `new` |
| `{>>comment<<}` | A comment on the place it stands |
| `{==text==}{>>comment<<}` | A comment on `text` |

Marks can span lines. Text inside code fences is not a mark.
