import 'dart:convert';
import 'package:flutter/services.dart';

/// Fermeture qui revient chaque année, bornes comprises : « 12-01 » à
/// « 07-15 » passe par le jour de l'an.
class Closure {
  const Closure(this.from, this.to);

  /// Mois et jour, « MM-JJ ».
  final String from;
  final String to;

  bool contains(DateTime date) {
    String two(int n) => n.toString().padLeft(2, '0');
    final day = '${two(date.month)}-${two(date.day)}';
    final isAfterStart = day.compareTo(from) >= 0;
    final isBeforeEnd = day.compareTo(to) <= 0;
    return from.compareTo(to) <= 0
        ? isAfterStart && isBeforeEnd
        : isAfterStart || isBeforeEnd;
  }
}

class Site {
  final String nom;
  final double latitude;
  final double longitude;
  final String rockType;
  final List<String> wallOrientations;
  final double wallAngle;
  final String windExposure;
  final String department;
  final String town;
  final int? minHeight;
  final int? maxHeight;
  final int? numberOfRoutes;
  final String? minGrade;
  final String? maxGrade;
  final List<String> climbingType;

  /// Restriction d'accès, à montrer sur la fiche ; null : aucune connue.
  final String? accessNote;

  /// Fermetures annuelles du site entier.
  final List<Closure> closures;

  /// Part des voies par orientation ; null : inconnue.
  final Map<String, double>? sectorDistribution;

  const Site({
    required this.nom,
    required this.latitude,
    required this.longitude,
    required this.rockType,
    required this.wallOrientations,
    required this.wallAngle,
    required this.windExposure,
    required this.department,
    required this.town,
    this.minHeight,
    this.maxHeight,
    this.numberOfRoutes,
    this.minGrade,
    this.maxGrade,
    required this.climbingType,
    this.accessNote,
    this.closures = const [],
    this.sectorDistribution,
  });

  factory Site.fromJson(Map<String, dynamic> json) {
    return Site(
      nom: json['nom'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      rockType: json['rock_type'] as String,
      wallOrientations: List<String>.from(json['wall_orientations'] as List),
      wallAngle: (json['wall_angle'] as num).toDouble(),
      windExposure: json['wind_exposure'] as String,
      department: json['department'] as String? ?? '',
      town: json['town'] as String,
      minHeight: json['min_height'] as int?,
      maxHeight: json['max_height'] as int?,
      numberOfRoutes: json['number_of_routes'] as int?,
      minGrade: json['min_grade'] as String?,
      maxGrade: json['max_grade'] as String?,
      climbingType: List<String>.from(json['climbing_type'] as List),
      accessNote: json['access_note'] as String?,
      closures: [
        for (final dates in json['closures'] as List? ?? const [])
          Closure(dates[0] as String, dates[1] as String),
      ],
      sectorDistribution: (json['sector_distribution'] as Map<String, dynamic>?)
          ?.map((key, value) => MapEntry(key, (value as num).toDouble())),
    );
  }

  /// Le même site, tel que le grimpeur le décrit.
  Site described({required double wallAngle, required String windExposure}) =>
      Site(
        nom: nom,
        latitude: latitude,
        longitude: longitude,
        rockType: rockType,
        wallOrientations: wallOrientations,
        wallAngle: wallAngle,
        windExposure: windExposure,
        department: department,
        town: town,
        minHeight: minHeight,
        maxHeight: maxHeight,
        numberOfRoutes: numberOfRoutes,
        minGrade: minGrade,
        maxGrade: maxGrade,
        climbingType: climbingType,
        accessNote: accessNote,
        closures: closures,
        sectorDistribution: sectorDistribution,
      );

  bool isClosedOn(DateTime date) => closures.any((c) => c.contains(date));

  /// Azimut → part des voies (total 1). Sans [sectorDistribution], les
  /// orientations se partagent les voies à égalité.
  Map<double, double> get sectors {
    final known = sectorDistribution?.entries.where((e) => e.value > 0);
    final shares = known != null && known.isNotEmpty
        ? Map<String, double>.fromEntries(known)
        : <String, double>{
            for (final o
                in wallOrientations.isEmpty ? const ['sud'] : wallOrientations)
              o: 1,
          };
    final total = shares.values.fold<double>(0, (sum, v) => sum + v);
    final result = <double, double>{};
    shares.forEach((orientation, share) {
      result.update(
        _orientationToAzimuth(orientation),
        (value) => value + share / total,
        ifAbsent: () => share / total,
      );
    });
    return result;
  }

  static const Map<String, double> azimuths = {
    'nord': 0.0,
    'nord-est': 45.0,
    'est': 90.0,
    'sud-est': 135.0,
    'sud': 180.0,
    'sud-ouest': 225.0,
    'ouest': 270.0,
    'nord-ouest': 315.0,
  };

  static double _orientationToAzimuth(String orientation) =>
      azimuths[orientation.toLowerCase()] ?? 180.0;
}

Future<List<Site>> loadSites() async {
  final raw = await rootBundle.loadString('assets/sites_bfc.json');
  final data = jsonDecode(raw) as Map<String, dynamic>;
  final list = data['sites'] as List<dynamic>;
  return list.map((e) => Site.fromJson(e as Map<String, dynamic>)).toList();
}
