# Plan de réécriture — DryBeta / MétéoGrimpe

> Application météo dédiée à l'escalade avec score de conditions de grimpe (CCS)
> Suivi de l'avancement : cocher les cases au fil du développement

---

## Légende

- [ ] À faire
- [~] En cours
- [x] Terminé

---

## Phase 1 — Fondations du projet

**Objectif :** projet Flutter opérationnel, modèles de données chargés, navigation vide en place
**Durée estimée :** 2 jours

### 1.1 Initialisation avec FVM

- [x] Vérifier que FVM est installé et opérationnel (`fvm --version`) → FVM 4.0.5
- [x] Confirmer la version Flutter active (`fvm use stable`, contrôler `.fvmrc`) → Flutter 3.41.6 / Dart 3.11.4
- [x] Créer le projet Flutter (`fvm flutter create --org com.cadoles.drybeta --project-name meteogrimpe_app .`)
- [x] Copier `pubspec.yaml` avec les dépendances exactes (voir tableau ci-dessous)
- [x] Lancer `fvm flutter pub get` sans erreur
- [x] Copier `assets/sites_bfc.json` depuis `docs/sites_bfc.json`
- [x] Déclarer l'asset dans `pubspec.yaml` (`assets: - assets/sites_bfc.json`)

**Dépendances `pubspec.yaml` :**

```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  http: ^1.2.0
  shared_preferences: ^2.2.0
  weather_icons: ^3.0.0
  geolocator: ^13.0.2
  flutter_map: ^7.0.2
  latlong2: ^0.9.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
  flutter_launcher_icons: ^0.14.3
```

### 1.2 Modèle de données `Site`

**Fichier :** `lib/models/site.dart`

- [x] Créer la classe `Site` avec tous les champs issus de `sites_bfc.json` :
  - `nom`, `latitude`, `longitude`
  - `rock_type` (enum : limestone, granite, sandstone, gneiss, basalt)
  - `wall_orientations` (List\<String\>)
  - `wall_angle` (double, 0–150°)
  - `wind_exposure` (enum : sheltered, moderate, exposed)
  - `department`, `town`
  - `height_min`, `height_max`, `routes_count`
  - `grade_range`, `climbing_type`, `remarks`
- [x] Implémenter `Site.fromJson(Map<String, dynamic>)`
- [x] Implémenter `loadSites()` depuis les assets (Future\<List\<Site\>\>)
- [x] Test manuel : afficher le nombre de sites chargés en console

### 1.3 Utilitaires de rating

**Fichier :** `lib/utils/app_utils.dart`

- [x] `getRatingColor(String rating)` → Color
  - `excellent` → vert vif
  - `good` → jaune-vert
  - `fair` → orange
  - `poor` → rouge
  - `dangerous` → rouge foncé
  - `wet` → `Colors.blue.shade600`
- [x] `getRatingLabel(String rating)` → String (ex. `"🌧️ Mouillé"`)
- [x] `getRatingText(String rating)` → String sans emoji
- [x] `getRatingEmoji(String rating)` → String emoji seul

### 1.4 Structure de navigation vide

**Fichier :** `lib/main.dart`, `lib/screens/home_screen.dart`, `lib/screens/sites_screen.dart`

- [x] Thème sombre (`ThemeData.dark()`) avec couleurs de l'app (fond ~#1A1A1A)
- [x] `BottomNavigationBar` avec 2 onglets : Sites (icône montagne) + Favoris
- [x] Écrans vides avec titre pour valider la navigation

### 1.5 Validation de la phase 1

```bash
fvm flutter analyze        # ✅ 0 erreur, 0 warning
fvm flutter test           # ✅ 1 test passé (App démarre + navigation)
fvm flutter run            # App démarre, navigation fonctionne
```

---

## Phase 2 — Service météo (Open-Meteo)

**Objectif :** fetcher les données météo réelles depuis l'API Open-Meteo
**Durée estimée :** 2 jours

### 2.1 Modèle `WeatherData`

