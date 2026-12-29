import 'package:flutter/foundation.dart';
import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Profil choisi, gardé d'un lancement à l'autre.
class ProfileService extends ChangeNotifier {
  static const String _storageKey = 'climber_profile';

  ClimberProfile _profile = ClimberProfile.intermediate;

  ClimberProfile get profile => _profile;

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    final name = preferences.getString(_storageKey);
    _profile =
        ClimberProfile.values.asNameMap()[name] ?? ClimberProfile.intermediate;
    notifyListeners();
  }

  Future<void> setProfile(ClimberProfile profile) async {
    if (_profile == profile) return;
    _profile = profile;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_storageKey, profile.name);
  }
}
