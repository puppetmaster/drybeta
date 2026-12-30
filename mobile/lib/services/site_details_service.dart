import 'dart:convert';

import 'package:meteogrimpe_app/models/site.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Inclinaisons proposées. La valeur est l'angle avec le sol (90 : vertical).
enum WallShape {
  slab('Dalle', 70),
  vertical('Verticale', 90),
  overhang('Dévers', 115);

  const WallShape(this.label, this.angle);

  final String label;
  final double angle;

  static WallShape of(double angle) => angle < 82
      ? slab
      : angle <= 98
      ? vertical
      : overhang;
}

/// Exposition au vent ; [name] est la valeur des données des sites.
enum WindShelter {
  sheltered('Abritée'),
  moderate('Moyenne'),
  exposed('Exposée');

  const WindShelter(this.label);

  final String label;

  static WindShelter of(String exposure) =>
      values.asNameMap()[exposure] ?? moderate;
}

/// Ce que le grimpeur sait de la falaise.
typedef SiteDetails = ({WallShape shape, WindShelter wind});

/// Les descriptions données par le grimpeur, gardées sur le téléphone.
class SiteDetailsService {
  static const String _storageKey = 'site_details';

  final Map<String, SiteDetails> _bySite = {};

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    _bySite.clear();
    final Object? stored;
    try {
      stored = jsonDecode(preferences.getString(_storageKey) ?? '{}');
    } on FormatException {
      return;
    }
    if (stored is! Map<String, dynamic>) return;
    for (final MapEntry(key: name, :value) in stored.entries) {
      if (value is! Map<String, dynamic>) continue;
      final shape = WallShape.values.asNameMap()[value['shape']];
      final wind = WindShelter.values.asNameMap()[value['wind']];
      if (shape != null && wind != null) {
        _bySite[name] = (shape: shape, wind: wind);
      }
    }
  }

  Site apply(Site site) => switch (_bySite[site.nom]) {
    null => site,
    (:final shape, :final wind) => site.described(
      wallAngle: shape.angle,
      windExposure: wind.name,
    ),
  };

  Future<void> save(String siteName, SiteDetails details) async {
    _bySite[siteName] = details;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _storageKey,
      jsonEncode({
        for (final MapEntry(key: name, :value) in _bySite.entries)
          name: {'shape': value.shape.name, 'wind': value.wind.name},
      }),
    );
  }
}