**Fichier :** `lib/services/weather.dart`

- [x] Créer la classe `WeatherData` avec les champs :
  - `temperature` (double) — température actuelle en °C
  - `humidity` (double) — humidité relative %
  - `precipitation24h` (double) — cumul précipitations 24h passées
  - `precipitation48h` (double) — cumul précipitations 24–48h passées
  - `currentPrecipitation` (double) — précipitations de l'heure courante
  - `windSpeed` (double) — vitesse vent km/h
  - `directRadiation` (double) — radiation solaire directe W/m²
  - `precipitationProbability` (double) — probabilité pluie %
  - `thunderstormProbability` (double) — probabilité orage %
  - `tempMax` (double), `tempMin` (double) — extrêmes journaliers
  - `hourly` (List\<HourlyWeather\>) — prévisions heure par heure
- [x] Créer `WeatherData.empty()` avec toutes les valeurs à 0
- [x] Créer la classe `HourlyWeather` :
  - `time` (DateTime)
  - `temperature`, `humidity`, `precipitation`, `precipitationProbability`
  - `thunderstormProbability`, `windSpeed`, `directRadiation`

### 2.2 Service `WeatherService`

**Fichier :** `lib/services/weather.dart`

- [x] Méthode `fetchWeather(double lat, double lon)` → `Future<WeatherData>`
- [x] URL HTTPS (correction critique bug PRODUCTION_PLAN 1.1) :
  ```
  https://api.open-meteo.com/v1/forecast
    ?latitude={lat}&longitude={lon}
    &hourly=temperature_2m,relative_humidity_2m,precipitation,
            precipitation_probability,thunderstorm_probability,
            direct_radiation,wind_speed_10m
    &daily=temperature_2m_max,temperature_2m_min
    &past_days=2&forecast_days=3&timezone=Europe/Paris
  ```
- [x] Timeout de 10 secondes sur la requête (correction bug PRODUCTION_PLAN 1.2)
- [x] Méthode `_getCurrentPrecipitation(List hourly)` → extraire l'heure courante
- [x] Méthode `_sumPrecipitation(List hourly, int hoursBack)` → cumul sur N heures
- [x] Gestion d'erreur : retourner `WeatherData.empty()` en cas d'échec réseau

### 2.3 Service `FavoritesService`

**Fichier :** `lib/services/favorites_service.dart`

- [x] `loadFavorites()` → `Future<Set<String>>` (noms des sites favoris)
- [x] `toggleFavorite(String siteName)` → `Future<void>`
- [x] `isFavorite(String siteName)` → bool
- [x] Persistance via `SharedPreferences`

### 2.4 Tests du service météo

**Fichier :** `test/weather_service_test.dart`

- [x] Test que `WeatherData.empty()` initialise tous les champs à 0
- [x] Test que `currentPrecipitation` est correctement extrait de la liste horaire
- [x] Test que `precipitation24h` cumule les 24 dernières heures
- [x] Test mock HTTP : réponse valide → WeatherData correctement parsée
- [x] Test mock HTTP : timeout → retourne WeatherData.empty()

### 2.5 Validation de la phase 2

```bash
fvm flutter test test/weather_service_test.dart   # ✅ 5 tests passés
fvm flutter analyze                               # ✅ 0 erreur, 0 warning
```

---

## Phase 3 — Algorithme CCS (cœur métier)

**Objectif :** implémenter l'intégralité du score de grimpe selon `DryBeta_Methode_Calcul.md`
**Durée estimée :** 3 jours

### 3.1 Calculateur solaire

**Fichier :** `lib/services/solar_calculator.dart`

- [x] `solarDeclination(int dayOfYear)` → double (formule Spencer 1971)
  ```
  γ = 2π × (dayOfYear − 1) / 365
  δ = 0.396372 − 22.913·cos(γ) + 4.025·sin(γ) − 0.387·cos(2γ)
      + 0.052·sin(2γ) − 0.155·cos(3γ) + 0.085·sin(3γ)
  ```
