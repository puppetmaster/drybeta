import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Les thèmes de l'appli. [name] est ce qui est enregistré sur le téléphone.
enum AppTheme {
  system('Système'),
  light('Clair'),
  dark('Sombre'),
  topo('Topo 1955', 'Deux encres sur papier, falaise dessinée à la plume');

  const AppTheme(this.label, [this.description]);

  final String label;
  final String? description;
}

class ThemeService extends ChangeNotifier {
  ThemeService({SharedPreferences? preferences}) : _preferences = preferences;

  static const String _storageKey = 'theme_mode';

  final SharedPreferences? _preferences;
  AppTheme _theme = AppTheme.system;

  AppTheme get theme => _theme;

  Future<void> load() async {
    final preferences = _preferences ?? await SharedPreferences.getInstance();
    _theme =
        AppTheme.values.asNameMap()[preferences.getString(_storageKey)] ??
        AppTheme.system;
    notifyListeners();
  }

  Future<void> setTheme(AppTheme theme) async {
    if (_theme == theme) return;
    _theme = theme;
    notifyListeners();

    final preferences = _preferences ?? await SharedPreferences.getInstance();
    await preferences.setString(_storageKey, theme.name);
  }
}
