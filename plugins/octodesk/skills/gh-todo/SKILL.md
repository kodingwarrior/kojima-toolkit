---
name: gh-todo
description: 'List and handle the user''s GitHub todos across repositories with the gh CLI: issues and pull requests assigned to them, review requests, their own open pull requests, and mentions. Use when the user asks what is on their plate, for assignee:@me or review requests, or to open, close, assign, label, set a milestone on, or start working on an issue. Every change on GitHub is previewed with --dry-run and confirmed by the user first.'
---

# gh-todo

The user's todos are GitHub issues and pull requests, read live with `gh`. Run
`<skill-dir>/scripts/gh-todo.sh` (below, `gh-todo.sh`) for everything; do not rebuild its gh
commands by hand. If it says gh is missing or not logged in, pass that on and stop.

## Commands

The user may invoke the skill with a command word (`/gh-todo list`, `$gh-todo done #12`). Take the
first word as the command and the rest as its arguments. With nothing to go on, run `list`.

| Command | What you do |
|---|---|
| `inbox …`, `list …` | Run `gh-todo.sh <command> <args>` and follow its `# agent:` lines: they say how to show the rows (a Markdown table per section). Show the rows only, as told; add nothing. |
| `help`, an unknown command | Run it and show its output as is, in a code block. |
| `show <ref>` | Run it, then summarize: what it is, where it stands, what is asked of the user. Show it whole when asked. |
| `add`, `done`, `assign`, `unassign`, `label`, `milestone`, `start` | Confirm first (below). |

`inbox` is the open issues that wait on the user, every one: assigned to them, and with no
assignee in their todo repository and in their own repositories. Use it for "what should I look
at" or "what is on my plate". Pull requests are not in `inbox`: `list review` and `list mine` show
them. `list` is every open item by section (assigned, review requests, their pull requests,
mentions), 20 per section unless `--limit N`.

Both cover every repository by default; `here`, an owner or `owner/repo` narrows them, and `list`
takes a section name (`assigned`, `review`, `mine`, `mentions`).

## Confirm before anything changes on GitHub

1. Put any text the user will publish (issue body, closing comment) in a temporary file, and pass
   it with `--body-file` or `--comment-file`. Do not write that file again after the preview.
2. Run the command with `--dry-run`. It changes nothing and prints the target, the change, the
   text, and the gh command that would run. Show that output as is.
3. Ask the user to confirm (a question tool if you have one, else in text), and end your turn. Do
   not run it in the same turn as the preview. If the user wants changes, edit the file or the
   arguments and preview again.
4. Once confirmed, run the same command without `--dry-run`, and show the URL or result.

Never run a writing command without a preview the user has confirmed, even when the request
sounds certain. `start` creates a branch and checks it out in the current repository only.

<ref> is `#12` or `12` (current repository), `owner/repo#12`, or a GitHub URL.

Todos that belong to no repository go to the user's todo repository: `OCTODESK_TODO_REPO`, else
`git config --global octodesk.todo`, else `<login>/todo` when it exists. `add` uses it outside a
repository, or anywhere with `--todo`; `#12` outside a repository means its issue 12. If the
script says there is none, pass on its message: do not create a repository yourself.