- [x] `equationOfTime(int dayOfYear)` → double (minutes)
  ```
  b = 2π × (dayOfYear − 81) / 364
  EoT = 9.87·sin(2b) − 7.53·cos(b) − 1.5·sin(b)
  ```
- [x] `sunriseSunset(double lat, double lon, DateTime date)` → `(DateTime sunrise, DateTime sunset)` (formule NOAA)
- [x] `wallSunHours(double wallAzimuth, double lat, double lon, DateTime date)` → double
  - Balayage toutes les 15 minutes de lever à coucher
  - Condition : `|azimut_soleil − azimut_paroi| < 90°` (modulo 360°)
  - Trigonométrie sphérique pour élévation et azimut solaires

**Tests :** `test/solar_calculator_test.dart`
- [x] Lever/coucher soleil à une date et position connues (marge réaliste validée par test)
- [x] Paroi Sud en été : sun_hours > 8h
- [x] Paroi Nord en hiver : sun_hours ≈ 0h

### 3.2 Rock Dryness Index (RDI) — poids 35%

**Fichier :** `lib/services/scoring.dart`

- [x] Map `K_rock` : `{limestone: 1.3, granite: 0.7, sandstone: 1.5, gneiss: 1.0, basalt: 0.8}`
- [x] `K_inclination(double angle)` :
  ```
  K_inclination = 0.5 + 1.5 × sigmoid((angle − 90) / 30)
  ```
- [x] `K_orientation(double azimuth)` :
  ```
  K_orientation = 1.15 + 0.65 × cos(azimuth − 180°)
  ```
- [x] `evaporationRate(double tempAir, double dewPoint, double windKmh)` :
  ```
  E = max(0.05, 0.15 × (T_air − T_rosée) × (1 + V_vent / 10))
  ```
- [x] `computeRDI(WeatherData w, Site site)` → double [0–10]
  - `P_eff = P_24h × 0.7 + P_48h × 0.3`
  - `T_drying = (P_eff × K_rock × (1 / K_inclination)) / (K_orientation × E)`
  - `score = 10 × exp(−T_drying / 8.0)`
  - **Règle pluie active :** si `currentPrecipitation > 0.1` → score = 0

### 3.3 Friction Index (FI) — poids 30%

- [x] `dewPoint(double tempAir, double humidity)` (Magnus-Tetens) :
  ```
  γ = ln(HR/100) + 17.625 × T / (243.04 + T)
  DewPoint = 243.04 × γ / (17.625 − γ)
  ```
- [x] `rockTemperature(double tempAir, double radiation, double kOrientation)` :
  ```
  T_rocher = T_air + radiation × 0.025 × K_orientation / 1.8
  ```
- [x] `scoreFrictionTemp(double tRocher)` (gaussienne asymétrique) :
  ```
  σ = 12 si T_rocher < 13°C, sinon σ = 8
  f_T = 10 × exp(−(T_rocher − 13)² / (2σ²))
  ```
- [x] `scoreFrictionHumidity(double humidity)` :
  ```
  f_HR = max(0, (90 − HR) / 40) × 10
  ```
- [x] `computeFI(WeatherData w, Site site)` → double [0–10]
  - `FI = sqrt(f_T × f_HR)` (moyenne géométrique)
  - **Règle condensation :** si `(T_air − DewPoint) < 3` → `f_T = min(f_T, 2)`, `f_HR = min(f_HR, 2)`
  - **Règle pluie active :** si `currentPrecipitation > 0.1` → score = 0.5

### 3.4 Comfort Index (CI) — poids 20%

- [x] `windChill(double temp, double windKmh)` (formule NOAA 2001, valide T < 10°C et V > 4.8 km/h) :
  ```
  T_ressentie = 13.12 + 0.6215×T − 11.37×V^0.16 + 0.3965×T×V^0.16
  ```
