#!/usr/bin/env bash
# Lit CHANGELOG.md (ou $CHANGELOG).
#   changelog.sh version        première version datée, rien s'il n'y en a pas
#   changelog.sh notes vX.Y.Z   texte de cette version
set -euo pipefail

file=${CHANGELOG:-$(dirname "$0")/../CHANGELOG.md}

case "${1:-}" in
  version)
    # le premier titre après « À venir » doit être une version bien formée
    title=$(grep -E '^## ' "$file" | grep -vxE '## À venir *' | sed -n 1p || true)
    [ -n "$title" ] || exit 0
    if ! [[ $title =~ ^##\ (v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?)\ —\ [0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
      echo "CHANGELOG : titre illisible « $title », attendu « ## vX.Y.Z — AAAA-MM-JJ »" >&2
      exit 1
    fi
    echo "${BASH_REMATCH[1]}"
    ;;
  notes)
    version=${2:?version attendue}
    notes=$(awk -v v="$version" '/^## /{ on = ($2 == v); next } on' "$file")
    if [ -z "${notes//[[:space:]]/}" ]; then
      echo "CHANGELOG : rien pour $version" >&2
      exit 1
    fi
    printf '%s\n' "$notes" | sed '/./,$!d'
    ;;
  *)
    echo "usage : changelog.sh version | notes vX.Y.Z" >&2
    exit 2
    ;;
esac
