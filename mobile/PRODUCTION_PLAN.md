# Plan de mise en production - MétéoGrimpe

Date d'analyse : 2026-03-27
Priorités : 🔴 Critique | 🟠 Haute | 🟡 Moyenne | 🟢 Nice-to-have

---

## Phase 1 — Corrections critiques (sécurité & fiabilité)

### 1.1 HTTPS pour l'API météo 🔴

**Fichier :** `lib/services/weather.dart:177`

**Problème :** L'URL de l'API utilise `http://` au lieu de `https://`, exposant les données en clair.

**Prompt :**
```
Dans lib/services/weather.dart, remplace la constante _baseUrl :
  static const String _baseUrl = 'http://api.open-meteo.com/v1/forecast';
par :
  static const String _baseUrl = 'https://api.open-meteo.com/v1/forecast';

Vérifie également que le manifest Android (android/app/src/main/AndroidManifest.xml)
n'a pas de cleartext traffic autorisé (android:usesCleartextTraffic="true") et
supprime cette permission si elle est présente.
```

---

### 1.2 Timeout sur les appels HTTP 🔴

**Fichier :** `lib/services/weather.dart:208`

**Problème :** `http.get()` sans timeout bloque indéfiniment si le serveur ne répond pas.

**Prompt :**
```
Dans lib/services/weather.dart, dans la méthode fetch(), modifie l'appel HTTP
pour ajouter un timeout de 10 secondes :

Avant :
  final resp = await http.get(Uri.parse(url));

Après :
  final resp = await http.get(Uri.parse(url))
      .timeout(const Duration(seconds: 10));

Le TimeoutException est déjà géré par RetryHelper (lib/utils/retry_helper.dart:28),
aucune autre modification n'est nécessaire.
```

---

### 1.3 Fuite mémoire lors du RateLimitException 🔴

**Fichier :** `lib/controllers/site_controller.dart:229-235`

**Problème :** Un `Future.delayed` est lancé sans vérifier si le controller a été `dispose()`.
Le callback peut tenter d'accéder à un objet libéré.

**Prompt :**
```
Dans lib/controllers/site_controller.dart :

1. Ajoute un champ booléen _disposed = false dans la classe SiteController.

2. Dans la méthode dispose(), ajoute _disposed = true; avant super.dispose().

3. Dans le bloc catch de _fetchScore(), modifie le Future.delayed :
   Avant :
     Future.delayed(const Duration(seconds: 2), () {
       if (!_isProcessingQueue) _processBatch();
     });

   Après :
     Future.delayed(const Duration(seconds: 2), () {
       if (!_disposed && !_isProcessingQueue) _processBatch();
     });

4. Dans la méthode _notifyListeners(), le Timer de debounce peut aussi déclencher
   après dispose. Wrape le callback :
   Avant :
     () => notifyListeners(),
   Après :
     () { if (!_disposed) notifyListeners(); },
```

---

### 1.4 Données météo fictives dans le cache restauré 🔴

**Fichier :** `lib/controllers/site_controller.dart:335-353`

**Problème :** Quand un score est restauré du cache, le WeatherData est recréé avec des
valeurs hardcodées (temperature: 15, humidity: 50...) au lieu des valeurs réelles.
Tout widget affichant `score.weather.temperature` affichera 15°C même en plein été.

