import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ce que le grimpeur a trouvé sur place ; [note] est le milieu de la tranche
/// de notes que l'appli désigne du même mot.
enum Felt {
  poor('Médiocre', 2),
  fair('Acceptable', 5),
  good('Bon', 7),
  excellent('Excellent', 9);

  const Felt(this.label, this.note);

  final String label;
  final double note;
}

/// L'état du rocher vu sur place.
enum SeenRock {
  dry('Sec'),
  damp('Humide'),
  wet('Mouillé');

  const SeenRock(this.label);

  final String label;
}

/// Les avis du grimpeur face aux notes calculées, gardés sur le téléphone :
/// de quoi régler le calcul sur du vécu.
class FeedbackService extends ChangeNotifier {
  static const String _storageKey = 'condition_feedback';

  /// En dessous, un écart moyen ne veut rien dire.
  static const int _minForGap = 5;

  static const List<String> _columns = [
    'site',
    'heure',
    'ressenti',
    'rocher_vu',
    'note',
    'secheresse',
    'adherence',
    'confort',
    'stabilite',
    'rocher_calcule',
    'temp_rocher',
    'temp_air',
    'humidite',
    'vent',
    'eau_surface_mm',
    'eau_massif_mm',
    'angle',
    'exposition',
    'profil',
  ];

  List<Map<String, dynamic>> _entries = [];

  int get count => _entries.length;

  /// Écart moyen entre la note et le ressenti ; positif : l'appli est trop
  /// généreuse. Null tant qu'il y a trop peu d'avis.
  double? get meanGap {
    final gaps = [
      for (final entry in _entries)
        if ((entry['note'], Felt.values.asNameMap()[entry['ressenti']]) case (
          final num note,
          final Felt felt,
        ))
          note - felt.note,
    ];
    return gaps.length < _minForGap
        ? null
        : gaps.reduce((a, b) => a + b) / gaps.length;
  }

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    try {
      final stored = jsonDecode(preferences.getString(_storageKey) ?? '[]');
      _entries = [
        if (stored is List)
          for (final entry in stored)
            if (entry is Map<String, dynamic>) entry,
      ];
    } on FormatException {
      _entries = [];
    }
    notifyListeners();
  }

  /// Un second avis pour la même heure remplace le premier.
  Future<void> add(
    SiteForecast forecast,
    HourForecast hour, {
    required Felt felt,
    required SeenRock rock,
  }) async {
    final score = hour.score;
    final weather = hour.weather;
    final site = forecast.site;
    final time = hour.time.toIso8601String().substring(0, 16);
    double round(double value) => (value * 100).round() / 100;
    _entries = [
      for (final entry in _entries)
        if (entry['site'] != site.nom || entry['heure'] != time) entry,
      {
        'site': site.nom,
        'heure': time,
        'ressenti': felt.name,
        'rocher_vu': rock.name,
        'note': round(score.ccs),
        'secheresse': score.rdi,
        'adherence': score.fi,
        'confort': score.ci,
        'stabilite': score.si,
        'rocher_calcule': hour.isWet ? 'wet' : 'dry',
        'temp_rocher': round(score.rockTemperature),
        'temp_air': weather.temperature,
        'humidite': weather.humidity,
        'vent': weather.windSpeed,
        'eau_surface_mm': round(score.drying.waterMm),
        'eau_massif_mm': round(score.drying.saturationMm),
        'angle': site.wallAngle,
        'exposition': site.windExposure,
        'profil': score.profile.name,
      },
    ];
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_storageKey, jsonEncode(_entries));
  }

  /// Les avis en CSV, à coller dans un tableur ou un message.
  String toCsv() => [
    _columns.join(';'),
    for (final entry in _entries)
      [
        for (final column in _columns)
          '${entry[column] ?? ''}'.replaceAll(';', ','),
      ].join(';'),
  ].join('\n');
}
