import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/favorites_service.dart';
import 'package:meteogrimpe_app/services/location_service.dart';
import 'package:meteogrimpe_app/services/place_search_service.dart';
import 'package:meteogrimpe_app/services/profile_service.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/utils/site_time.dart';

/// Un site et sa distance au lieu choisi.
typedef NearbySite = ({Site site, double distanceKm});

class SiteController extends ChangeNotifier with WidgetsBindingObserver {
  SiteController({
    FavoritesService? favoritesService,
    PlaceSearchService? placeSearchService,
    WeatherService? weatherService,
    ProfileService? profileService,
    LocationService? locationService,
    DateTime Function()? now,
  }) : _favoritesService = favoritesService ?? FavoritesService(),
       _placeSearchService = placeSearchService ?? PlaceSearchService(),
       _weatherService = weatherService ?? WeatherService(),
       _locationService = locationService ?? LocationService(),
       _now = now ?? siteNow,
       profileService = profileService ?? ProfileService() {
    WidgetsBinding.instance.addObserver(this);
    this.profileService.addListener(_notifyListeners);
  }

  final FavoritesService _favoritesService;
  final PlaceSearchService _placeSearchService;
  final WeatherService _weatherService;
  final LocationService _locationService;
  final DateTime Function() _now;

  /// Le profil choisi ; en changer recalcule les notes sans recharger la météo.
  final ProfileService profileService;

  static const Duration _weatherCacheTtl = Duration(minutes: 30);
  static const Duration _lifecycleRefreshCooldown = Duration(minutes: 15);
  static const Duration _pauseBetweenRequests = Duration(milliseconds: 300);

  /// Sites proches dont la météo est chargée d'office : Open-Meteo limite le
  /// nombre de requêtes.
  static const int _nearbyWithWeather = 5;

  List<Site> _sites = <Site>[];
  Set<String> _favorites = <String>{};
  final Map<String, WeatherData> _weatherBySite = <String, WeatherData>{};
  final Map<String, SiteForecast> _forecastBySite = <String, SiteForecast>{};
  final Map<String, DateTime> _weatherFetchTimeBySite = <String, DateTime>{};
  final Map<String, String> _errorBySite = <String, String>{};
  final Map<String, Future<void>> _requests = <String, Future<void>>{};

  List<PlaceSearchResult> _placeSuggestions = <PlaceSearchResult>[];
  PlaceSearchResult? _place;
  List<NearbySite> _nearbySites = <NearbySite>[];

  bool _initialized = false;
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _isSearchingPlaces = false;
  bool _isLocating = false;
  bool _disposed = false;
  DateTime? _lastSync;
  String? _errorMessage;
  String? _placeErrorMessage;

  /// Tous les sites, par ordre alphabétique.
  List<Site> get sites => List<Site>.unmodifiable(_sites);

  bool get hasFavorites => _favorites.isNotEmpty;

  bool get isLoading => _isLoading;

  bool get isInitialized => _initialized;

  bool get isSearchingPlaces => _isSearchingPlaces;

  bool get isLocating => _isLocating;

  /// L'heure qu'il est aux sites.
  DateTime get now => _now();

  /// Ce qui a empêché de charger les sites, ou la météo d'un favori.
  String? get errorMessage =>
      _errorMessage ??
      _errorBySite.entries
          .where((e) => _favorites.contains(e.key))
          .firstOrNull
          ?.value;

  String? get placeErrorMessage => _placeErrorMessage;

  List<PlaceSearchResult> get placeSuggestions =>
      List<PlaceSearchResult>.unmodifiable(_placeSuggestions);

  /// Lieu autour duquel on cherche ; null si aucun n'est choisi.
  PlaceSearchResult? get place => _place;

  /// Tous les sites, du plus proche au plus loin de [place].
  List<NearbySite> get nearbySites =>
      List<NearbySite>.unmodifiable(_nearbySites);

  bool isFavorite(String siteName) => _favorites.contains(siteName);

  bool isLoadingSite(String siteName) => _requests.containsKey(siteName);

  String? errorFor(String siteName) => _errorBySite[siteName];