**Prompt :**
```
Dans lib/controllers/site_controller.dart, dans la méthode _scoreToJson(), ajoute
les champs météo réels au JSON sérialisé :

Dans _scoreToJson(), ajoute dans le Map retourné :
  'weather_temperature': score.weather.temperature,
  'weather_humidity': score.weather.relativeHumidity,
  'weather_dewPoint': score.weather.dewPoint,
  'weather_precipitation24h': score.weather.precipitation24h,
  'weather_precipitation48h': score.weather.precipitation48h,
  'weather_currentPrecipitation': score.weather.currentPrecipitation,
  'weather_precipitationProbability': score.weather.precipitationProbability,
  'weather_windSpeed': score.weather.windSpeed,
  'weather_windDirection': score.weather.windDirection,
  'weather_cloudCover': score.weather.cloudCover,
  'weather_solarRadiation': score.weather.solarRadiation,
  'weather_thunderstormAlert': score.weather.thunderstormAlert,
  'weather_temperatureAmplitude': score.weather.temperatureAmplitude,
  'weather_weatherCode': score.weather.weatherCode,
  'weather_timestamp': score.weather.timestamp.toIso8601String(),

Dans _scoreFromJson(), remplace la création hardcodée du WeatherData par :
  final restoredWeather = WeatherData(
    temperature: (json['weather_temperature'] as num?)?.toDouble() ?? 15.0,
    relativeHumidity: (json['weather_humidity'] as num?)?.toDouble() ?? 50.0,
    dewPoint: (json['weather_dewPoint'] as num?)?.toDouble() ?? 5.0,
    precipitation24h: (json['weather_precipitation24h'] as num?)?.toDouble() ?? 0.0,
    precipitation48h: (json['weather_precipitation48h'] as num?)?.toDouble() ?? 0.0,
    currentPrecipitation: (json['weather_currentPrecipitation'] as num?)?.toDouble() ?? 0.0,
    precipitationProbability: (json['weather_precipitationProbability'] as num?)?.toDouble() ?? 0.0,
    windSpeed: (json['weather_windSpeed'] as num?)?.toDouble() ?? 0.0,
    windDirection: (json['weather_windDirection'] as num?)?.toDouble() ?? 0.0,
    cloudCover: (json['weather_cloudCover'] as num?)?.toDouble() ?? 0.0,
    solarRadiation: (json['weather_solarRadiation'] as num?)?.toDouble() ?? 0.0,
    thunderstormAlert: json['weather_thunderstormAlert'] as bool? ?? false,
    temperatureAmplitude: (json['weather_temperatureAmplitude'] as num?)?.toDouble() ?? 0.0,
    weatherCode: (json['weather_weatherCode'] as num?)?.toInt() ?? 0,
    timestamp: json['weather_timestamp'] != null
        ? DateTime.parse(json['weather_timestamp'] as String)
        : DateTime.now(),
    forecast: forecastList,
    hourly: hourlyList,
  );

Note : les entrées de cache existantes n'auront pas ces champs → les valeurs par défaut
assureront la rétrocompatibilité. Vider le cache après ce changement lors de la prochaine
mise à jour (appeler clearCache() dans le upgrade path).
```

---

## Phase 2 — Architecture (qualité du code)

### 2.1 Supprimer BuildContext du SiteController 🟠

**Fichiers :** `lib/controllers/site_controller.dart`, `lib/main.dart`

**Problème :** Le controller dépend du contexte UI pour charger les assets, ce qui viole
la séparation des couches et rend les tests difficiles.

**Prompt :**
```
Refactore lib/controllers/site_controller.dart pour supprimer la dépendance à BuildContext :

1. Crée un nouveau service lib/services/sites_repository.dart :
   class SitesRepository {
     Future<List<ClimbingSite>> loadSites() async {
       final bundle = ServicesBinding.instance.defaultBinaryMessenger;
       // Utiliser rootBundle de flutter/services.dart
       final String sitesJson = await rootBundle.loadString('assets/sites_bfc.json');
       final Map<String, dynamic> data = json.decode(sitesJson);
       final List<dynamic> sitesList = data['sites'];
       return sitesList.map((s) => ClimbingSite.fromJson(s)).toList();
     }
   }

2. Dans SiteController :
   - Ajoute SitesRepository comme dépendance injectée (avec valeur par défaut)
   - Modifie loadSites() : supprime le paramètre BuildContext, utilise _repository.loadSites()
   - Modifie refreshData() : même traitement

3. Dans lib/main.dart :
   - Retire le paramètre context des appels _controller.loadSites() et _controller.refreshData()

4. Dans les tests, le SitesRepository pourra être mocké pour injecter des données de test.
```

---

### 2.2 Mettre en cache filteredSites 🟠

**Fichier :** `lib/controllers/site_controller.dart:93-111`

