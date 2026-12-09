#!/bin/sh
# One version for the whole marketplace; the root package.json holds it.
#   scripts/version.sh check        fail when a manifest or marketplace entry has another version
#   scripts/version.sh set X.Y.Z    write X.Y.Z everywhere, then check
set -eu
cd "$(dirname "$0")/.."
files="package.json .claude-plugin/marketplace.json $(ls plugins/*/package.json plugins/*/plugin.json plugins/*/.*-plugin/plugin.json)"
case "${1:-}" in
  check)
    want=$(grep -o '"version": *"[^"]*"' package.json | head -n 1 | sed 's/.*"\([^"]*\)"$/\1/')
    bad=$(grep -H -o '"version": *"[^"]*"' $files | grep -v "\"$want\"$" || true)
    if [ -z "$bad" ]; then echo "version $want everywhere"; exit 0; fi
    printf 'versions differ from package.json (%s):\n%s\n' "$want" "$bad" >&2; exit 1 ;;
  set)
    v=${2:?usage: scripts/version.sh set X.Y.Z}
    echo "$v" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta|rc)\.[0-9]+)?$' || { echo "not a version: $v" >&2; exit 1; }
    for f in $files; do sed -i.bak -E "s/(\"version\": *\")[^\"]*\"/\1$v\"/g" "$f" && rm "$f.bak"; done
    exec sh "$0" check ;;
  *) echo "usage: scripts/version.sh check | set X.Y.Z" >&2; exit 2 ;;
esac
