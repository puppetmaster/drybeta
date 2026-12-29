import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/favorites_service.dart';
import 'package:meteogrimpe_app/services/place_search_service.dart';
import 'package:meteogrimpe_app/services/profile_service.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/weather.dart';

class SiteController extends ChangeNotifier with WidgetsBindingObserver {
  SiteController({
    FavoritesService? favoritesService,
    PlaceSearchService? placeSearchService,
    WeatherService? weatherService,
    ProfileService? profileService,
  }) : _favoritesService = favoritesService ?? FavoritesService(),
       _placeSearchService = placeSearchService ?? PlaceSearchService(),
       _weatherService = weatherService ?? WeatherService(),
       profileService = profileService ?? ProfileService() {
    WidgetsBinding.instance.addObserver(this);
    this.profileService.addListener(_recomputeScores);
  }

  final FavoritesService _favoritesService;
  final PlaceSearchService _placeSearchService;
  final WeatherService _weatherService;

  /// Le profil choisi ; en changer recalcule les notes sans recharger la météo.
  final ProfileService profileService;

  ScoringService get _scoringService =>
      ScoringService(profile: profileService.profile);

  static const Duration _weatherCacheTtl = Duration(minutes: 30);
  static const Duration _lifecycleRefreshCooldown = Duration(minutes: 15);

  List<Site> _sites = <Site>[];
  List<Site>? _filteredSitesCache;
  Set<String> _favorites = <String>{};
  final Map<String, WeatherData> _weatherBySite = <String, WeatherData>{};
  final Map<String, CCSResult> _scoreBySite = <String, CCSResult>{};
  final Map<String, DateTime> _weatherFetchTimeBySite = <String, DateTime>{};
  final Set<String> _loadingSites = <String>{};
  List<PlaceSearchResult> _placeSuggestions = <PlaceSearchResult>[];
  PlaceSearchResult? _selectedPlace;
  WeatherData? _selectedPlaceWeather;
  Site? _selectedPlaceNearestSite;
  CCSResult? _selectedPlaceScore;
  double? _selectedPlaceDistanceKm;

  bool _initialized = false;
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _isSearchingPlaces = false;
  bool _isLoadingPlaceWeather = false;
  bool _disposed = false;
  DateTime? _lastSync;
  String? _errorMessage;
  String? _placeErrorMessage;

  List<Site> get sites => List<Site>.unmodifiable(_sites);

  List<Site> get filteredSites =>
      _filteredSitesCache ??= _computeFilteredSites();

  bool get isLoading => _isLoading;

  bool get isRefreshing => _isRefreshing;

  bool get isInitialized => _initialized;

  bool get isSearchingPlaces => _isSearchingPlaces;

  bool get isLoadingPlaceWeather => _isLoadingPlaceWeather;

  DateTime? get lastSync => _lastSync;

  String? get errorMessage => _errorMessage;

  String? get placeErrorMessage => _placeErrorMessage;

  List<PlaceSearchResult> get placeSuggestions =>
      List<PlaceSearchResult>.unmodifiable(_placeSuggestions);

  PlaceSearchResult? get selectedPlace => _selectedPlace;

  WeatherData? get selectedPlaceWeather => _selectedPlaceWeather;

  Site? get selectedPlaceNearestSite => _selectedPlaceNearestSite;

  CCSResult? get selectedPlaceScore => _selectedPlaceScore;