- [x] `scoreThermal(double tRessentie)` (interpolation linéaire par paliers) :
  - `< −10°C` → 0 ; `−10 à 0°C` → 1–5 ; `0 à 10°C` → 5–9 ; `10 à 22°C` → 10 ; `22 à 30°C` → 6–10 ; `30 à 38°C` → 2–6 ; `> 38°C` → 1
- [x] Map `exposureFactor` : `{sheltered: 0.4, moderate: 1.0, exposed: 1.5}`
- [x] `scoreWind(double windKmh, String exposure)` → double [0–10]
- [x] `scoreSun(double sunHours, double tempAir)` :
  ```
  Si T < 15°C : sun_score = min(10, sunHours / 6 × 10)
  Si T > 25°C : sun_score = max(0, 10 − sunHours × 1.5)
  Interpolation linéaire entre 15°C et 25°C
  ```
- [x] `computeCI(WeatherData w, Site site, double sunHours)` → double [0–10]
  ```
  CI = thermal × 0.40 + wind × 0.35 + sun × 0.25
  ```

### 3.5 Stability Index (SI) — poids 15%

- [x] `scoreRain(double precipProbability)` :
  ```
  rain_score = max(0, 10 − precipProbability / 10)
  ```
- [x] `scoreThermalAmplitude(double tMax, double tMin)` :
  - Δ < 8°C → 10 ; Δ 8–12°C → 5–10 ; Δ 12–15°C → 3–5 ; Δ > 15°C → 0–3
- [x] `computeSI(WeatherData w)` → double [0–10]
  ```
  SI = rain_score × 0.60 + thermal_amplitude_score × 0.40
  ```

### 3.6 Score global CCS

- [x] `compute(WeatherData w, Site site, DateTime date)` → `CCSResult`
  ```dart
  class CCSResult {
    final double ccs;        // Score final [0–10]
    final double rdi;
    final double fi;
    final double ci;
    final double si;
    final String rating;     // excellent / good / fair / poor / dangerous / wet
    final bool thunderstormAlert;
    final String limitingFactor;  // L'indicateur le plus bas (si CCS < 8)
    final String summaryMessage;
  }
  ```
- [x] Formule CCS :
  ```
  CCS = RDI × 0.35 + FI × 0.30 + CI × 0.20 + SI × 0.15
  ```
- [x] **Règle absolue orage :** si `thunderstormProbability > 30%` dans la fenêtre de grimpe → CCS = 0, rating = "dangerous", alerte = true
- [x] **Règle pluie active :** si `currentPrecipitation > 0.1` → CCS −= 4.0, rating = "wet"
- [x] Détermination du `limitingFactor` : indicateur avec le score le plus bas (si CCS < 8)
- [x] `computeHourly(WeatherData w, Site site)` → `List<CCSResult>` (une par heure)

### 3.7 Tests du scoring

**Fichier :** `test/scoring_test.dart`

- [x] RDI : grès sans pluie récente → score élevé
- [x] RDI : calcaire, pluie 24h = 30mm → score ≈ 0–2
- [x] RDI : `currentPrecipitation = 0.5` → score = 0
- [x] FI : T=13°C, HR=50% → score ≈ 10
- [x] FI : HR=90% → score ≈ 0
- [x] FI : `(T_air − DewPoint) < 3` → FI plafonné à ≈ 2
- [x] FI : `currentPrecipitation = 0.5` → score = 0.5
- [x] CI : vent 0 km/h, T=18°C → score élevé
- [x] CI : vent 70 km/h → score dégradé de façon cohérente avec la formule CI
- [x] SI : orage 50% → SI bas
- [x] CCS global : orage > 30% → CCS = 0 forcé
- [x] CCS global : `currentPrecipitation = 1.0` → rating = "wet"
- [x] SolarCalculator : paroi Nord + 15 décembre → wallSunHours ≈ 0

```bash
fvm flutter test test/scoring_test.dart           # ✅ 12 tests passés
fvm flutter test test/solar_calculator_test.dart  # ✅ 3 tests passés
```

---

## Phase 4 — Interface : liste des sites (écran Favoris)

**Objectif :** reproduire fidèlement le screenshot `flutter_01.png`
**Durée estimée :** 2 jours

