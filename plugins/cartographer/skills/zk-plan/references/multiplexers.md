# Multiplexers

How to open a review beside the agent and how vim sends the result back, per terminal multiplexer.

## Glossary

| Term | Rex | tmux | herdr |
|---|---|---|---|
| Session | session (`REX_SESSION`) | session; the server is the socket in `TMUX` | session (`HERDR_SOCKET_PATH`) |
| Tab | window | window | tab |
| Pane | block (`REX_BLOCK`) | pane (`TMUX_PANE`, `%N`) | pane (`HERDR_PANE_ID`, `w1:p1`) |
| This pane | `$REX_BLOCK` | `$TMUX_PANE` | `$HERDR_PANE_ID` |
| Split beside | `rex split -b BLOCK --split=right -- CMD…` | `tmux split-window -h -t PANE -- CMD…` | `herdr pane split PANE --direction right`, then `herdr pane run NEW 'LINE'` |
| Pass an env var to the new pane | `env NAME=VALUE CMD…` (the pane does not inherit the caller's environment) | `-e NAME=VALUE` | inside the line given to `pane run` |
| Type text into a pane | `rex send -b BLOCK TEXT` | `tmux send-keys -t PANE -l TEXT` | `herdr pane run PANE TEXT` (types the line and runs it) |
| Press Enter | `rex send-key -b BLOCK enter` | `tmux send-keys -t PANE Enter` | included in `pane run` |
| Read a pane's screen | `rex capture -b BLOCK --trim` | `tmux capture-pane -p -t PANE` | — |

Multiplexers nest (tmux inside Rex). The innermost one is the one whose variables the agent's
own process sees last; when unsure, ask the user which one to use.

## Open a review

`CARTOGRAPHER_NOTIFY` is a command; vim appends one quoted argument, the message, and runs it.
Make it type the message into **this** pane (the agent's) and press Enter. Pass `XDG_DATA_HOME`
too: a new pane does not inherit your environment, and vim must write to the same ledger as you. `REVIEW_VIM` is
`<skill-dir>/review.vim`, `NOTE` the absolute path of the plan note. Use `vim`, not `$EDITOR`: the
script also runs in `nvim`, but a large nvim configuration can stall in a freshly opened pane
before it reads any command. Use `nvim` only when the user asks for it.

### Rex

```sh
rex split -s "$REX_SESSION" -b "$REX_BLOCK" --split=right --ratio 50 --label review -- \
  env "XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}" \
  "CARTOGRAPHER_NOTIFY=sh -c 'rex send -s $REX_SESSION -b $REX_BLOCK \"\$0\" && rex send-key -s $REX_SESSION -b $REX_BLOCK enter'" \
  vim -S "$REVIEW_VIM" "$NOTE"
```

### tmux

```sh
tmux split-window -h -t "$TMUX_PANE" -e "XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}" \
  -e "CARTOGRAPHER_NOTIFY=sh -c 'tmux send-keys -t $TMUX_PANE -l \"\$0\" && tmux send-keys -t $TMUX_PANE Enter'" \
  -- vim -S "$REVIEW_VIM" "$NOTE"
```

### herdr (not verified on a machine)

`herdr pane split` takes no command: it starts the user's shell and prints JSON with the new
pane id (`.result.pane.pane_id`). `herdr pane run` then types one line into that shell.

```sh
new=$(herdr pane split "$HERDR_PANE_ID" --direction right | sed -n 's/.*"pane_id":"\([^"]*\)".*/\1/p')
herdr pane run "$new" " exec env XDG_DATA_HOME='${XDG_DATA_HOME:-$HOME/.local/share}' CARTOGRAPHER_NOTIFY='herdr pane run $HERDR_PANE_ID' vim -S '$REVIEW_VIM' '$NOTE'"
```

### No multiplexer

Do not try to run vim from the agent's shell: it has no terminal. Give the user the command to
run in a terminal of their own, without `CARTOGRAPHER_NOTIFY`:

```sh
vim -S "$REVIEW_VIM" "$NOTE"
```

The user then tells the agent when the review is done.

## Cautions

- Never type into the agent's own pane except through `CARTOGRAPHER_NOTIFY`, and never put note
  content in the message: vim sends one fixed line naming the decision and the file.
- If the agent's pane shows a dialog (a permission prompt) when vim sends, the line goes into the
  dialog. If the user was typing in the agent's pane, the line is appended to their text and sent
  with it. Either way the decision is in the note's frontmatter and the ledger.
- The herdr form quotes paths with `'`: it breaks on paths that contain `'`.
