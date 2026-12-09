#!/usr/bin/env bash
# zk-plan: the mechanical part of the zk-plan skill. The agent runs it and shows its output.
# Works with macOS bash 3.2. Usage: zk-plan.sh help
set -u

here=$(cd "$(dirname "$0")" && pwd)
ledger=${XDG_DATA_HOME:-$HOME/.local/share}/cartographer/ledger.jsonl

usage() {
  cat <<'EOF'
zk-plan: plans in your zk notebook, reviewed in vim

  init [<dir>]                 create a notebook (repository root, else ~/notes)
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
EOF
}

die() { printf 'zk-plan: %s\n' "$*" >&2; exit 1; }

# owner/repo from the git remote; outside git or without a remote, the directory name.
project() {
  local p
  p=$(git remote get-url origin 2>/dev/null | sed -E 's#^(ssh://[^/]+/|git@[^:]+:|https?://[^/]+/)##; s#\.git$##')
  printf '%s\n' "${p:-$(basename "$PWD")}"
}

# The notebook root, found the way zk finds it. zk prints warnings (notes it cannot parse)
# before the path, and an error instead of it.
root() {
  local r
  command -v zk >/dev/null 2>&1 || return 1
  r=$(zk new --dry-run --print-path --title probe 2>&1 >/dev/null </dev/null | grep -m 1 '^/')
  while [ -n "$r" ] && [ "$r" != / ] && [ ! -d "$r/.zk" ]; do r=$(dirname "$r"); done
  [ -d "$r/.zk" ] && printf '%s\n' "$r"
}

need_root() {
  command -v zk >/dev/null 2>&1 || die "zk is not installed (https://github.com/zk-org/zk)"
  ROOT=$(root) || ROOT=
  [ -n "$ROOT" ] && return
  printf 'No zk notebook here. Run `zk-plan init` (repository root, else ~/notes), or set\nZK_NOTEBOOK_DIR to an existing notebook.\n' >&2
  exit 1
}

zkl() { zk list -W "$ROOT" --quiet --no-pager "$@" 2>/dev/null; }

# Is a review open: `review: pending` in the note, or a request-review with no review after it.
review_open() {
  local last
  grep -q '^review: *pending' "$2" 2>/dev/null && return 0
  last=$(grep -E "\"id\": *\"$1\"" "$ledger" 2>/dev/null | grep -E '"op": *"(request-review|review)"' | tail -n 1)
  case $last in *'"request-review"'*) return 0 ;; esac
  return 1
}

# Rows of id, title, status, modified, project, review; tab-separated, for print_table.
rows() {
  local id title tags modified path status proj open
  zkl --sort modified- --format '{{filename-stem}}	{{title}}	{{join tags ","}}	{{format-date modified "%Y-%m-%d"}}	{{abs-path}}' "$@" |
    while IFS='	' read -r id title tags modified path; do
      status=$(printf '%s' ",$tags," | sed -nE 's#.*,status/([^,]*),.*#\1#p')
      proj=$(printf '%s' ",$tags," | sed -nE 's#.*,project/([^,]*),.*#\1#p')
      open=
      review_open "$id" "$path" && open='review open'
      printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$id" "$title" "${status:--}" "$modified" "${proj:--}" "$open"
    done
}

# Print rows as a table; with_project=1 adds the project column. The title goes last: awk
# counts bytes, so a column after a Korean title would not line up.
print_table() {
  awk -F '\t' -v p="$1" '
    { n++; for (i = 1; i <= 6; i++) c[n, i] = $i
      for (i = 1; i <= 6; i++) if (length($i) > w[i]) w[i] = length($i) }
    END {
      h[1] = "ID"; h[2] = "TITLE"; h[3] = "STATUS"; h[4] = "MODIFIED"; h[5] = "PROJECT"; h[6] = ""
      for (i = 1; i <= 5; i++) if (length(h[i]) > w[i]) w[i] = length(h[i])
      line(h); for (r = 1; r <= n; r++) { for (i = 1; i <= 6; i++) row[i] = c[r, i]; line(row) }
    }
    function line(a,   s) {
      s = sprintf("%-" w[1] "s  %-" w[3] "s  %-" w[4] "s  ", a[1], a[3], a[4])
      if (p) s = s sprintf("%-" w[5] "s  ", a[5])
      s = s a[2]
      if (a[6] != "") s = s "  [" a[6] "]"
      print s
    }'
}

# Absolute path of the plan with this id.
path_of() {
  zkl --tag plan --format '{{filename-stem}}	{{abs-path}}' | awk -F '\t' -v id="$1" '$1 == id { print $2; exit }'
}

cmd_list() {
  local proj out
  need_root; proj=$(project)
  if [ "${1:-}" = all ]; then
    out=$(rows --tag plan)
    [ -n "$out" ] || { echo "No plans in the notebook ($ROOT)."; echo "Next: save [<title>]"; return; }
    printf '%s\n' "$out" | print_table 1
  else
    out=$(rows --tag "plan, project/$proj, NOT status/done")
    [ -n "$out" ] || { echo "No open plans for $proj."; echo "Next: list all, or save [<title>]"; return; }
    echo "Open plans for $proj:"; echo
    printf '%s\n' "$out" | print_table 0
  fi
  echo; echo "Next: show <id>, review <id>"
}

