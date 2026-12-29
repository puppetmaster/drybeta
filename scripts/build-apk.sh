#!/usr/bin/env bash
# Construit l'APK d'une version, signé par la clé de publication, dans dist/.
#   build-apk.sh vX.Y.Z
# Clé : DRYBETA_KEYSTORE, DRYBETA_KEYSTORE_PASSWORD, DRYBETA_KEY_ALIAS, DRYBETA_KEY_PASSWORD.
# FLUTTER : commande à utiliser (« fvm flutter » sur un poste avec fvm).
set -euo pipefail

version=${1:?version attendue}
: "${DRYBETA_KEYSTORE:?clé de publication attendue}"
read -ra flutter <<< "${FLUTTER:-flutter}"
cd "$(dirname "$0")/.."

# numéro croissant dans le temps (minutes) : la version la plus récente remplace toujours l'autre
(cd mobile && "${flutter[@]}" build apk --no-pub --release \
  --build-name "${version#v}" --build-number "$(($(date +%s) / 60))")

apk=mobile/build/app/outputs/flutter-apk/app-release.apk
sdk=${ANDROID_HOME:?ANDROID_HOME attendu}
signer=$(find "$sdk/build-tools" -name apksigner | sort -V | tail -n 1)
certs=$("$signer" verify --print-certs "$apk")
# publiée avec la clé d'essai (publique) ou de débogage, une version ne pourrait plus jamais être mise à jour
if [ -z "$certs" ] || grep -q 'CN=Android Debug' <<< "$certs"; then
  echo "APK non signé par la clé de publication" >&2
  exit 1
fi
printf '%s\n' "$certs"

rm -rf dist
mkdir dist
cp "$apk" "dist/drybeta-$version.apk"
(cd dist && sha256sum ./*.apk > SHA256SUMS)