  /// Prévision notée du site ; null tant que sa météo n'est pas chargée.
  SiteForecast? forecastFor(Site site) {
    final weather = _weatherBySite[site.nom];
    if (weather == null || weather.hourly.isEmpty) return null;

    final now = _now();
    final hour = DateTime(now.year, now.month, now.day, now.hour);
    final cached = _forecastBySite[site.nom];
    if (cached != null &&
        identical(cached.weather, weather) &&
        cached.profile == profileService.profile &&
        cached.now == hour) {
      return cached;
    }
    final forecast = SiteForecast(
      site: site,
      weather: weather,
      profile: profileService.profile,
      now: now,
    );
    // une météo trop vieille n'a plus d'heure à montrer
    if (forecast.days.isEmpty) return null;
    return _forecastBySite[site.nom] = forecast;
  }

  /// Favoris, du meilleur au moins bon le jour [day] (0 : aujourd'hui). À note
  /// égale, le créneau le plus long d'abord.
  List<Site> rankedFavorites(int day) {
    (double, int) rank(Site site) {
      final forecast = forecastFor(site)?.days.elementAtOrNull(day);
      final window = forecast?.window;
      return (
        forecast?.best ?? -1,
        window == null ? 0 : window.end.difference(window.start).inHours,
      );
    }

    final ranks = {for (final site in _favoriteSites) site: rank(site)};
    return ranks.keys.toList()..sort((a, b) {
      final (scoreA, hoursA) = ranks[a]!;
      final (scoreB, hoursB) = ranks[b]!;
      // au dixième, comme à l'écran
      final byScore = (scoreB * 10).round().compareTo((scoreA * 10).round());
      return byScore != 0 ? byScore : hoursB.compareTo(hoursA);
    });
  }

  Future<void> initialize() async {
    if (_initialized || _isLoading) {
      return;
    }
    await loadSites();
  }

  Future<void> loadSites() async {
    _isLoading = true;
    _errorMessage = null;
    _notifyListeners();

    try {
      _sites = await loadSitesFromAssets()
        ..sort((a, b) => a.nom.compareTo(b.nom));
      _favorites = await _favoritesService.loadFavorites();
      await profileService.load();
      await _fetchFavorites();
      _initialized = true;
    } catch (_) {
      _errorMessage = 'Impossible de charger les sites.';
    } finally {
      _isLoading = false;
      _notifyListeners();
    }
  }

  /// Recharge la météo des favoris.
  Future<void> refresh() =>
      _initialized ? _refreshFavorites(force: true) : initialize();

  Future<void> _refreshFavorites({required bool force}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    try {
      await _fetchFavorites(force: force);
    } finally {
      _isRefreshing = false;
      _notifyListeners();
    }
  }

  Future<void> _fetchFavorites({bool force = false}) async {
    await _fetchInTurn(_favoriteSites, force: force);
    _lastSync = DateTime.now();
  }

  Future<void> _fetchInTurn(List<Site> sites, {bool force = false}) async {
    for (var i = 0; i < sites.length; i++) {
      if (i > 0) await Future<void>.delayed(_pauseBetweenRequests);
      if (_disposed) return;
      await loadWeather(sites[i], force: force);
    }
  }

  /// Charge la météo de [site] si elle manque ou date de plus de 30 minutes.
  Future<void> loadWeather(Site site, {bool force = false}) {
    final lastFetch = _weatherFetchTimeBySite[site.nom];
    if (!force &&
        lastFetch != null &&
        DateTime.now().difference(lastFetch) < _weatherCacheTtl) {
      return Future<void>.value();
    }
    return _requests[site.nom] ??= _fetchWeather(site);
  }

  Future<void> _fetchWeather(Site site) async {
    // laisse l'appelant enregistrer la requête avant de prévenir l'écran
    await Future<void>.value();
    _notifyListeners();
    try {
      _weatherBySite[site.nom] = await _weatherService.fetchWeather(
        site.latitude,
        site.longitude,
      );
      _weatherFetchTimeBySite[site.nom] = DateTime.now();
      _errorBySite.remove(site.nom);
    } on WeatherFetchException catch (error) {
      _weatherBySite.remove(site.nom);
      _forecastBySite.remove(site.nom);
      _weatherFetchTimeBySite.remove(site.nom);
      _errorBySite[site.nom] = error.message;
    } finally {
      _requests.remove(site.nom);
      _notifyListeners();
    }
  }

