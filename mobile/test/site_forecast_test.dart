import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/services/weather.dart';

import 'support/fakes.dart';

/// Phrase avec des espaces ordinaires, plus simple à comparer.
String _plain(String text) => text.replaceAll('\u00a0', ' ');

void main() {
  SiteForecast forecast({
    Map<int, double> rain = const {},
    Set<int> storms = const {},
    DateTime? now,
  }) => SiteForecast(
    site: testSite,
    weather: testWeather(rain: rain, storms: storms),
    profile: ClimberProfile.intermediate,
    now: now ?? testNow,
  );

  test('commence aujourd’hui et garde les heures passées à part', () {
    final f = forecast();

    expect(f.days, hasLength(16));
    expect(f.days.first.date, DateTime(2026, 4, 18));
    expect(f.hours.first.time, DateTime(2026, 4, 11));
    expect(f.days.first.hours, hasLength(24));
    expect(f.days.first.upcoming.first.hour, 10);
    expect(f.days[1].upcoming.first.hour, 6);
  });

  test('beau temps : un créneau idéal', () {
    final day = forecast().days.first;

    expect(day.isGood, isTrue);
    expect(_plain(day.sentence), startsWith('Idéal de '));
    expect(day.best, day.window!.ccs);
  });

  test('le créneau du jour ne déborde pas sur le lendemain', () {
    // le soir, il ne reste que la fin d'aujourd'hui
    final f = forecast(now: DateTime(2026, 4, 18, 19));
    final window = f.days.first.window!;

    expect(window.start.day, 18);
    expect(window.end.day, 18);
    expect(window.start.hour, greaterThanOrEqualTo(19));
  });

  test('après 21 h, la journée est terminée', () {
    final day = forecast(now: DateTime(2026, 4, 18, 22)).days.first;

    expect(day.sentence, 'Journée terminée');
    expect(day.best, 0);
    expect(day.window, isNull);
  });

  test('pluie du matin : mouillé, puis idéal', () {
    // demain, averse de 5 h à 8 h
    final day = forecast(rain: {29: 2, 30: 2, 31: 2}).days[1];

    expect(
      _plain(day.sentence),
      matches(r'^Mouillé jusqu’à \d+ h, idéal de \d+ h à \d+ h'),
    );
    expect(day.dryHours, inInclusiveRange(1, 13));
  });

  test('pluie en fin de journée : annoncée', () {
    final day = forecast(rain: {24 + 18: 3}).days[1];

    expect(_plain(day.sentence), endsWith('pluie vers 18 h'));
  });

  test('pluie toute la journée : rien à faire', () {
    final day = forecast(rain: {for (var h = 24; h < 48; h++) h: 2}).days[1];

    expect(day.sentence, 'Mouillé toute la journée');
    expect(day.best, lessThanOrEqualTo(2));
    expect(day.rainMm, 48);
    expect(day.dryHours, 0);
  });

  group('Orage', () {
    test('ferme toute la journée, même le matin', () {
      final f = forecast(storms: {24 + 18});

      expect(f.days[0].best, greaterThan(goodScore));
      expect(f.days[1].best, 0);
      expect(f.days[1].window, isNull);
      expect(
        _plain(f.days[1].sentence),
        'Orage vers 18 h, journée déconseillée',
      );
    });

    test('déjà passé aujourd’hui : la journée reste ouverte', () {
      final day = forecast(storms: {8}).days.first;

      expect(day.storm, isNull);
      expect(day.best, greaterThan(goodScore));
    });

    test('la nuit : ne ferme pas la journée', () {
      expect(forecast(storms: {24 + 2}).days[1].storm, isNull);
    });
  });

  test('passage à l’heure d’été : l’heure manquante a une voisine', () {
    final weather = testWeather();
    final f = SiteForecast(
      site: testSite,
      weather: WeatherData(
        temperature: 13,
        humidity: 55,
        precipitation24h: 0,
        currentPrecipitation: 0,
        uvIndex: 3,
        windSpeed: 9,
        directRadiation: 300,
        precipitationProbability: 5,
        tempMax: 16,
        tempMin: 9,
        daily: const [],
        hourly: [
          for (final h in weather.hourly)
            if (h.time.day != 19 || h.time.hour != 2) h,
        ],
      ),
      profile: ClimberProfile.intermediate,
      now: testNow,
    );

    expect(f.days[1].hours, hasLength(23));
    expect(f.days[1].at(2).hour, anyOf(1, 3));
  });
}