**Problème :** `filteredSites` est recalculé à chaque accès. `paginatedSites` et `hasMoreSites`
l'appellent séparément, causant plusieurs filtrages complets par build.

**Prompt :**
```
Dans lib/controllers/site_controller.dart :

1. Ajoute un champ cache :
   List<ClimbingSite>? _filteredSitesCache;

2. Transforme le getter filteredSites pour utiliser le cache :
   List<ClimbingSite> get filteredSites {
     return _filteredSitesCache ??= _computeFilteredSites();
   }

   List<ClimbingSite> _computeFilteredSites() {
     final favorites = _favoritesService.getFavorites();
     return _sites.where((site) {
       if (_showFavoritesOnly && !favorites.contains(site.name)) return false;
       if (_filterRating != null) {
         final score = _scores[site.name];
         if (score?.rating != _filterRating) return false;
       }
       if (_filterRockType != null && site.rockType != _filterRockType) return false;
       if (_filterDepartment != null && site.department != _filterDepartment) return false;
       return true;
     }).toList();
   }

3. Invalide le cache dans toutes les méthodes qui modifient les filtres ou les scores :
   - setShowFavoritesOnly() : ajouter _filteredSitesCache = null;
   - setFilterRating() : ajouter _filteredSitesCache = null;
   - setFilterRockType() : ajouter _filteredSitesCache = null;
   - setFilterDepartment() : ajouter _filteredSitesCache = null;
   - clearFilters() : ajouter _filteredSitesCache = null;
   - toggleFavorite() : ajouter _filteredSitesCache = null;
   - Dans _processBatch() après la mise à jour des scores : ajouter _filteredSitesCache = null;
   - Dans loadSites() et refreshData() : ajouter _filteredSitesCache = null;
```

---

### 2.3 Cycle de vie de l'app (AppLifecycleObserver) 🟡

**Fichier :** `lib/main.dart`

**Prompt :**
```
Dans lib/main.dart, dans _HomeScreenState :

1. Implements WidgetsBindingObserver :
   class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {

2. Dans initState(), enregistre l'observer :
   WidgetsBinding.instance.addObserver(this);

3. Dans dispose(), désenregistre :
   WidgetsBinding.instance.removeObserver(this);

4. Override didChangeAppLifecycleState() :
   @override
   void didChangeAppLifecycleState(AppLifecycleState state) {
     if (state == AppLifecycleState.resumed) {
       // Rafraîchir si le cache est expiré (plus de 2h depuis la dernière mise à jour)
       final lastUpdate = _controller.lastUpdate;
       if (lastUpdate != null) {
         final elapsed = DateTime.now().difference(lastUpdate);
         if (elapsed > const Duration(hours: 2)) {
           _controller.refreshData(context);
         }
       }
     }
   }
```

---

## Phase 3 — Tests

### 3.1 Tests unitaires du ScoringEngine 🟠

**Fichier à créer :** `test/services/scoring_test.dart`

**Prompt :**
```
Crée le fichier test/services/scoring_test.dart avec des tests unitaires complets
pour lib/services/scoring.dart.

Structure des tests à couvrir :

group('ScoringEngine.compute', () {
  // Helper pour créer un WeatherData de test
  WeatherData makeWeather({...}) {...}
  ClimbingSite makeSite({...}) {...}

  test('retourne rating=dangerous si orage', () {
    // weather avec thunderstormAlert: true
    // Vérifie que ccs == 0 et rating == 'dangerous'
  });

  test('retourne rating=wet si pluie active > 0.1mm', () {
    // weather avec currentPrecipitation: 0.5
    // Vérifie rating == 'wet'
  });

  test('score clampé entre 0 et 10', () {
    // conditions extrêmes (beaucoup de pluie + froid + vent)
    // Vérifie que ccs est bien dans [0, 10]
  });

  test('malus de nuit appliqué', () {
    // Mocker DateTime.now() ou utiliser un weather avec timestamp la nuit
    // Vérifie que le ccs est plus bas la nuit
  });

  test('rock sandstone sèche plus lentement que granite', () {
    // Même weather avec précipitations, rockType différent
    // sandstone.rockDryness.score < granite.rockDryness.score
  });

  test('orientation sud reçoit plus de soleil que nord', () {
    // Même site, orientation différente
    // sud.comfort.sunExposureScore > nord.comfort.sunExposureScore
  });
});

group('ScoringEngine.computeHourly', () {
  test('ccs = 0 si pluie active + malus nuit', () {...});
  test('friction catastrophique sous la pluie', () {...});
  test('condensation détectée si temp-dewPoint < 3', () {...});
});

group('_ratingFromScore', () {
  // Tester chaque seuil : 8+ excellent, 6+ good, etc.
});
```