  Future<void> toggleFavorite(Site site) async {
    if (!_favorites.remove(site.nom)) _favorites.add(site.nom);
    _notifyListeners();
    await _favoritesService.toggleFavorite(site.nom);
    if (isFavorite(site.nom)) await loadWeather(site);
  }

  Future<void> searchPlaces(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return;

    _placeErrorMessage = null;
    _isSearchingPlaces = true;
    _placeSuggestions = <PlaceSearchResult>[];
    _notifyListeners();

    try {
      _placeSuggestions = await _placeSearchService.search(trimmedQuery);
      if (_placeSuggestions.isEmpty) {
        _placeErrorMessage = 'Aucun lieu trouvé pour « $trimmedQuery ».';
      }
    } on PlaceSearchException catch (error) {
      _placeErrorMessage = error.message;
    } catch (_) {
      _placeErrorMessage = 'La recherche de lieu a échoué.';
    } finally {
      _isSearchingPlaces = false;
      _notifyListeners();
    }
  }

  /// Range les sites autour de [place] et charge la météo des plus proches.
  Future<void> selectPlace(PlaceSearchResult place) async {
    const distance = Distance(calculator: Haversine());
    final center = LatLng(place.latitude, place.longitude);
    _place = place;
    _placeSuggestions = <PlaceSearchResult>[];
    _placeErrorMessage = null;
    _nearbySites = [
      for (final site in _sites)
        (
          site: site,
          distanceKm:
              distance.distance(center, LatLng(site.latitude, site.longitude)) /
              1000,
        ),
    ]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    _notifyListeners();

    await _fetchInTurn([
      for (final nearby in _nearbySites.take(_nearbyWithWeather)) nearby.site,
    ]);
  }

  /// Cherche autour de la position du téléphone.
  Future<void> locate() async {
    _placeErrorMessage = null;
    _isLocating = true;
    _notifyListeners();

    PlaceSearchResult? here;
    try {
      final position = await _locationService.currentPosition();
      here = PlaceSearchResult(
        name: 'moi',
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } on LocationException catch (e) {
      _placeErrorMessage = e.message;
    } catch (_) {
      _placeErrorMessage = 'Impossible de récupérer la position actuelle.';
    } finally {
      _isLocating = false;
      _notifyListeners();
    }
    if (here != null) await selectPlace(here);
  }

  void clearPlace() {
    _place = null;
    _nearbySites = <NearbySite>[];
    _placeSuggestions = <PlaceSearchResult>[];
    _placeErrorMessage = null;
    _notifyListeners();
  }

  String lastSyncLabel() {
    final sync = _lastSync;
    if (sync == null) {
      return 'Chargement de la météo';
    }

    final diff = DateTime.now().difference(sync);
    if (diff.inMinutes < 1) {
      return 'Météo à jour';
    }
    if (diff.inHours < 1) {
      return 'Météo chargée il y a ${diff.inMinutes} min';
    }
    return 'Météo chargée à ${sync.hour} h ${_twoDigits(sync.minute)}';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_initialized || _isRefreshing) {
      return;
    }
    // l'heure a pu changer : les écrans se recalculent
    _notifyListeners();
    final lastSync = _lastSync;
    if (lastSync != null &&
        DateTime.now().difference(lastSync) < _lifecycleRefreshCooldown) {
      return;
    }
    unawaited(_refreshFavorites(force: false));
  }

  @override
  void dispose() {
    _disposed = true;
    profileService.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  List<Site> get _favoriteSites =>
      _sites.where((site) => _favorites.contains(site.nom)).toList();

  void _notifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  String _twoDigits(int value) => value.toString().padLeft(2, '0');
}

Future<List<Site>> loadSitesFromAssets() => loadSites();
