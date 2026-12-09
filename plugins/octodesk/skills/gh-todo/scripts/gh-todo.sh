#!/usr/bin/env bash
# gh-todo: my GitHub todos across repositories, with gh. The agent runs it and shows its output.
# Every command that writes takes --dry-run, which changes nothing and prints what would happen.
# Works with macOS bash 3.2. Usage: gh-todo.sh help

usage() {
  cat <<'EOF'
gh-todo: my GitHub issues and pull requests, across repositories

  inbox [here|<owner>|<owner/repo>]
                               open issues that wait on me, every one: assigned to me, and with
                               no assignee in my todo repository and my own repositories
  list [here|<owner>|<owner/repo>] [assigned|review|mine|mentions] [--limit N]
                               every open todo (default: every repository, 20 per section)
  show <ref>                   an issue or pull request with its conversation
  add --title <t> [--body-file <f>] [--repo <owner/repo>|--todo] [--label <l>]...
                               open an issue assigned to me (--todo: in my todo repository)
  done <ref> [--not-planned] [--comment-file <f>]
                               close it
  assign <ref> [<user>...]     add assignees (default: me)
  unassign <ref> [<user>...]   remove assignees (default: me)
  label <ref> +<add> -<remove>...
  milestone <ref> <name>|-     set or clear the milestone
  start <ref> [--base <branch>]
                               create a branch for the issue and check it out

<ref>: #12, 12, owner/repo#12, or a GitHub URL. #12 is in the current repository, or outside
one in the todo repository: OCTODESK_TODO_REPO, git config --global octodesk.todo, or <me>/todo.
Writing commands take --dry-run: nothing changes, and the gh command that would run is shown.
EOF
}

die() { printf 'gh-todo: %s\n' "$*" >&2; exit 1; }

need_gh() {
  command -v gh >/dev/null 2>&1 || die "gh is not installed (https://cli.github.com)"
  gh auth status >/dev/null 2>&1 || die "gh is not logged in: run \`gh auth login\` (GH_HOST for GitHub Enterprise)"
}

# owner/repo of the current directory's origin, without an API call; empty outside a repository.
current_repo() {
  git remote get-url origin 2>/dev/null | sed -E 's#^(ssh://[^/]+/|git@[^:]+:|https?://[^/]+/)##; s#\.git$##'
}

# The personal todo repository, for todos that belong to no repository: OCTODESK_TODO_REPO, then
# `git config --global octodesk.todo`, then <my login>/todo when it exists. Empty when none.
todo_repo() {
  local r login
  r=${OCTODESK_TODO_REPO:-$(git config --global --get octodesk.todo 2>/dev/null)}
  if [ -z "$r" ] && login=$(gh api user --jq .login 2>/dev/null) &&
    gh api "repos/$login/todo" --jq .full_name >/dev/null 2>&1; then
    r=$login/todo
  fi
  printf '%s\n' "$r"
}

no_repo_msg() {
  printf '%s\n' "not in a GitHub repository, and no personal todo repository: use --repo owner/repo," \
    "set OCTODESK_TODO_REPO or \`git config --global octodesk.todo owner/repo\`, or create <you>/todo"
}