---

### 3.2 Tests unitaires du WeatherService 🟠

**Fichier à créer :** `test/services/weather_test.dart`

**Prompt :**
```
Ajoute mockito ou http_mock_adapter comme dev dependency dans pubspec.yaml.

Crée test/services/weather_test.dart pour tester lib/services/weather.dart :

Cas à couvrir :
- fetch() retourne les données parsées correctement depuis une réponse JSON mockée
- fetch() utilise le cache si la données a < 10 minutes
- fetch() ignore le cache expiré et refetch
- fetch() gère une réponse HTTP 500 avec retry
- fetch() lève NetworkException si SocketException après max retries
- fetch() retourne les données en cache stale si l'API échoue (fallback)
- Le cache LRU évince la plus ancienne entrée au-delà de 50 entrées
- _buildUrl() encode correctement les coordonnées GPS

Note : pour mocker http.get(), utiliser le package mocktail ou http.MockClient.
```

---

### 3.3 Tests du SiteController 🟡

**Fichier à créer :** `test/controllers/site_controller_test.dart`

**Prompt :**
```
Crée test/controllers/site_controller_test.dart :

Prérequis : mocker WeatherService et FavoritesService.

Cas à couvrir :
- État initial : loadingState == idle, sites vide
- loadSites() passe par loading -> loaded
- loadSites() passe par loading -> error si exception
- filteredSites retourne les bons sites selon showFavoritesOnly
- filteredSites filtre correctement par rating, rockType, department
- paginatedSites retourne au max _pageSize éléments
- loadMoreSites() incrémente la page
- hasMoreSites retourne false quand tout est chargé
- toggleFavorite() déclenche notifyListeners
- clearFilters() remet tous les filtres à null
- dispose() annule le timer de debounce sans exception
```

---

### 3.4 Tests du SolarCalculator 🟡

**Fichier à créer :** `test/services/solar_test.dart`

**Prompt :**
```
Crée test/services/solar_test.dart pour valider les calculs astronomiques :

Cas à couvrir avec des valeurs de référence connues :
- Solstice d'été (21 juin) à Lyon (45.7°N, 4.8°E) :
  sunrise ≈ 05h35 UTC, sunset ≈ 21h00 UTC
  daylight ≈ 15h25

- Solstice d'hiver (21 décembre) à Lyon :
  sunrise ≈ 07h40 UTC, sunset ≈ 16h50 UTC

- Soleil polaire (lat > 66°N en juin) : wallSunHours == 24h

- Nuit polaire (lat > 66°N en décembre) : wallSunHours == 0

- Orientation Sud à midi solstice d'été : wallSunHours > 8h
- Orientation Nord en été : wallSunHours faibles (mur peu ensoleillé)

Tolérance admise : ±15 minutes sur les horaires (approximations légitimes).
```

---

## Phase 4 — Observabilité & Erreurs

### 4.1 Crash reporting (Sentry ou Firebase Crashlytics) 🟠