cmd_find() {
  local args=() w out
  [ $# -gt 0 ] || die "find needs words"
  need_root
  for w in "$@"; do args+=(--match "$w"); done
  out=$(rows --tag plan "${args[@]}" --match-strategy re)
  [ -n "$out" ] || { echo "No plans contain: $*"; return; }
  printf '%s\n' "$out" | print_table 1
}

cmd_show() {
  local p
  [ $# -gt 0 ] || die "show needs an id"
  need_root
  p=$(path_of "$1"); [ -n "$p" ] || die "no plan with id $1"
  printf '%s\n\n' "$p"; cat "$p"
}

cmd_path() {
  local p
  [ $# -gt 0 ] || die "path needs an id"
  need_root
  p=$(path_of "$1"); [ -n "$p" ] || die "no plan with id $1"
  printf '%s\n' "$p"
}

cmd_history() {
  local out
  [ $# -gt 0 ] || die "history needs an id"
  # Keys in any order (vim writes its own lines); values are plain strings, except vim's diff.
  out=$(grep -E "\"id\": *\"$1\"" "$ledger" 2>/dev/null | awk '
    function get(k,   m) {
      if (match($0, "\"" k "\": *\"[^\"]*\"")) { m = substr($0, RSTART, RLENGTH); sub(/^"[^"]*": *"/, "", m); sub(/"$/, "", m); return m }
      return ""
    }
    { d = get("detail"); printf "%s  %-14s %-9s by %s\n", get("ts"), get("op"), (d == "" ? "-" : d), get("by") }')
  [ -n "$out" ] || { echo "No history for $1."; return; }
  printf '%s\n' "$out"
}

# Recent activity of this project, for "Before anything"; vim's edit lines (diffs) left out.
cmd_recent() {
  grep -F "\"$(project)\"" "$ledger" 2>/dev/null | grep -v '"op": *"edit"' | tail -n "${1:-10}"
}

# The context every agent-side command needs, as shell assignments.
cmd_env() {
  need_root
  printf 'project=%s\nroot=%s\nledger=%s\ntemplate=%s\n' "$(project)" "$ROOT" "$ledger" "${here%/scripts}/template.md"
}

# Append one ledger line; values are checked so the line stays valid JSON.
cmd_log() {
  local op=${1:-} detail=${2:-} id=${3:-} path=${4:-} ok=
  case "$op:$detail" in
    save: | revise: | request-review: | delete: | status:draft | status:active | status:done) ok=1 ;;
  esac
  [ -n "$ok" ] || die "log: bad op/detail '$op' '$detail'"
  case "$id$path" in *'"'* | *'\'*) die "log: quote or backslash in id or path" ;; esac
  [ -n "$id" ] && [ -n "$path" ] || die "usage: log <op> <detail> <id> <path>"
  mkdir -p "${ledger%/*}"
  printf '{"ts":"%s","op":"%s","detail":"%s","id":"%s","path":"%s","project":"%s","by":"agent"}\n' \
    "$(date +%Y-%m-%dT%H:%M:%S%z)" "$op" "$detail" "$id" "$path" "$(project)" >>"$ledger"
}

# init [--dry-run] [<dir>]: --dry-run says where and what follows; without it, creates.
cmd_init() {
  local dry='' dir r
  [ "${1:-}" = --dry-run ] && { dry=1; shift; }
  command -v zk >/dev/null 2>&1 || die "zk is not installed (https://github.com/zk-org/zk)"
  if r=$(root); then echo "A notebook already exists: $r"; return; fi
  dir=${1:-$(git rev-parse --show-toplevel 2>/dev/null || echo "$HOME/notes")}
  case $dir in "~"*) dir=$HOME${dir#\~} ;; esac
  [ "${dir%/}" = "$HOME" ] && die "not the home directory itself: zk would index every Markdown file below it"
  if [ -n "$dry" ]; then
    echo "Would create a zk notebook in: $dir"
    if git -C "$dir" rev-parse --show-toplevel >/dev/null 2>&1; then
      echo "- zk indexes this repository's Markdown files (README, docs) as notes too."
      echo "- New plans are written into the repository, by default at its root."
      echo "- zk finds this notebook from inside the repository only."
    else
      echo "- One notebook shared by every project outside a repository."
      echo "- zk finds it only through ZK_NOTEBOOK_DIR or [notebook] dir in ~/.config/zk/config.toml."
    fi
    return
  fi
  mkdir -p "$dir" && zk init --no-input "$dir" >/dev/null 2>&1 || die "zk init failed in $dir"
  echo "Created a zk notebook in $dir"
  if git -C "$dir" rev-parse --show-toplevel >/dev/null 2>&1; then
    echo "Left for you: add .zk/notebook.db to .gitignore, and decide whether plans are committed."
  else
    echo "Left for you: export ZK_NOTEBOOK_DIR=$dir in your shell profile (or [notebook] dir in"
    # shellcheck disable=SC2088  # shown to the user, not expanded
    echo '~/.config/zk/config.toml); until then zk does not find it from other directories.'
  fi
}

cmd=${1:-help}; [ $# -gt 0 ] && shift
case $cmd in
  help | -h | --help) usage ;;
  list) cmd_list "$@" ;;
  find) cmd_find "$@" ;;
  show) cmd_show "$@" ;;
  path) cmd_path "$@" ;;
  history) cmd_history "$@" ;;
  recent) cmd_recent "$@" ;;
  env) cmd_env ;;
  log) cmd_log "$@" ;;
  init) cmd_init "$@" ;;
  *) printf 'zk-plan: unknown command: %s\n\n' "$cmd" >&2; usage >&2; exit 2 ;;
esac