  double? get selectedPlaceDistanceKm => _selectedPlaceDistanceKm;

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
      final loadedSites = await loadSitesFromAssets();
      _sites = loadedSites;
      _favorites = await _favoritesService.loadFavorites();
      await profileService.load();
      _invalidateFilteredSites();
      await fetchAllWeather(isRefresh: false);
      _initialized = true;
    } catch (_) {
      _errorMessage = 'Impossible de charger les sites.';
    } finally {
      _isLoading = false;
      _notifyListeners();
    }
  }

  Future<void> refresh() async {
    await fetchAllWeather(isRefresh: true, force: true);
    await refreshSelectedPlaceWeather();
  }

  Future<void> refreshSelectedPlaceWeather() async {
    final selectedPlace = _selectedPlace;
    if (selectedPlace == null) {
      return;
    }

    if (selectedPlace.name == 'Ma position') {
      await loadCurrentLocationWeather();
      return;
    }

    await _loadWeatherForPlace(selectedPlace);
  }

  Future<void> searchPlaces(String query) async {
    final trimmedQuery = query.trim();
    _placeErrorMessage = null;

    if (trimmedQuery.isEmpty) {
      _placeSuggestions = <PlaceSearchResult>[];
      _selectedPlace = null;
      _selectedPlaceWeather = null;
      _selectedPlaceNearestSite = null;
      _selectedPlaceScore = null;
      _selectedPlaceDistanceKm = null;
      _notifyListeners();
      return;
    }

    _isSearchingPlaces = true;
    _placeSuggestions = <PlaceSearchResult>[];
    _notifyListeners();

    try {
      final results = await _placeSearchService.search(trimmedQuery);
      _placeSuggestions = results;
      if (results.isEmpty) {
        _placeErrorMessage = 'Aucun lieu trouvé pour "$trimmedQuery".';
      }
    } on PlaceSearchException catch (error) {
      _placeSuggestions = <PlaceSearchResult>[];
      _placeErrorMessage = error.message;
    } catch (_) {
      _placeSuggestions = <PlaceSearchResult>[];
      _placeErrorMessage = 'La recherche de lieu a échoué.';
    } finally {
      _isSearchingPlaces = false;
      _notifyListeners();
    }
  }

  Future<void> loadSelectedPlaceWeather(PlaceSearchResult place) async {
    _selectedPlace = place;
    _placeSuggestions = <PlaceSearchResult>[];
    await _loadWeatherForPlace(place);
  }

  Future<void> loadCurrentLocationWeather() async {
    _placeErrorMessage = null;
    _isLoadingPlaceWeather = true;
    _notifyListeners();

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _placeErrorMessage = 'La localisation est désactivée sur l’appareil.';
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        _placeErrorMessage =
            'Autorise la localisation pour récupérer la météo.';
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        _placeErrorMessage =
            'La localisation est bloquée. Active-la dans les réglages.';
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      );

      final place = PlaceSearchResult(
        name: 'Ma position',
        latitude: position.latitude,
        longitude: position.longitude,
        admin1:
            '${position.latitude.toStringAsFixed(3)}, ${position.longitude.toStringAsFixed(3)}',
      );

      _selectedPlace = place;
      _placeSuggestions = <PlaceSearchResult>[];
      await _loadWeatherForPlace(place, notifyStart: false);
    } catch (_) {
      _placeErrorMessage = 'Impossible de récupérer la position actuelle.';
    } finally {
      _isLoadingPlaceWeather = false;
      _notifyListeners();
    }
  }

  void clearPlaceSearch() {
    _placeSuggestions = <PlaceSearchResult>[];
    _placeErrorMessage = null;
    _notifyListeners();
  }

  Future<void> fetchAllWeather({
    bool isRefresh = true,
    bool force = false,
  }) async {
    if (_sites.isEmpty) {
      return;
    }

    if (isRefresh) {
      _isRefreshing = true;
      _errorMessage = null;
      _notifyListeners();
    }

    try {
      final targetSites = _favoriteSites;
      for (int i = 0; i < targetSites.length; i++) {
        if (i > 0) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        await _fetchWeatherForSite(targetSites[i], force: force);
      }
      _lastSync = DateTime.now();
    } catch (_) {
      _errorMessage = 'La mise à jour météo a échoué.';
    } finally {
      _isRefreshing = false;
      _notifyListeners();
    }
  }

  Future<void> toggleFavorite(Site site) async {
    await _favoritesService.toggleFavorite(site.nom);
    if (_favorites.contains(site.nom)) {
      _favorites.remove(site.nom);
      _weatherBySite.remove(site.nom);
      _scoreBySite.remove(site.nom);
      _weatherFetchTimeBySite.remove(site.nom);
    } else {
      _favorites.add(site.nom);
      await _fetchWeatherForSite(site, force: true);
    }

    _invalidateFilteredSites();
    _notifyListeners();
  }

  bool isFavorite(String siteName) => _favorites.contains(siteName);

  bool isLoadingSite(String siteName) => _loadingSites.contains(siteName);

  WeatherData? weatherFor(String siteName) => _weatherBySite[siteName];

  CCSResult? scoreFor(String siteName) => _scoreBySite[siteName];

  String lastSyncLabel() {
    final sync = _lastSync;
    if (sync == null) {
      return 'Chargement des données';
    }

    final now = DateTime.now();
    final diff = now.difference(sync);
    if (diff.inMinutes < 1) {
      return 'Données à jour';
    }
    if (diff.inHours < 1) {
      return 'Synchronisé il y a ${diff.inMinutes} min';
    }
    return 'Synchronisé à ${_twoDigits(sync.hour)}:${_twoDigits(sync.minute)}';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_initialized || _isRefreshing) {
      return;
    }
    final lastSync = _lastSync;
    if (lastSync != null &&
        DateTime.now().difference(lastSync) < _lifecycleRefreshCooldown) {
      return;
    }
    unawaited(fetchAllWeather(isRefresh: true, force: false));
  }

  @override
  void dispose() {
    _disposed = true;
    profileService.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _fetchWeatherForSite(Site site, {bool force = false}) async {
    if (!force) {
      final lastFetch = _weatherFetchTimeBySite[site.nom];
      if (lastFetch != null &&
          DateTime.now().difference(lastFetch) < _weatherCacheTtl) {
        return;
      }
    }

    _loadingSites.add(site.nom);
    _notifyListeners();

    try {
      final weather = await _weatherService.fetchWeather(
        site.latitude,
        site.longitude,
      );
      final score = _scoringService.compute(weather, site, DateTime.now());
      _weatherBySite[site.nom] = weather;
      _scoreBySite[site.nom] = score;
      _weatherFetchTimeBySite[site.nom] = DateTime.now();
    } on WeatherFetchException catch (error) {
      _weatherBySite.remove(site.nom);
      _scoreBySite.remove(site.nom);
      _weatherFetchTimeBySite.remove(site.nom);
      _errorMessage = error.message;
    } finally {
      _loadingSites.remove(site.nom);
      _notifyListeners();
    }
  }

  Future<void> _loadWeatherForPlace(
    PlaceSearchResult place, {
    bool notifyStart = true,
  }) async {
    _placeErrorMessage = null;
    if (notifyStart) {
      _isLoadingPlaceWeather = true;
      _notifyListeners();
    }

    try {
      _selectedPlaceWeather = await _weatherService.fetchWeather(
        place.latitude,
        place.longitude,
      );
      _assignNearestSiteScore(place, _selectedPlaceWeather!);
    } on WeatherFetchException catch (error) {
      _selectedPlaceWeather = null;
      _selectedPlaceNearestSite = null;
      _selectedPlaceScore = null;
      _selectedPlaceDistanceKm = null;
      _placeErrorMessage = error.message;
    } catch (_) {
      _selectedPlaceWeather = null;
      _selectedPlaceNearestSite = null;
      _selectedPlaceScore = null;
      _selectedPlaceDistanceKm = null;
      _placeErrorMessage = 'Impossible de charger la météo pour ce lieu.';
    } finally {
      if (notifyStart) {
        _isLoadingPlaceWeather = false;
        _notifyListeners();
      }
    }
  }

  void _assignNearestSiteScore(PlaceSearchResult place, WeatherData weather) {
    if (_sites.isEmpty) {
      _selectedPlaceNearestSite = null;
      _selectedPlaceScore = null;
      _selectedPlaceDistanceKm = null;
      return;
    }

    Site? nearestSite;
    double? nearestDistanceMeters;

    for (final site in _sites) {
      final distanceMeters = Geolocator.distanceBetween(
        place.latitude,
        place.longitude,
        site.latitude,
        site.longitude,
      );

      if (nearestDistanceMeters == null ||
          distanceMeters < nearestDistanceMeters) {
        nearestDistanceMeters = distanceMeters;
        nearestSite = site;
      }
    }

    _selectedPlaceNearestSite = nearestSite;
    _selectedPlaceDistanceKm = nearestDistanceMeters == null
        ? null
        : nearestDistanceMeters / 1000;
    _selectedPlaceScore = nearestSite == null
        ? null
        : _scoringService.compute(weather, nearestSite, DateTime.now());
  }

  void _recomputeScores() {
    final now = DateTime.now();
    final scoring = _scoringService;
    for (final site in _sites) {
      final weather = _weatherBySite[site.nom];
      if (weather != null) {
        _scoreBySite[site.nom] = scoring.compute(weather, site, now);
      }
    }
    final place = _selectedPlace;
    final placeWeather = _selectedPlaceWeather;
    if (place != null && placeWeather != null) {
      _assignNearestSiteScore(place, placeWeather);
    }
    _invalidateFilteredSites();
    _notifyListeners();
  }

  List<Site> _computeFilteredSites() {
    final favorites =
        _sites.where((site) => _favorites.contains(site.nom)).toList()
          ..sort((a, b) {
            final scoreA = _scoreBySite[a.nom]?.ccs ?? -1;
            final scoreB = _scoreBySite[b.nom]?.ccs ?? -1;
            return scoreB.compareTo(scoreA);
          });
    return favorites;
  }

  List<Site> get _favoriteSites =>
      _sites.where((site) => _favorites.contains(site.nom)).toList();

  void _invalidateFilteredSites() {
    _filteredSitesCache = null;
  }

  void _notifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  String _twoDigits(int value) => value.toString().padLeft(2, '0');
}

Future<List<Site>> loadSitesFromAssets() => loadSites();