**Prompt :**
```
Intègre Sentry Flutter dans l'application pour le suivi des erreurs production :

1. Ajoute dans pubspec.yaml :
   dependencies:
     sentry_flutter: ^8.0.0

2. Modifie lib/main.dart pour wrapper l'app :
   void main() async {
     WidgetsFlutterBinding.ensureInitialized();

     await SentryFlutter.init(
       (options) {
         options.dsn = const String.fromEnvironment('SENTRY_DSN', defaultValue: '');
         options.tracesSampleRate = 0.2; // 20% des transactions
         options.environment = const String.fromEnvironment(
           'APP_ENV', defaultValue: 'production');
       },
       appRunner: () async {
         final favoritesService = await FavoritesService.create();
         final themeService = await ThemeService.create();
         runApp(MeteoGrimpeApp(...));
       },
     );
   }

3. Dans site_controller.dart, dans les catch génériques, remplacer debugPrint par :
   Sentry.captureException(e, stackTrace: stackTrace);

4. Note : si pas de DSN (développement), Sentry ne fait rien silencieusement.
   Passer le DSN via --dart-define=SENTRY_DSN=https://... au build.
```

---

### 4.2 Indicateur d'erreur par site 🟡

**Prompt :**
```
Dans lib/controllers/site_controller.dart, pour les sites dont le chargement a échoué,
au lieu d'un score vide silencieux, tracker l'erreur :

1. Ajoute un Set<String> _failedSites = {}; dans la classe.

2. Dans _fetchScore(), dans le catch ApiException :
   _scores[site.name] = _createEmptyScore();
   _failedSites.add(site.name);  // <- ajouter

3. Expose un getter : Set<String> get failedSites => Set.unmodifiable(_failedSites);

4. Dans lib/widgets/site_card.dart, si score.rating == 'unknown' (score vide),
   afficher une petite icône d'avertissement (Icons.wifi_off) avec tooltip
   "Impossible de charger les conditions météo" plutôt que rien.
```

---

## Phase 5 — Configuration stores

### 5.1 Android — Manifest et ProGuard 🟠

**Prompt :**
```
Vérifie et configure android/app/src/main/AndroidManifest.xml :

1. Assure-toi que la permission INTERNET est présente :
   <uses-permission android:name="android.permission.INTERNET"/>

2. Retire si présent : android:usesCleartextTraffic="true"
   (l'API est maintenant en HTTPS)

3. Crée android/app/proguard-rules.pro avec les règles de base Flutter :
   -keep class io.flutter.app.** { *; }
   -keep class io.flutter.plugin.** { *; }
   -keep class io.flutter.util.** { *; }
   -keep class io.flutter.view.** { *; }
   -keep class io.flutter.** { *; }
   -keep class io.flutter.plugins.** { *; }

4. Dans android/app/build.gradle, active ProGuard pour le release :
   buildTypes {
     release {
       minifyEnabled true
       shrinkResources true
       proguardFiles getDefaultProguardFile('proguard-android.txt'), 'proguard-rules.pro'
     }
   }
```

---

### 5.2 Icônes et splash screen 🟡

**Prompt :**
```
Ajoute les packages pour générer les icônes et le splash screen :

1. Dans pubspec.yaml, dev_dependencies :
   flutter_launcher_icons: ^0.14.0
   flutter_native_splash: ^2.4.0

2. Dans pubspec.yaml, ajoute la configuration :
   flutter_launcher_icons:
     android: true
     ios: true
     image_path: "assets/icon/app_icon.png"  # À créer : 1024x1024 PNG
     adaptive_icon_background: "#1A3A2A"      # Couleur theme forest
     adaptive_icon_foreground: "assets/icon/app_icon_foreground.png"

   flutter_native_splash:
     color: "#1A3A2A"
     image: assets/splash/splash_logo.png     # À créer

3. Crée les assets nécessaires dans assets/icon/ et assets/splash/.

4. Exécute :
   dart run flutter_launcher_icons
   dart run flutter_native_splash:create
```

---

### 5.3 Versioning sémantique 🟡

**Fichier :** `pubspec.yaml`

**Prompt :**
```
Dans pubspec.yaml, met en place un versioning clair :
  version: 1.0.0+1

Convention :
- Le numéro avant + est la version marketing (SemVer : MAJOR.MINOR.PATCH)
- Le numéro après + est le build number (incrémental, utilisé par les stores)

Pour automatiser via CI/CD (Fastlane, GitHub Actions) :
- Créer .github/workflows/release.yml ou fastlane/Fastfile
- Incrémenter automatiquement le build number à chaque commit sur main
- Générer le tag git correspondant

Dans l'immédiat, documenter la convention dans CHANGELOG.md.
```

