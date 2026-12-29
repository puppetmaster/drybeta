# Publier une version

Tout se fait depuis un téléphone, sur GitHub, une fois la mise en place terminée.

## À chaque version

1. Dans `CHANGELOG.md`, sous `## À venir`, ajouter un titre daté au-dessus de ce qui part :

   ```
   ## À venir

   ## v1.0.0 — 2027-01-15

   - Note de grimpe refaite…
   ```

2. Ouvrir une PR. La CI analyse, teste et construit un APK d'essai, à télécharger depuis la page du run. Il remplace l'APK d'essai précédent, pas une version publiée.
3. Fusionner : c'est l'accord de publication. Le workflow `release` refait les tests, attend le délai ou l'approbation, puis publie `drybeta-vX.Y.Z.apk` et sa somme SHA-256 dans une release GitHub, avec le texte du CHANGELOG.

Pour annuler, arrêter le run pendant l'attente. En cas d'échec, corriger puis relancer `release` depuis l'onglet Actions : une version déjà publiée n'est jamais refaite. Un titre mal formé arrête le workflow. `v1.1.0-rc.1` donne une préversion.

Le numéro de version vient du CHANGELOG, pas de `pubspec.yaml` ; le numéro interne d'Android augmente avec le temps.

## Mise en place, une seule fois

### 1. Clé de signature

Android n'accepte une mise à jour que signée par la même clé. **Clé perdue : plus aucune mise à jour possible.** En garder une copie, avec son mot de passe, hors de cette machine.

```bash
keytool -genkeypair -v -keystore ~/drybeta.jks -storetype PKCS12 -alias drybeta -keyalg RSA -keysize 4096 -validity 10000
```

Le fichier ne va jamais dans le dépôt. `mobile/android/app/essai.keystore`, lui, y est exprès : cette clé publique ne signe que les APK d'essai, et `scripts/build-apk.sh` refuse de publier avec.

### 2. Environnement « publication »

Dans le dépôt GitHub, Settings › Environments › New environment, nommé `publication` :

- **Wait timer** (10 minutes par exemple) ou **Required reviewers**. Sans l'un des deux, le workflow refuse de publier. Sur un dépôt privé, ces protections demandent une offre payante de GitHub.
- **Deployment branches** : `main` seulement.
- Quatre secrets, dans l'environnement et non dans le dépôt, pour qu'aucune PR ne puisse les lire :

| Secret | Contenu |
|---|---|
| `ANDROID_KEYSTORE_B64` | sortie de `base64 -w0 ~/drybeta.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | mot de passe du fichier |
| `ANDROID_KEY_ALIAS` | `drybeta` |
| `ANDROID_KEY_PASSWORD` | le même mot de passe (format PKCS12) |

### 3. Branche `main`

Settings › Rules : demander une PR et la réussite de `verifier` avant la fusion.

## Identifiant de l'application

`io.github.puppetmaster.drybeta` (`mobile/android/app/build.gradle.kts`), choisi avant la première version. Après publication, le changer donnerait une autre application, sans mise à jour possible.

## Icône

Les dessins sont les SVG de `mobile/assets/icon/`. Après une retouche, refaire les PNG du même nom en 1024 × 1024, puis lancer `fvm dart run flutter_launcher_icons` dans `mobile/`. Annuler ensuite ce que cet outil change dans `project.pbxproj` : il y abîme un réglage iOS.

## Changer de version de Flutter

Dans `.github/actions/flutter/action.yml`, changer `FLUTTER_VERSION` et `FLUTTER_COMMIT` ensemble.
