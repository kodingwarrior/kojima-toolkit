#!/bin/sh
# SessionStart (Claude Code, Codex): show the agent this project's recent plan activity.
ledger=${XDG_DATA_HOME:-$HOME/.local/share}/cartographer/ledger.jsonl
[ -f "$ledger" ] || exit 0
project=$(git remote get-url origin 2>/dev/null | sed -E 's#^(ssh://[^/]+/|git@[^:]+:|https?://[^/]+/)##; s#\.git$##')
# vim's `edit` lines (one per :w) carry whole diffs: leave them out of the session context.
lines=$(grep -F "\"${project:-$(basename "$PWD")}\"" "$ledger" | grep -v '"op": *"edit"' | tail -n 10)
[ -n "$lines" ] && printf 'Plan activity for this project (cartographer ledger, oldest first). Load a plan with the zk-plan skill.\n%s\n' "$lines"
exit 0