### 4.1 Controller des sites

**Fichier :** `lib/controllers/site_controller.dart`

- [x] `ChangeNotifier` (ou `ValueNotifier`) — pas de BuildContext dans le controller
- [x] `loadSites()` → charger depuis assets
- [x] `filteredSites` → cache calculé (éviter recalcul inutile)
- [x] `fetchAllWeather()` → météo en parallèle pour tous les favoris
- [x] `refresh()` → re-fetch météo
- [x] `AppLifecycleObserver` → refresh automatique au retour en foreground

### 4.2 Widget `SiteCard`

**Fichier :** `lib/widgets/site_card.dart`

D'après le screenshot :
- [x] Badge score : `Container` arrondi fond coloré, chiffre blanc (ex. `8.7`)
- [x] Nom du site en blanc, ville en gris dessous
- [x] Badges `rock_type` + orientation(s) en chips arrondies
- [x] Ligne météo : température + humidité + vent avec icônes
- [x] Étoile favori en haut à droite (toggleable)
- [x] Fond de card légèrement plus clair que le fond de page

### 4.3 Écran Favoris

**Fichier :** `lib/screens/home_screen.dart`

- [x] AppBar : `"Mes Favoris"` avec hamburger menu à gauche
- [x] Sous-titre : `"✓ Données à jour"` ou indicateur de dernière synchro
- [x] `ListView.builder` des sites favoris triés par score (meilleur en premier)
- [x] Pull-to-refresh (`RefreshIndicator`)
- [x] État vide : message si aucun favori
- [x] `CircularProgressIndicator` pendant le fetch initial

### 4.4 Validation de la phase 4

```bash
fvm flutter test   # ✅ tests passés
fvm flutter analyze # ✅ 0 erreur, 0 warning
fvm flutter run    # ⏳ vérification visuelle manuelle encore à faire
```

---

## Phase 5 — Écran détail d'un site

**Objectif :** afficher le score détaillé, les indicateurs et les prévisions horaires
**Durée estimée :** 2 jours

### 5.1 Structure de l'écran

**Fichier :** `lib/screens/site_detail.dart`

- [ ] AppBar avec le nom du site
- [ ] Section **Score principal** :
  - Grand chiffre CCS avec couleur du rating
  - Label rating (`getRatingLabel`) et texte explicatif (`getRatingText`)
- [ ] **Alerte orage** (si thunderstormAlert) : bannière rouge `"⛔ ORAGE DÉTECTÉ — Ne pas grimper"`
- [ ] **Alerte pluie** (si currentPrecipitation > 0.1) : bannière bleue `"🌧️ IL PLEUT ACTUELLEMENT"`

### 5.2 Décomposition des indicateurs

- [ ] 4 lignes : RDI, FI, CI, SI avec :
  - Nom complet de l'indicateur
  - Score sur 10 (avec barre de progression colorée)
  - Poids en % (35%, 30%, 20%, 15%)
- [ ] **Facteur limitant** mis en évidence si CCS < 8

### 5.3 Widget `AboutScore`

**Fichier :** `lib/widgets/site_detail/about_score.dart`

- [ ] Explication textuelle du score actuel
- [ ] Description de chaque indicateur (RDI, FI, CI, SI)
- [ ] Tableau des ratings avec couleurs
- [ ] Documentation du rating "wet" (bleu, factuel, non anxiogène)

### 5.4 Prévisions horaires

- [ ] Graphique ou liste des CCS heure par heure sur 24h
- [ ] Indicateur visuel des heures avec orage ou pluie
- [ ] Scroll horizontal

### 5.5 Informations du site

- [ ] Type de roche, angle de paroi, exposition vent
- [ ] Orientations des parois
- [ ] Département, commune
- [ ] Hauteur, nombre de voies, cotations

### 5.6 Validation de la phase 5

```bash
fvm flutter run            # Test sur device
fvm flutter analyze
```

---

## Phase 6 — Écran liste de tous les sites

