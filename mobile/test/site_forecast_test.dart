import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/services/weather.dart';

import 'support/fakes.dart';

/// Phrase avec des espaces ordinaires, plus simple à comparer.
String _plain(String text) => text.replaceAll('\u00a0', ' ');

void main() {
  SiteForecast forecast({
    Map<int, double> rain = const {},
    Set<int> storms = const {},
    double cape = 0,
    double rainRisk = 5,
    Site site = testSite,
    DateTime? now,
    DateTime? from,
  }) => SiteForecast(
    site: site,
    weather: testWeather(
      rain: rain,
      storms: storms,
      cape: cape,
      rainRisk: rainRisk,
      from: from,
    ),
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
    // le soleil se lève vers 6 h 50
    expect(f.days[1].upcoming.first.hour, 7);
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

  test('l’hiver, le créneau reste entre lever et coucher du soleil', () {
    // 29 décembre : le soleil se lève vers 8 h 20 et se couche vers 17 h
    final f = forecast(
      now: DateTime(2026, 12, 29, 9),
      from: DateTime(2026, 12, 29),
    );

    expect(f.days.first.window!.end.hour, lessThanOrEqualTo(17));
    expect(f.days.first.upcoming.last.hour, 16);
    expect(f.days[1].upcoming.first.hour, 8);
    expect(f.days[1].window!.start.hour, greaterThanOrEqualTo(8));
    expect(f.nextDay, 0);
  });

  test('l’hiver à 18 h : la journée est finie, place à demain', () {
    final f = forecast(
      now: DateTime(2026, 12, 29, 18),
      from: DateTime(2026, 12, 29),
    );

    expect(f.days.first.sentence, 'Journée terminée');
    expect(f.days.first.best, 0);
    expect(f.nextDay, 1);
  });

  test('un orage après le coucher du soleil ferme aussi l’après-midi', () {
    final f = forecast(
      now: DateTime(2026, 12, 29, 9),
      from: DateTime(2026, 12, 29),
      storms: {19},
    );

    expect(f.days.first.storm!.hour, 19);
    expect(f.days.first.window!.end.hour, lessThanOrEqualTo(13));
    expect(_plain(f.days.first.sentence), endsWith('orage vers 19 h'));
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

  test('mouillé le matin, averse le soir : la seconde est annoncée', () {
    final day = forecast(rain: {29: 2, 30: 2, 42: 6}).days[1];

    expect(_plain(day.sentence), startsWith('Mouillé jusqu’à'));
    expect(_plain(day.sentence), endsWith('pluie vers 18 h'));
  });

  test('risque de pluie élevé : la phrase le dit', () {
    final f = forecast(rainRisk: 60);

    expect(_plain(f.days[1].sentence), endsWith('risque de pluie 60 %'));
  });

  test('accès interdit : aucun créneau, la note des heures reste', () {
    const closed = Site(
      nom: 'Fermée',
      latitude: 47.13,
      longitude: 4.78,
      rockType: 'limestone',
      wallOrientations: ['sud'],
      wallAngle: 90,
      windExposure: 'moderate',
      department: '21',
      town: 'Dijon',
      climbingType: ['sportive'],
      closures: [Closure('12-01', '04-18')],
    );
    final f = forecast(site: closed);

    expect(f.days[0].sentence, 'Accès interdit');
    expect(f.days[0].window, isNull);
    expect(f.days[0].isGood, isFalse);
    expect(f.days[0].best, greaterThan(goodScore));
    expect(f.days[1].isGood, isTrue);
  });

  group('Orage', () {
    test('pressenti : annoncé même si la note reste bonne', () {
      final day = forecast(cape: 2500, rainRisk: 60).days[1];

      expect(_plain(day.sentence), contains('rage possible vers 6 h'));
    });

    test('le soir : seul le matin reste conseillé', () {
      final day = forecast(storms: {24 + 18}).days[1];

      expect(day.window!.end.hour, lessThanOrEqualTo(12));
      expect(_plain(day.sentence), endsWith('orage vers 18 h'));
    });

    test('pressenti à 17 h : aucun créneau autour ni le soir', () {
      final weather = testWeather();
      final f = SiteForecast(
        site: testSite,
        weather: WeatherData(
          hourly: [
            for (final h in weather.hourly)
              if (h.time == DateTime(2026, 4, 19, 17))
                HourlyWeather(
                  time: h.time,
                  temperature: h.temperature,
                  humidity: h.humidity,
                  precipitation: 0,
                  uvIndex: h.uvIndex,
                  precipitationProbability: 45,
                  windSpeed: h.windSpeed,
                  directRadiation: h.directRadiation,
                  cape: 1500,
                )
              else
                h,
          ],
        ),
        profile: ClimberProfile.intermediate,
        now: testNow,
      );

      expect(f.days[1].window!.end.hour, lessThanOrEqualTo(14));
      expect(_plain(f.days[1].sentence), contains('orage possible vers 17 h'));
    });

    test('en début d’après-midi : ferme toute la journée', () {
      final f = forecast(storms: {24 + 13});

      expect(f.days[0].best, greaterThan(goodScore));
      expect(f.days[1].best, 0);
      expect(f.days[1].window, isNull);
      expect(
        _plain(f.days[1].sentence),
        'Orage vers 13 h, journée déconseillée',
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
