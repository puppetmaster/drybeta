import 'package:shared_preferences/shared_preferences.dart';

class FavoritesService {
  FavoritesService({SharedPreferences? preferences})
    : _preferences = preferences;

  static const String _storageKey = 'favorite_sites';

  final SharedPreferences? _preferences;
  Set<String> _favorites = <String>{};

  Future<Set<String>> loadFavorites() async {
    final preferences = _preferences ?? await SharedPreferences.getInstance();
    _favorites = preferences.getStringList(_storageKey)?.toSet() ?? <String>{};
    return Set<String>.from(_favorites);
  }

  Future<void> toggleFavorite(String siteName) async {
    final preferences = _preferences ?? await SharedPreferences.getInstance();

    if (_favorites.contains(siteName)) {
      _favorites.remove(siteName);
    } else {
      _favorites.add(siteName);
    }

    await preferences.setStringList(_storageKey, _favorites.toList()..sort());
  }

  bool isFavorite(String siteName) {
    return _favorites.contains(siteName);
  }
}
