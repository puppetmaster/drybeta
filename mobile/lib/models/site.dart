import 'dart:convert';
import 'package:flutter/services.dart';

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
  final String? remarks;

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
    this.remarks,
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
      remarks: json['remarks'] as String?,
    );
  }

  // Azimut moyen de la première orientation (pour les calculs CCS)
  double get primaryAzimuth => _orientationToAzimuth(
        wallOrientations.isNotEmpty ? wallOrientations.first : 'sud',
      );

  static double _orientationToAzimuth(String orientation) {
    const map = {
      'nord': 0.0,
      'nord-est': 45.0,
      'est': 90.0,
      'sud-est': 135.0,
      'sud': 180.0,
      'sud-ouest': 225.0,
      'ouest': 270.0,
      'nord-ouest': 315.0,
    };
    return map[orientation.toLowerCase()] ?? 180.0;
  }
}

Future<List<Site>> loadSites() async {
  final raw = await rootBundle.loadString('assets/sites_bfc.json');
  final data = jsonDecode(raw) as Map<String, dynamic>;
  final list = data['sites'] as List<dynamic>;
  return list.map((e) => Site.fromJson(e as Map<String, dynamic>)).toList();
}