---

## Phase 6 — Nice to have

### 6.1 Mode hors-ligne avec connectivity_plus 🟢

**Prompt :**
```
Ajoute le package connectivity_plus pour détecter la connectivité :

1. pubspec.yaml : connectivity_plus: ^6.0.0

2. Dans lib/controllers/site_controller.dart, injecte un StreamSubscription
   pour écouter les changements de connectivité.

3. Dans lib/main.dart ou un nouveau widget ConnectivityBanner, affiche
   un bandeau en haut de l'écran si isOffline == true :
   "Mode hors-ligne — données du cache (il y a X heures)"

4. Quand la connexion est restaurée, déclencher un refresh automatique si
   le cache a expiré.
```

---

### 6.2 Routing avec go_router pour deep links 🟢

**Prompt :**
```
Remplace la navigation impérative (Navigator.push) par go_router :

1. pubspec.yaml : go_router: ^14.0.0

2. Définis les routes dans lib/router.dart :
   - / : HomeScreen (liste des sites)
   - /site/:siteName : SiteDetailPage

3. Modifie lib/main.dart pour utiliser MaterialApp.router()

4. Dans _showSiteDetails(), remplacer Navigator.push par :
   context.go('/site/${Uri.encodeComponent(site.name)}');

5. Cela permet les deep links du type :
   meteogrimpe://site/Rocher%20de%20Buthiers
   et la restauration d'état après un kill de l'app.
```

---

### 6.3 Internationalisation (i18n) 🟢

**Prompt :**
```
Prépare la structure i18n sans modifier les textes existants :

1. Ajoute dans pubspec.yaml :
   dependencies:
     flutter_localizations:
       sdk: flutter

   flutter:
     generate: true

2. Crée lib/l10n/app_fr.arb avec tous les strings hardcodés actuels extraits :
   {
     "@@locale": "fr",
     "appTitle": "MétéoGrimpe",
     "myFavorites": "Mes Favoris",
     "sites": "Sites",
     ...
   }

3. Configure MaterialApp avec localizationsDelegates.

4. Note : étape non urgente pour une app uniquement francophone,
   mais facilitera une éventuelle expansion.
```

---

## Ordre d'exécution recommandé

```
Semaine 1 - Critique :
  ✅ 1.1 HTTP → HTTPS
  ✅ 1.2 Timeout HTTP
  ✅ 1.3 Fuite mémoire disposed
  ✅ 1.4 Données météo dans cache

Semaine 2 - Architecture & Tests :
  ✅ 2.2 Cache filteredSites
  ✅ 3.1 Tests ScoringEngine
  ✅ 3.2 Tests WeatherService

Semaine 3 - Observabilité & Stores :
  ✅ 2.1 Supprimer BuildContext du controller
  ✅ 4.1 Sentry crash reporting
  ✅ 5.1 Android Manifest / ProGuard
  ✅ 5.2 Icônes et splash screen

Semaine 4 - Finitions :
  ✅ 2.3 AppLifecycleObserver
  ✅ 3.3 Tests SiteController
  ✅ 4.2 Indicateur erreur par site
  ✅ 5.3 Versioning sémantique

Après publication :
  🔵 6.1 Mode hors-ligne
  🔵 6.2 go_router deep links
  🔵 6.3 i18n
```

---

## Checklist finale avant soumission store

- [ ] Tous les tests passent (`flutter test`)
- [ ] Pas de warnings linter (`flutter analyze`)
- [ ] Build release Android fonctionne (`flutter build apk --release`)
- [ ] Build release iOS fonctionne (`flutter build ios --release`)
- [ ] API HTTPS confirmée (vérifier dans Charles Proxy ou Wireshark)
- [ ] Crash reporting testé (forcer une exception en dev, vérifier dans Sentry)
- [ ] Politique de confidentialité rédigée et hébergée
- [ ] Screenshots et description store préparés
- [ ] Version bumped dans pubspec.yaml
- [ ] CHANGELOG.md à jour