# Parse a ref into REPO and NUM.
parse_ref() {
  local ref=$1
  case $ref in
    http*://*/*/*/issues/* | http*://*/*/*/pull/*)
      REPO=$(printf '%s' "$ref" | sed -E 's#^https?://[^/]+/([^/]+/[^/]+)/(issues|pull)/.*#\1#')
      NUM=$(printf '%s' "$ref" | sed -E 's#.*/(issues|pull)/([0-9]+).*#\2#') ;;
    */*'#'*) REPO=${ref%%#*}; NUM=${ref#*#} ;;
    '#'*) REPO=$(current_repo); NUM=${ref#\#} ;;
    *) REPO=$(current_repo); NUM=$ref ;;
  esac
  case $NUM in '' | *[!0-9]*) die "not an issue or pull request: $ref" ;; esac
  [ -n "$REPO" ] || REPO=$(todo_repo)      # outside a repository, #N is in the todo repository
  [ -n "$REPO" ] || die "$ref: $(no_repo_msg)"
}

# Look the ref up: KIND (issue|pr), STATE, TITLE. Fails when it does not exist.
lookup() {
  local out
  out=$(gh api "repos/$REPO/issues/$NUM" --jq '[(if .pull_request then "pr" else "issue" end), .state, .title] | @tsv' 2>/dev/null) ||
    die "$REPO#$NUM not found (or no access)"
  IFS='	' read -r KIND STATE TITLE <<EOF
$out
EOF
}

# --- listings ------------------------------------------------------------------------------
# Listings print tab-separated rows under `#` comment lines. The `# agent:` lines tell the coding
# agent how to show them; a person can read the rows as they are.

TAB=$'\t'

# Header for a listing: what the rows are and how to render them.
agent_hint() {
  echo "# agent: Show each section below as a Markdown table, in this order, keeping every row and"
  echo "# agent: its order. Columns: Ref (as a link to url), Kind, Why, Updated, Title; leave out"
  echo "# agent: the url column itself. Mark rows whose repo is the current repository with *."
  echo "# agent: Put each section's count line under its heading; repeat the notes at the end as is."
  echo "# agent: Add nothing else."
}

# One section: key, title, rows file (section ref kind why updated title url), and the total
# when known ("more" when the list was cut at a limit).
print_section() {
  local key=$1 title=$2 rows=$3 total=${4:-} n
  n=$(grep -c "^$key$TAB" "$rows" 2>/dev/null || true)
  if [ "$total" = more ]; then
    printf '# section: %s | %s | first %s, more exist (incomplete)\n' "$key" "$title" "$n"
  elif [ -n "$total" ] && [ "$total" -gt "$n" ]; then
    printf '# section: %s | %s | %s of %s (incomplete)\n' "$key" "$title" "$n" "$total"
  else
    printf '# section: %s | %s | %s (complete)\n' "$key" "$title" "$n"
  fi
  [ "$n" -gt 0 ] || { echo "# (none)"; return; }
  printf 'ref\tkind\twhy\tupdated\ttitle\turl\n'
  # Current repository first, then most recently updated.
  grep "^$key$TAB" "$rows" | awk -F '\t' -v OFS='\t' -v cur="$CUR" '
    { split($2, a, "#"); print (a[1] == cur ? 0 : 1), $5, $0 }' |
    sort -t "$TAB" -k1,1n -k2,2r | cut -f 4- | awk -F '\t' -v OFS='\t' -v cur="$CUR" '
    { split($1, a, "#"); if (a[1] == cur) $1 = "*" $1; print }'
}

# Run a GitHub search through GraphQL, every page (search stops at 1000 results).
# Prints "#total N" first, then the --jq output for each node.
gql_search() { # query, node fields, jq for one node (.)
  gh api graphql --paginate -f q="$1" -f query='
    query($q: String!, $endCursor: String) {
      search(query: $q, type: ISSUE, first: 100, after: $endCursor) {
        issueCount pageInfo { hasNextPage endCursor }
        nodes { '"$2"' }
      }
    }' --jq '"#total \(.data.search.issueCount)", (.data.search.nodes[] | select(.url) | '"$3"')'
}

# --- list: every open todo, by section -----------------------------------------------------

cmd_list() {
  local scope=() only='' limit=20 cur
  while [ $# -gt 0 ]; do
    case $1 in
      --limit) limit=${2:?--limit needs a number}; shift ;;
      assigned | review | mine | mentions) only=$1 ;;
      all) ;;
      here) cur=$(current_repo); [ -n "$cur" ] || die "here: not in a GitHub repository"; scope=(--repo "$cur") ;;
      */*) scope=(--repo "$1") ;;
      -*) die "list: unknown option $1" ;;
      *) scope=(--owner "$1") ;;
    esac
    shift
  done
  need_gh
  CUR=$(current_repo)
  local common=(--state open --archived=false --sort updated --limit "$limit")
  local fields=repository,number,title,isPullRequest,updatedAt,url
  local dir; dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
  run_section() { # section, why, gh search args...; writes $dir/rows.<section>
    local name=$1 why=$2 out; shift 2
    [ -n "$only" ] && [ "$only" != "$name" ] && return
    if ! out=$(gh search "$@" "${scope[@]}" "${common[@]}" --json "$fields" \
      --jq '.[] | ["'"$name"'", "\(.repository.nameWithOwner)#\(.number)", (if .isPullRequest then "pr" else "issue" end), "'"$why"'", .updatedAt[:10], .title, .url] | @tsv' 2>&1); then
      printf '%s\n' "$out" >"$dir/error.$name"; return
    fi
    printf '%s\n' "$out" | sed '/^$/d' >"$dir/rows.$name"
  }
  # Four searches at once (the search API allows 30 a minute).
  run_section assigned "assigned to you" issues --assignee @me --include-prs &
  run_section review "review requested" prs --review-requested @me &
  run_section mine "your pull request" prs --author @me &
  run_section mentions "mentions you" issues --mentions @me --include-prs &
  wait
  if ls "$dir"/error.* >/dev/null 2>&1; then die "search failed: $(cat "$dir"/error.* | head -n 3)"; fi
  # One section per item, in this order.
  local s rows=$dir/rows
  for s in assigned review mine mentions; do cat "$dir/rows.$s" 2>/dev/null; done |
    awk -F '\t' '!seen[$2]++' >"$rows"
  agent_hint
  echo "# note: Open items, at most $limit per section (--limit N for more); each item in one section."
  [ -n "$CUR" ] && echo "# note: * marks the current repository, $CUR."
  for s in assigned review mine mentions; do
    [ -n "$only" ] && [ "$only" != "$s" ] && continue
    case $s in
      assigned) t="Assigned to me" ;; review) t="Review requested (me or my teams)" ;;
      mine) t="My pull requests" ;; mentions) t="Mentioning me" ;;
    esac
    # Cut at the limit: count what the search returned, before items moved to an earlier section.
    n=$(grep -c . "$dir/rows.$s" 2>/dev/null || true)
    echo
    if [ "$n" -ge "$limit" ]; then print_section "$s" "$t" "$rows" more; else print_section "$s" "$t" "$rows"; fi
  done
}

