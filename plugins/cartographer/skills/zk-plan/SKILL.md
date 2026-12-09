---
name: zk-plan
description: 'Save, find, load and review plans and specs in the user''s zk notebook, and hand a plan to the user for review in vim with inline review marks. Use when the user wants to save or persist a plan, recall or list saved plans, mark a plan done or delete it, ask for a review of a plan, or says the review is done ("review done", "리뷰 끝", "반영해줘"), or when a line starting with "cartographer: review" arrives.'
---

# zk-plan

Plans are Markdown notes in the user's [zk](https://github.com/zk-org/zk) notebook, told apart
from other notes by their tags (`plan`, `status/<status>`, `project/<owner>/<repo>`). The user
reads and edits them in vim; you save and revise them. Reviews happen in vim beside you, and vim
types one line back into your pane when the user decides.

Run `<skill-dir>/scripts/zk-plan.sh` (below, `zk-plan.sh`) for everything it covers. Do not
rebuild its commands by hand. It needs `zk`; reviews need `vim` 8 or later. If it says there is no
notebook or no zk, pass that on and stop. Never fall back to another place.

The notebook is the user's own. Never change its `.zk/config.toml` or `.zk/templates/`, and do
not create directories in it.

## Commands

The user may invoke the skill with a command word (`/zk-plan list`, `$zk-plan help`). Take the
first word as the command and the rest as its arguments. With no command, act on what the user
asked; with nothing to go on, run `list`.

| Command | What you do |
|---|---|
| `help`, `list [all]`, `find <words>`, `history <id>`, an unknown command | Run `zk-plan.sh <command> <args>` and show its output as is, in a code block. Add nothing. |
| `show <id> [full]` | `zk-plan.sh show <id>` prints the path, then the note. Summarize the note, or show it whole with `full`. |
| `init [<dir>]` | Init (below) |
| `save [<title>]` | Save |
| `review [<id>]` | Review; without an id, the plan at hand |
| `status <id> draft\|active\|done` | Status and delete |
| `delete <id>` | Status and delete |

For commands that change something, get the context first:

```sh
eval "$(zk-plan.sh env)"    # sets project, root, ledger, template; fails without a notebook
zk-plan.sh recent           # this project's last ledger lines
```

If `recent` shows a review the user decided or a plan another session changed, mention it
before going on.

## Init

1. Run `zk-plan.sh init --dry-run [<dir>]` and show its output. It says where the notebook would
   go (the repository root, else `~/notes`) and what follows from that. If a notebook already
   exists, it says so; stop there.
2. Create the notebook only once the user agrees: `zk-plan.sh init [<dir>]`. Show what it says is
   left for the user, and do not do that part yourself.

## Ledger

Every change to a plan appends one JSON line to `$ledger`, outside the notebook. vim writes its
own lines. You write yours right after each change:

```sh
zk-plan.sh log <op> <detail> <id> <absolute-path>
```

| `op` | When | `detail` |
|---|---|---|
| `save` | a new plan | `""` |
| `revise` | you changed a plan's content | `""` |
| `request-review` | you opened a review | `""` |
| `status` | you changed the status tag | `draft`, `active`, `done` |
| `delete` | you removed a plan | `""` |

vim writes `edit` (`saved`, with a diff) on `:w` and `review` (`approved`, `changes`,
`dismissed`, `closed`). Never rewrite or trim the ledger.

## Save

1. Run `zk-plan.sh list`. If a plan there covers the same work, offer to update it instead of
   adding another.
2. Write the plan to a temporary file, then:

   ```sh
   zk new [<dir>] -W "$root" --template "$template" --title "<title>" \
     --extra project="$project" --interactive --print-path < <temp-file> 2>/dev/null
   ```

   Give `<dir>` (relative to `$root`, existing) only when the user names one.
3. Read the printed file and check that it contains the plan. `zk new` never overwrites, so a name
   clash keeps the old note and drops yours. Report the path and the id (the file name without
   `.md`), then `zk-plan.sh log save "" <id> <path>`.

Link related notes in the notebook's link format: `[[path]]` when `link-format` in
`.zk/config.toml` is `wiki`, else `[title](path)`.

## Status and delete

Get the path with `zk-plan.sh path <id>`.

- **Status:** edit the `status/` tag on the `tags:` line in place (`draft` → `active` → `done`),
  then `zk-plan.sh log status <status> <id> <path>`.
- **Delete:** only after the user confirms, and never while a review is open (`list` marks it).
  Use `rm`, then `zk-plan.sh log delete "" <id> <path>`.

## Review

1. If `zk-plan.sh list` marks the plan `[review open]`, a vim may still have it open. Ask the user
   instead of opening a second one: vim would stop at a swap-file prompt you cannot see.
   Otherwise set `review: pending` in the frontmatter (after `title:`) and log `request-review`.
2. Open the note beside you in vim with `<skill-dir>/review.vim`, set up so vim types its result
   into your pane: [references/multiplexers.md](references/multiplexers.md).
3. Tell the user the review is open and how it works, then end your turn:
   - Mark up the plan with review marks (below); vim highlights them.
   - Every `:w` sends you the change. `:Approve`, `:RequestChanges` or `:Dismiss` sends a
     decision. vim stays open after a decision and shows your revisions.
   - `:q` closes the review.

vim types `cartographer: review <event> for <path>` into your pane and logs the event with its
diff. The latest line for a plan is `grep -F '"<id>"' "$ledger" | tail -n 1`. If a line went
elsewhere, or the user says the review is done, the ledger and the note are what count.

| `<event>` | What to do |
|---|---|
| `saved` | Read the diff. Do not edit the note (the user may have unsaved changes). Answer in one line, or only when their marks ask something. |
| `changes` | Revise the note in place: keep additions, drop deletions, take the new side of substitutions, and answer every comment by changing the plan (or ask when a comment is a question for the user). Remove all marks, keep `review: pending`, log `revise`. vim reloads; tell the user it is ready for another round. |
| `approved` | Remove any marks left (act on them) and the `review:` line; log `revise`. Set `status/active`; log `status`. |
| `dismissed` | Leave the plan as it is; ask what the user wants. |
| `closed` | vim closed without a decision; the note keeps `review: pending`. Ask. |

### Review marks

The marks borrow the look of [CriticMarkup](https://github.com/CriticMarkup/CriticMarkup-toolkit).

| Mark | Meaning |
|---|---|
| `{++text++}` | Add `text` |
| `{--text--}` | Delete `text` |
| `{~~old~>new~~}` | Replace `old` with `new` |
| `{>>comment<<}` | A comment on the place it stands |
| `{==text==}{>>comment<<}` | A comment on `text` |

Marks can span lines. Text inside code fences is not a mark.