**Objectif :** parcourir et rechercher parmi les 50+ sites BFC
**Durée estimée :** 1 jour

**Fichier :** `lib/screens/sites_screen.dart`

- [ ] `ListView` de tous les sites avec `SiteCard` simplifié (sans météo, ou météo chargée à la demande)
- [ ] Barre de recherche par nom
- [ ] Filtre par département
- [ ] Filtre par type de roche
- [ ] Tri par distance (géolocalisation via `geolocator`)
- [ ] Tap → navigation vers `SiteDetail`
- [ ] Bouton favori sur chaque site

---

## Phase 7 — Tests, finitions et build release

**Objectif :** application stable et buildable en release
**Durée estimée :** 1 jour

### 7.1 Tests complets

```bash
fvm flutter test                   # Tous les tests
fvm flutter analyze                # 0 erreur, 0 warning
```

- [ ] Tests unitaires scoring : tous les cas limites (cf. phase 3.7)
- [ ] Tests unitaires WeatherService (cf. phase 2.4)
- [ ] Tests SolarCalculator (cf. phase 3.1)

### 7.2 Permissions Android

**Fichier :** `android/app/src/main/AndroidManifest.xml`

- [ ] Permission internet : `<uses-permission android:name="android.permission.INTERNET"/>`
- [ ] Permission géolocalisation : `ACCESS_FINE_LOCATION` et `ACCESS_COARSE_LOCATION`
- [ ] `android:usesCleartextTraffic="false"` (forcer HTTPS)

### 7.3 Icône et splash

- [ ] Créer `assets/icon/app_icon.png` (1024×1024 px minimum)
- [ ] Configurer `flutter_launcher_icons` dans `pubspec.yaml`
- [ ] Lancer `fvm flutter pub run flutter_launcher_icons`

### 7.4 Build de validation

```bash
fvm flutter build apk                  # Debug APK
fvm flutter build apk --release        # Release APK
fvm flutter install                    # Installer sur device de test
```

---

## Corrections connues à appliquer (issues du PRODUCTION_PLAN.md)

Ces bugs existaient dans l'ancienne version et **doivent être corrigés dès l'écriture** :

- [ ] **1.1** URL Open-Meteo en HTTPS (jamais HTTP)
- [ ] **1.2** Timeout 10 secondes sur toutes les requêtes HTTP
- [ ] **1.3** Pas de `Future.delayed` dans les catch des `RateLimitException` (fuite mémoire)
- [ ] **1.4** Le cache retourne les vraies données météo, pas des données factices
- [ ] **2.1** Pas de `BuildContext` dans `SiteController`
- [ ] **2.2** Cache de `filteredSites` pour éviter le recalcul à chaque accès
- [ ] **2.3** `AppLifecycleObserver` pour le refresh automatique

---

## Commandes FVM de référence

```bash
# Vérification de l'environnement
fvm --version
fvm use stable
fvm flutter --version

# Développement quotidien
fvm flutter pub get
fvm flutter run
fvm flutter analyze

# Tests
fvm flutter test
fvm flutter test test/scoring_test.dart
fvm flutter test test/solar_calculator_test.dart
fvm flutter test test/weather_service_test.dart

# Build
fvm flutter build apk
fvm flutter build apk --release
fvm flutter pub run flutter_launcher_icons
```

---

## Avancement global

| Phase | Titre | Statut |
|---|---|---|
| 1 | Fondations du projet | [x] |
| 2 | Service météo Open-Meteo | [ ] |
| 3 | Algorithme CCS | [ ] |
| 4 | Interface liste favoris | [ ] |
| 5 | Écran détail d'un site | [ ] |
| 6 | Liste de tous les sites | [ ] |
| 7 | Tests, finitions, build release | [ ] |

---

*Basé sur l'analyse des vestiges : `DryBeta_Methode_Calcul.md`, `PRODUCTION_PLAN.md`, `rain_handling.md`, `pubspec.yaml`, `sites_bfc.json`, `flutter_01.png`*