# --- inbox: issues that wait on me -------------------------------------------------------------

cmd_inbox() {
  local qscope='' cur
  while [ $# -gt 0 ]; do
    case $1 in
      all) qscope='' ;;
      here) cur=$(current_repo); [ -n "$cur" ] || die "here: not in a GitHub repository"; qscope=" repo:$cur" ;;
      */*) qscope=" repo:$1" ;;
      -*) die "inbox: unknown option $1" ;;
      *) qscope=" user:$1" ;;
    esac
    shift
  done
  need_gh
  CUR=$(current_repo)
  local me todo; me=$(gh api user --jq .login) || die "cannot read the logged-in user"
  todo=$(todo_repo)
  local dir; dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
  local base="is:open is:issue archived:false sort:updated-desc$qscope"
  local fields='... on Issue { url number title updatedAt repository { nameWithOwner } }'
  issue_rows() { # section, why: jq for one issue
    printf '["%s", "\\(.repository.nameWithOwner)#\\(.number)", "issue", "%s", .updatedAt[:10], .title, .url] | @tsv' "$1" "$2"
  }
  # Every page of each search, at once.
  gql_search "$base assignee:@me" "$fields" "$(issue_rows assigned "assigned to you")" >"$dir/assigned" 2>"$dir/err" &
  [ -n "$todo" ] && gql_search "$base repo:$todo no:assignee" "$fields" "$(issue_rows todo "in your todo repository, no assignee")" >"$dir/todo" 2>>"$dir/err" &
  gql_search "$base user:$me no:assignee" "$fields" "$(issue_rows unassigned "your repository, no assignee")" >"$dir/unassigned" 2>>"$dir/err" &
  wait
  [ -s "$dir/err" ] && die "search failed: $(head -n 3 "$dir/err")"

  local rows=$dir/rows
  cat "$dir/assigned" "$dir/todo" "$dir/unassigned" 2>/dev/null | grep -v '^#' | awk -F '\t' '!seen[$2]++' >"$rows"
  agent_hint
  echo "# note: Open issues that wait on you, every one (no limit): assigned to you, and issues with no"
  echo "# note: assignee in your todo repository${todo:+ ($todo)} and in your own repositories ($me/*)."
  echo "# note: Pull requests are not listed here: see list review and list mine."
  [ -n "$CUR" ] && echo "# note: * marks the current repository, $CUR."
  total() { sed -n 's/^#total //p' "$dir/$1" 2>/dev/null | head -n 1; }
  echo; print_section assigned "Assigned to me" "$rows" "$(total assigned)"
  if [ -n "$todo" ]; then echo; print_section todo "Todo repository, no assignee" "$rows"; fi
  echo; print_section unassigned "My repositories, no assignee" "$rows"
}

# --- show --------------------------------------------------------------------------------

cmd_show() {
  [ $# -ge 1 ] || die "show needs a ref"
  need_gh; parse_ref "$1"; lookup
  # gh's plain (non-terminal) view prints either the metadata or the comments; build one page.
  local f=title,state,author,url,labels,assignees,milestone,body,comments,createdAt
  [ "$KIND" = pr ] && f=$f,isDraft,reviewDecision,headRefName,baseRefName,statusCheckRollup
  gh "$KIND" view "$NUM" -R "$REPO" --json "$f" --jq '
    "\(.title)\n\(.url)\n",
    "state:     \(.state)\(if .isDraft then " (draft)" else "" end)",
    "author:    \(.author.login), \(.createdAt[:10])",
    (if .headRefName then "branch:    \(.headRefName) -> \(.baseRefName)" else empty end),
    (if (.reviewDecision // "") != "" then "review:    \(.reviewDecision)" else empty end),
    (if (.statusCheckRollup // []) != [] then "checks:    \([.statusCheckRollup[] | (.conclusion // .state // .status)] | group_by(.) | map("\(.[0]) \(length)") | join(", "))" else empty end),
    "assignees: \([.assignees[].login] | join(", ") | if . == "" then "-" else . end)",
    "labels:    \([.labels[].name] | join(", ") | if . == "" then "-" else . end)",
    "milestone: \(.milestone.title // "-")",
    "", (.body // "" | if . == "" then "(no description)" else . end),
    "", "--- comments (\(.comments | length))",
    (.comments[] | "", "@\(.author.login), \(.createdAt[:10]):", .body)'
}

# --- writing commands ----------------------------------------------------------------------

DRY=''
CMD=()

# Print the plan; run CMD unless --dry-run.
run_or_preview() { # target, change, [body label, body file]
  local q a
  q=''; for a in "${CMD[@]}"; do
    case $a in *$'\n'*) a='"$(cat '"$BODY_SRC"')"' ;; *) a=$(printf '%q' "$a") ;; esac
    q="$q $a"
  done
  if [ -n "$DRY" ]; then
    echo "DRY RUN: nothing was changed."
    printf 'Target:  %s\n' "$1"
    printf 'Change:  %s\n' "$2"
    if [ -n "${3:-}" ]; then printf '%s:\n' "$3"; sed 's/^/  | /' "$4"; fi
    printf 'Command:%s\n' "$q"
    echo; echo "To do it, run the same gh-todo command without --dry-run."
    return
  fi
  "${CMD[@]}"
}

cmd_add() {
  local title='' body='' repo='' todo='' labels=()
  while [ $# -gt 0 ]; do
    case $1 in
      --title) title=${2:-}; shift ;;
      --body-file) body=${2:-}; shift ;;
      --repo) repo=${2:-}; shift ;;
      --todo) todo=1 ;;
      --label) labels+=(--label "${2:-}"); shift ;;
      --dry-run) DRY=1 ;;
      *) die "add: unknown argument $1" ;;
    esac
    shift
  done
  [ -n "$title" ] || die "add needs --title"
  [ -z "$body" ] || [ -f "$body" ] || die "no such file: $body"
  need_gh
  # --repo, else --todo: the todo repository, else this repository, else the todo repository.
  if [ -z "$repo" ]; then
    [ -n "$todo" ] || repo=$(current_repo)
    [ -n "$repo" ] || repo=$(todo_repo)
    [ -n "$repo" ] || die "add: $(no_repo_msg)"
  fi
  CMD=(gh issue create -R "$repo" --title "$title" --assignee @me)
  if [ -n "$body" ]; then CMD+=(--body-file "$body"); else CMD+=(--body ''); fi
  [ ${#labels[@]} -gt 0 ] && CMD+=("${labels[@]}")
  run_or_preview "$repo (new issue)" "open an issue assigned to me: $title$(lbl=$(printf '%s ' "${labels[@]}" | sed 's/--label //g; s/ $//'); [ -n "$lbl" ] && printf ' (labels: %s)' "$lbl")" \
    ${body:+Body} ${body:+"$body"}
}

cmd_done() {
  local ref='' reason=completed comment=''
  while [ $# -gt 0 ]; do
    case $1 in
      --not-planned) reason='not planned' ;;
      --comment-file) comment=${2:-}; shift ;;
      --dry-run) DRY=1 ;;
      -*) die "done: unknown option $1" ;;
      *) ref=$1 ;;
    esac
    shift
  done
  [ -n "$ref" ] || die "done needs a ref"
  [ -z "$comment" ] || [ -f "$comment" ] || die "no such file: $comment"
  need_gh; parse_ref "$ref"; lookup
  [ "$STATE" = open ] || die "$REPO#$NUM is already $STATE"
  if [ "$KIND" = pr ]; then
    [ "$reason" = completed ] || die "--not-planned is for issues; a pull request is just closed"
    CMD=(gh pr close "$NUM" -R "$REPO")
  else
    CMD=(gh issue close "$NUM" -R "$REPO" --reason "$reason")
  fi
  BODY_SRC=$comment
  [ -n "$comment" ] && CMD+=(--comment "$(cat "$comment")")
  run_or_preview "$REPO#$NUM ($KIND, $STATE) $TITLE" "close${reason:+ as $reason}${comment:+, with a comment}" \
    ${comment:+Comment} ${comment:+"$comment"}
}

# assign / unassign / label / milestone: gh issue edit or gh pr edit.
cmd_edit() {
  local what=$1 ref='' args=() change='' a u; shift
  while [ $# -gt 0 ]; do
    case $1 in --dry-run) DRY=1 ;; *) [ -z "$ref" ] && ref=$1 || args+=("$1") ;; esac
    shift
  done
  [ -n "$ref" ] || die "$what needs a ref"
  need_gh; parse_ref "$ref"; lookup
  CMD=(gh "$KIND" edit "$NUM" -R "$REPO")
  case $what in
    assign | unassign)
      [ ${#args[@]} -gt 0 ] || args=(@me)
      for u in "${args[@]}"; do
        u=${u#@}; [ "$u" = me ] && u=@me
        if [ "$what" = assign ]; then CMD+=(--add-assignee "$u"); else CMD+=(--remove-assignee "$u"); fi
      done
      change="$what ${args[*]}" ;;
    label)
      [ ${#args[@]} -gt 0 ] || die "label needs +name or -name"
      for a in "${args[@]}"; do
        case $a in
          +?*) CMD+=(--add-label "${a#+}"); change="$change add ${a#+};" ;;
          -?*) CMD+=(--remove-label "${a#-}"); change="$change remove ${a#-};" ;;
          *) die "label: write +$a to add or -$a to remove" ;;
        esac
      done ;;
    milestone)
      [ ${#args[@]} -eq 1 ] || die "milestone needs one name, or - to clear it"
      if [ "${args[0]}" = - ]; then CMD+=(--remove-milestone); change="clear the milestone"
      else CMD+=(--milestone "${args[0]}"); change="milestone ${args[0]}"; fi ;;
  esac
  run_or_preview "$REPO#$NUM ($KIND, $STATE) $TITLE" "${change# }"
}

cmd_start() {
  local ref='' base=''
  while [ $# -gt 0 ]; do
    case $1 in
      --base) base=${2:-}; shift ;;
      --dry-run) DRY=1 ;;
      -*) die "start: unknown option $1" ;;
      *) ref=$1 ;;
    esac
    shift
  done
  [ -n "$ref" ] || die "start needs a ref"
  need_gh; parse_ref "$ref"; lookup
  [ "$KIND" = issue ] || die "$REPO#$NUM is a pull request: check it out with gh pr checkout $NUM -R $REPO"
  [ "$REPO" = "$(current_repo)" ] || die "start checks out a branch here, but $REPO is not this repository"
  CMD=(gh issue develop "$NUM" -R "$REPO" --checkout)
  [ -n "$base" ] && CMD+=(--base "$base")
  run_or_preview "$REPO#$NUM ($KIND, $STATE) $TITLE" "create a linked branch${base:+ from $base} and check it out"
}

cmd=${1:-help}; [ $# -gt 0 ] && shift
case $cmd in
  help | -h | --help) usage ;;
  list) cmd_list "$@" ;;
  inbox) cmd_inbox "$@" ;;
  show) cmd_show "$@" ;;
  add) cmd_add "$@" ;;
  done) cmd_done "$@" ;;
  assign | unassign | label | milestone) cmd_edit "$cmd" "$@" ;;
  start) cmd_start "$@" ;;
  *) printf 'gh-todo: unknown command: %s\n\n' "$cmd" >&2; usage >&2; exit 2 ;;
esac
