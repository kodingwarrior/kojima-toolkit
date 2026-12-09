---
name: plan
description: 'Save, find, load and review plans and specs in the user''s zk notebook, and hand a plan to the user for review in vim with CriticMarkup. Use when the user wants to save or persist a plan, recall or list saved plans, mark a plan done or delete it, ask for a review of a plan, or says the review is done ("review done", "리뷰 끝", "반영해줘"), or when a line starting with "cartographer: review" arrives.'
---

# Plan

Plans are Markdown notes in the user's [zk](https://github.com/zk-org/zk) notebook, under
`plans/<repo>/`. The user reads and edits them in vim; you save, find and revise them with `zk`.
Review happens in vim beside you: the user marks the plan up with CriticMarkup, and vim types one
line back into your pane when they decide.

Needs `zk`, and `vim` (8 or later) for reviews. If `zk` is missing or there is no notebook (cloud
agents, CI), say so and stop: do not fall back to another place.

## Before anything

1. Check the notebook and the `plans` group: [references/zk.md](references/zk.md). Set the group
   up once, after the user agrees.
2. The project is the git remote, as `owner/repo`; outside git or without a remote, the
   directory name:

   ```sh
   git remote get-url origin 2>/dev/null | sed -E 's#^(git@[^:]+:|https?://[^/]+/)##; s#\.git$##'
   ```

   `<repo>` below is its last part.
3. The notebook root, `$root` below (a dry run prints the path it would use on stderr). Stop if
   it has no `.zk/`; never create directories elsewhere:

   ```sh
   root=${ZK_NOTEBOOK_DIR:-$(dirname "$(zk new --dry-run --print-path --title probe 2>&1 >/dev/null | head -n 1)")}
   test -d "$root/.zk" || echo "not a zk notebook: $root" >&2
   ```

## Save

1. Look for plans of this project first; offer to update one that covers the same work instead
   of adding another:

   ```sh
   zk list plans --tag "plan, project/<owner>/<repo>, NOT status/done" --sort modified- \
     --quiet --no-pager --format '{{path}}	{{title}}	{{join tags ","}}'
   ```

2. Write the plan to a temporary file, then:

   ```sh
   mkdir -p "$root/plans/<repo>"
   zk new "plans/<repo>" -W "$root" --title "<title>" --extra project=<owner>/<repo> \
     --interactive --print-path < <temp-file>
   ```

3. Read the printed file and check that it contains the plan. Report its path and its id, the
   four characters before `.md` (`login-plan-qgwe.md` → `qgwe`): the user can ask for the plan by
   that id later.

Link related notes with `[[path]]` (without `.md`) when they help.

## Find and load

Look a plan up by what the user gives you:

| The user gives | Command |
|---|---|
| Nothing (this project) | the `zk list` above |
| Words | `zk list plans --match "<word>" [--match "<word>" …] --match-strategy re` |
| An id (`qgwe`) | `ls "$root"/plans/*/*-<id>.md` |
| "the latest" | add `--sort modified- --limit 1` |
| A related note | `--link-to <path>` (plans linking to it), `--linked-by <path>` |

Always search words with `--match-strategy re`: the default full-text search splits on spaces
only, so `세션` does not find `세션을` (Korean particles). Each `--match` must match (AND). Drop
the project tag to search every project. Add `{{filename-stem}}` to `--format` to show ids.

Load: read the file. Summarize it unless the user asked for the full text.

## Status and delete

Status is a tag in the frontmatter: `status/draft` → `status/active` (approved, being worked on)
→ `status/done`. Edit the `tags:` line in place. Delete a note only after the user confirms,
with `rm`.

## Review

1. Set `review: pending` in the frontmatter (add the line after `title:` if absent).
2. Open the note beside you in vim with `<skill-dir>/review.vim`, set up so vim types its result
   into your pane: [references/multiplexers.md](references/multiplexers.md).
3. Tell the user the review is open and how to finish, then end your turn:
   - Mark up the plan with CriticMarkup (below).
   - `:Approve`, `:RequestChanges` or `:Dismiss` saves, sends the result and closes vim.

When a line `cartographer: review <decision> for <path>` arrives, or the user says the review is
done, read the note again; its `review:` field is the decision.

| `review:` | What to do |
|---|---|
| `changes` | Apply the marks: keep additions, drop deletions, take the new side of substitutions. Answer every comment by revising the plan, or by asking the user when the comment is a question for them. Remove all marks, set `review: pending` and offer another review. |
| `approved` | Remove any marks the user left (approved with notes: act on them), delete the `review:` line, set the tag to `status/active`. |
| `dismissed` | Leave the plan as it is; ask what the user wants. |
| `pending` | The user has not decided (vim was closed with `:q`, or the line went elsewhere). Ask. |

### CriticMarkup

| Mark | Meaning |
|---|---|
| `{++text++}` | Add `text` |
| `{--text--}` | Delete `text` |
| `{~~old~>new~~}` | Replace `old` with `new` |
| `{>>comment<<}` | A comment on the place it stands |
| `{==text==}{>>comment<<}` | A comment on `text` |

Marks can span lines. Text inside code fences is not a mark.
