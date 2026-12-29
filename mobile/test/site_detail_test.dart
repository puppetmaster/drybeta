import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/screens/site_detail.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/weather.dart';

/// La police de test a des lettres carrées, bien plus larges : avec Roboto, un
/// débordement signalé est un vrai débordement.
Future<void> _loadRoboto() async {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
    final bytes = File('$fonts/Roboto-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

void main() {
  setUpAll(_loadRoboto);

  testWidgets('la fiche montre séchage, créneau, profil et conseil', (
    tester,
  ) async {
    // petit téléphone : rien ne doit déborder
    tester.view.physicalSize = const Size(360, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime(2026, 4, 15, 10);
    const site = Site(
      nom: 'Falaise type',
      latitude: 47.13,
      longitude: 4.78,
      rockType: 'limestone',
      wallOrientations: ['sud', 'ouest'],
      wallAngle: 90,
      windExposure: 'moderate',
      department: '21',
      town: 'Dijon',
      climbingType: ['sportive'],
    );
    final weather = WeatherData(
      temperature: 13,
      humidity: 55,
      precipitation24h: 8,
      currentPrecipitation: 0,
      uvIndex: 3,
      windSpeed: 8,
      directRadiation: 200,
      precipitationProbability: 5,
      tempMax: 17,
      tempMin: 7,
      daily: const [],
      hourly: [
        for (var h = -48; h < 72; h++)
          HourlyWeather(
            time: DateTime(2026, 4, 15, 10 + h),
            temperature: 13,
            humidity: 55,
            precipitation: h == -1 ? 12 : 0,
            uvIndex: 3,
            precipitationProbability: 5,
            windSpeed: 8,
            directRadiation: 100,
          ),
      ],
    );
    final score = ScoringService(
      profile: ClimberProfile.multipitch,
    ).compute(weather, site, now);

    await tester.pumpWidget(
      MaterialApp(
        home: SiteDetailScreen(site: site, score: score, weather: weather),
      ),
    );

    expect(find.textContaining('sec vers'), findsWidgets);
    expect(find.text('Meilleur créneau'), findsOneWidget);
    expect(find.text('Printemps · Grande voie'), findsOneWidget);
    expect(find.text('Attends que le rocher sèche.'), findsOneWidget);

    await tester.ensureVisible(find.text('Détail du calcul'));
    await tester.tap(find.text('Détail du calcul'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Eau à la surface', findRichText: true), findsOneWidget);
  });
}
