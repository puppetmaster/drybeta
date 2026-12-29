#!/usr/bin/env bash
# Tests de changelog.sh.
set -euo pipefail

cd "$(dirname "$0")"
CHANGELOG=$(mktemp)
export CHANGELOG
trap 'rm -f "$CHANGELOG"' EXIT

check() { # nom, attendu, obtenu
  if [ "$2" != "$3" ]; then
    printf 'ÉCHEC %s\n  attendu : %s\n  obtenu  : %s\n' "$1" "$2" "$3" >&2
    exit 1
  fi
}
refuse() { # nom, commande…
  local name=$1
  shift
  if "$@" >/dev/null 2>&1; then
    echo "ÉCHEC $name : aurait dû être refusé" >&2
    exit 1
  fi
}

printf '# Journal\n\n## À venir\n\n- idée\n' > "$CHANGELOG"
check "rien à publier" "" "$(./changelog.sh version)"

printf '# Journal\n\n## À venir\n\n- idée\n\n## v1.10.0 — 2027-01-02\n\n- neuf\n\n### Détail\n\n- fin\n\n## v1.1.0 — 2026-12-01\n\n- vieux\n' > "$CHANGELOG"
check "version" "v1.10.0" "$(./changelog.sh version)"
check "notes" "$(printf -- '- neuf\n\n### Détail\n\n- fin')" "$(./changelog.sh notes v1.10.0)"
check "dernière section" "- vieux" "$(./changelog.sh notes v1.1.0)"
refuse "version absente" ./changelog.sh notes v1.1

printf '## v2.0.0-rc.1 — 2027-01-02\n\n- essai\n' > "$CHANGELOG"
check "préversion" "v2.0.0-rc.1" "$(./changelog.sh version)"

# une faute de frappe ne doit pas publier la version d'avant
printf '## 1.2.0 - 2027-01-02\n\n- a\n\n## v1.1.0 — 2026-12-01\n\n- b\n' > "$CHANGELOG"
refuse "titre mal formé" ./changelog.sh version

echo "changelog.sh : tests réussis"
