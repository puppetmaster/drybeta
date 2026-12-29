import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/scoring/ci_calculator.dart';
import 'package:meteogrimpe_app/services/scoring/geometry_score.dart';
import 'package:meteogrimpe_app/services/scoring/scoring_weights.dart';
import 'package:meteogrimpe_app/services/scoring/season_service.dart';
import 'package:meteogrimpe_app/services/scoring/si_calculator.dart';
import 'package:meteogrimpe_app/services/weather.dart';

void main() {
  final limestone = _site();
  CCSResult score(
    WeatherData w, {
    Site? site,
    ClimberProfile profile = ClimberProfile.intermediate,
    DateTime? at,
  }) => ScoringService(
    profile: profile,
  ).compute(w, site ?? limestone, at ?? _noon);

  group('Séchage', () {
    test('sans pluie : sec', () {
      final result = score(_day());

      expect(result.rdi, 10);
      expect(result.drying.isWet, isFalse);
    });

    test('forte pluie récente : note basse', () {
      final result = score(
        _day(rain: {1: 20, 3: 20}, humidity: 80),
        site: _site(orientations: ['nord']),
      );

      expect(result.rdi, inInclusiveRange(0, 2));
    });

    test('le temps écoulé depuis la pluie compte', () {
      expect(score(_day(rain: {1: 8})).rdi, lessThan(8));
      expect(score(_day(rain: {23: 8})).rdi, 10);
    });

    test('sans soleil le rocher sèche plus lentement', () {
      final slow = score(_day(rain: {2: 8}, directRadiation: 0));
      final fast = score(_day(rain: {2: 8}, directRadiation: 300));

      expect(
        slow.drying.hoursToDry!,
        greaterThan(1.5 * fast.drying.hoursToDry!),
      );
    });

    test('roche, orientation et inclinaison changent le séchage', () {
      final day = _day(rain: {3: 12}, temperature: 5, humidity: 80);
      double wait(Site site) => score(day, site: site).drying.hoursToDry!;

      expect(
        wait(_site(orientations: ['nord'])),
        greaterThan(1.8 * wait(_site(orientations: ['sud']))),
      );
      expect(
        wait(_site(rockType: 'sandstone')),
        greaterThan(wait(_site(rockType: 'granite'))),
      );
      expect(
        wait(_site(wallAngle: 60)),
        greaterThan(wait(_site(wallAngle: 120))),
      );
    });

    test('après trois jours de pluie, le granit attend plus de 48 h', () {
      final result = score(
        _day(rain: {for (var h = 1; h <= 72; h++) h: 0.8}, hoursAhead: 240),
        site: _site(rockType: 'granite'),
      );

      expect(result.drying.hoursToDry, greaterThan(48));
      expect(result.ccs, lessThanOrEqualTo(2));
    });

    test('une averse violente ruisselle : pas de suintements ensuite', () {
      expect(score(_day(rain: {30: 40})).drying.isWet, isFalse);
    });

    test('suintements : surface sèche, massif gorgé d’eau', () {
      final result = score(
        _day(rain: {for (var h = 24; h <= 96; h++) h: 1}),
        site: _site(rockType: 'granite'),
      );

      expect(result.drying.isSeeping, isTrue);
      expect(result.advice, contains('suintements'));
    });

    test('pas d’heure de séchage si la pluie dure jusqu’au bout', () {
      final result = score(_day(rain: {for (var h = -47; h <= 0; h++) h: 5}));

      expect(result.drying.dryAt, isNull);
      expect(result.rdi, 0);
    });
  });

  group('Adhérence', () {
    test('conditions idéales', () {
      expect(score(_day(humidity: 45)).fi, greaterThan(9));
    });

    test('humidité à 95 % : friction écrasée', () {
      expect(score(_day(humidity: 95)).fi, lessThan(2));
    });

    test('pluie : 0,5', () {
      expect(score(_day(rain: {0: 1})).fi, 0.5);
    });

    test('à conditions égales, le granit accroche mieux que le grès', () {
      final day = _day(humidity: 60);

      expect(
        score(day, site: _site(rockType: 'granite')).fi,
        greaterThan(score(day, site: _site(rockType: 'sandstone')).fi),
      );
    });

    test(
      'rocher à l’ombre jamais plus chaud que l’air, au soleil +10 au plus',
      () {
        final day = _day(
          temperature: 20,
          directRadiation: 900,
          noon: DateTime(2026, 6, 21, 13),
        );
        final at = DateTime(2026, 6, 21, 13);

        final shade = score(
          day,
          site: _site(orientations: ['nord']),
          at: at,
        );
        final sun = score(
          day,
          site: _site(orientations: ['sud']),
          at: at,
        );

        expect(shade.rockTemperature, inInclusiveRange(17, 20));
        expect(sun.rockTemperature, inInclusiveRange(21, 30));
      },
    );

    test('air humide seul : pas de condensation', () {
      expect(
        score(_day(temperature: 6, humidity: 84)).hasCondensation,
        isFalse,
      );
    });

    test('redoux humide sur un rocher froid : condensation, −70 %', () {
      final warmUp = score(
        _day(
          temperature: 10,
          humidity: 80,
          temperatureBefore: 0,
          directRadiation: 0,
        ),
      );

      expect(warmUp.hasCondensation, isTrue);
      expect(warmUp.fi, lessThan(2));
      expect(warmUp.advice, contains('Prises humides'));
    });
  });

  group('Confort', () {
    test('le ressenti du service météo sert quand il existe', () {
      expect(score(_day(felt: 2)).feltTemperature, 2);
      expect(
        score(_day(temperature: 2, windSpeed: 30)).feltTemperature,
        lessThan(0),
      );
    });

    test('le débutant est plus sensible au froid que le confirmé', () {
      final spring = const SeasonService().adjustmentFor(_noon);

      expect(
        thermalScore(6, ClimberProfile.beginner, spring),
        lessThan(thermalScore(6, ClimberProfile.advanced, spring)),
      );
      expect(
        thermalScore(28, ClimberProfile.beginner, spring),
        lessThan(thermalScore(28, ClimberProfile.advanced, spring)),
      );
    });

    test('un vent de face gêne plus qu’un vent dans le dos de la paroi', () {
      final facing = score(_day(windSpeed: 40, windDirection: 90));
      final sheltered = score(_day(windSpeed: 40, windDirection: 270));

      expect(facing.comfort.wind, lessThan(sheltered.comfort.wind));
    });

    test('vent très fort', () {
      expect(score(_day(windSpeed: 80)).comfort.wind, 0);
    });

    test('les nuages réduisent les heures de soleil', () {
      expect(
        score(_day(cloudCover: 80)).sunHours,
        closeTo(score(_day()).sunHours * 0.2, 0.01),
      );
    });
  });

  group('Stabilité', () {
    test('la pluie proche pèse plus que la pluie lointaine', () {
      double si(int hour) => score(_day(probabilities: {hour: 90})).si;

      expect(si(3), lessThan(si(9)));
      expect(si(9), lessThan(si(20)));
      expect(si(20), lessThan(10));
    });

    test('tendance', () {
      final worse = score(
        _day(probabilities: {for (var h = 6; h < 12; h++) h: 80}),
      );
      final better = score(
        _day(probabilities: {for (var h = 0; h < 6; h++) h: 80}),
      );

      expect(worse.stability.trend, WeatherTrend.degrading);
      expect(better.stability.trend, WeatherTrend.improving);
      expect(better.stability.confidence, 1);
      expect(score(_day()).stability.trend, WeatherTrend.stable);
    });

    test('air très instable et pluie probable : orage pressenti', () {
      final result = score(_day(cape: 1500, probabilities: {8: 50}));

      expect(result.stability.stormAt, _noon.add(const Duration(hours: 8)));
      expect(result.thunderstormAlert, isFalse);
      expect(score(_day(cape: 1500)).stability.stormAt, isNull);
    });
  });

  group('Profils', () {
    test('la somme des poids vaut toujours 1', () {
      for (final profile in ClimberProfile.values) {
        for (var month = 1; month <= 12; month++) {
          final w = profile.weights.forSeason(
            const SeasonService().adjustmentFor(DateTime(2026, month)),
          );
          expect(
            w.dryness + w.friction + w.comfort + w.stability,
            closeTo(1, 1e-9),
          );
        }
      }
    });

    test('la note varie d’au moins un point selon le profil', () {
      // froid, sec et venteux : bonne adhérence, peu de confort
      final day = _day(temperature: 5, humidity: 45, windSpeed: 40);
      final notes = <double>[
        for (final p in ClimberProfile.values) score(day, profile: p).ccs,
      ]..sort();

      expect(notes.last - notes.first, greaterThanOrEqualTo(1));
      expect(
        score(day, profile: ClimberProfile.boulderer).ccs,
        greaterThan(score(day, profile: ClimberProfile.beginner).ccs),
      );
    });

    test('un temps instable pénalise surtout la grande voie', () {
      final day = _day(probabilities: {for (var h = 0; h < 24; h++) h: 70});

      expect(
        score(day, profile: ClimberProfile.multipitch).ccs,
        lessThan(score(day, profile: ClimberProfile.boulderer).ccs - 1),
      );
    });

    test('le plafond suit l’importance du critère', () {
      double ceiling(ScoringWeights w) =>
          w.ceiling(rdi: 10, fi: 10, ci: 10, si: 2);

      expect(ceiling(ClimberProfile.intermediate.weights), 4);
      expect(ceiling(ClimberProfile.multipitch.weights), 3);
      expect(ceiling(ClimberProfile.boulderer.weights), closeTo(8, 1e-9));
    });
  });

  group('Saisons', () {
    test('mois et saisons', () {
      const service = SeasonService();
      expect(
        [1, 4, 7, 10, 12].map((m) => service.seasonOf(DateTime(2026, m))),
        [
          Season.winter,
          Season.spring,
          Season.summer,
          Season.autumn,
          Season.winter,
        ],
      );
    });

    CCSResult on(int month, {double t = 13, double hum = 45}) {
      final noon = DateTime(2026, month, 15, 12);
      return score(
        _day(noon: noon, temperature: t, humidity: hum),
        at: noon,
      );
    }

    test('l’hiver est plus clément avec le froid', () {
      expect(
        on(1, t: 5).comfort.thermal,
        greaterThan(on(4, t: 5).comfort.thermal),
      );
      expect(on(1, t: 5).fi, greaterThan(on(4, t: 5).fi));
    });

    test('l’hiver pénalise davantage l’humidité', () {
      expect(
        on(1, t: 9, hum: 85).fi / on(1, t: 9).fi,
        lessThan(on(4, t: 14, hum: 85).fi / on(4, t: 14).fi),
      );
    });

    test('l’été, l’ombre vaut mieux que le plein soleil', () {
      final at = DateTime(2026, 7, 15, 13);
      final day = _day(noon: at, temperature: 27, directRadiation: 700);

      expect(
        score(
          day,
          site: _site(orientations: ['nord']),
          at: at,
        ).ccs,
        greaterThan(
          score(
            day,
            site: _site(orientations: ['sud']),
            at: at,
          ).ccs,
        ),
      );
    });
  });

  group('Orientations', () {
    test('plusieurs orientations : résultat intermédiaire', () {
      final day = _day(rain: {3: 12}, temperature: 5, humidity: 80);
      double wait(List<String> o) =>
          score(day, site: _site(orientations: o)).drying.hoursToDry!;

      expect(wait(['sud', 'nord']), greaterThan(wait(['sud'])));
      expect(wait(['sud', 'nord']), lessThan(wait(['nord'])));
      expect(wait(['sud', 'nord']), wait(['nord', 'sud']));
    });

    test('la part des voies pondère', () {
      final mostlySouth = GeometryScore(
        _site(
          orientations: ['nord', 'sud'],
          distribution: {'sud': 90, 'nord': 10},
        ),
      );
      final even = GeometryScore(_site(orientations: ['nord', 'sud']));

      expect(mostlySouth.dryingEfficiency, greaterThan(even.dryingEfficiency));
    });
  });

  group('Note', () {
    test('granit, 15 °C, 50 %, vent 10, sec : excellent', () {
      final result = score(
        _day(temperature: 15, humidity: 50, windSpeed: 10),
        site: _site(rockType: 'granite'),
      );

      expect(result.ccs, greaterThan(8));
      expect(result.rating, 'excellent');
    });

    test('calcaire, 8 °C, 85 %, pluie hier : moins de 5', () {
      expect(
        score(_day(temperature: 8, humidity: 85, rain: {20: 8})).ccs,
        lessThan(5),
      );
    });

    test('rocher mouillé : 4 au plus, puis 2 au-delà de 4 h de séchage', () {
      final soon = score(_day(rain: {2: 8}));
      final late = score(_day(rain: {1: 20}, directRadiation: 0));

      expect(soon.drying.hoursToDry, inInclusiveRange(2, 4));
      expect(soon.ccs, lessThanOrEqualTo(4));
      expect(soon.rating, 'wet');
      expect(soon.summaryMessage, contains('sec vers'));
      expect(late.drying.hoursToDry, greaterThan(4));
      expect(late.ccs, lessThanOrEqualTo(2));
    });

    test('il pleut : 2 au plus', () {
      final result = score(_day(rain: {0: 5}));

      expect(result.ccs, lessThanOrEqualTo(2));
      expect(result.rating, 'wet');
    });

    test('la nuit, 0', () {
      final midnight = DateTime(2026, 4, 15, 23);
      expect(score(_day(noon: midnight), at: midnight).ccs, 0);
    });

    test('grès mouillé : le conseil parle de la casse', () {
      expect(
        score(
          _day(rain: {1: 8}),
          site: _site(rockType: 'sandstone'),
        ).advice,
        contains('grès'),
      );
    });

    test('toutes les notes entre 0 et 10, même dans des cas extrêmes', () {
      final cases = [
        _day(temperature: -25, windSpeed: 90),
        _day(temperature: 45, humidity: 5, directRadiation: 1000),
        _day(humidity: 100),
        _day(rain: {5: 90}),
      ];
      for (final day in cases) {
        for (final r in ScoringService().computeHourly(day, limestone)) {
          for (final v in [r.ccs, r.rdi, r.fi, r.ci, r.si]) {
            expect(v, inInclusiveRange(0, 10));
          }
        }
      }
    });
  });

  group('Orage', () {
    test('dans les 6 h : 0 quel que soit le profil', () {
      for (final profile in ClimberProfile.values) {
        final result = score(_day(stormAt: const [2]), profile: profile);

        expect(result.ccs, 0);
        expect(result.rating, 'dangerous');
        expect(result.thunderstormAlert, isTrue);
      }
    });

    test('le soir : note dégressive et avertissement pour la grande voie', () {
      final storm = _day(stormAt: const [8]);
      final result = score(storm, profile: ClimberProfile.multipitch);

      expect(result.thunderstormAlert, isFalse);
      expect(result.ccs, greaterThan(0));
      expect(
        result.ccs,
        lessThan(score(_day(), profile: ClimberProfile.multipitch).ccs),
      );
      expect(result.advice, contains('grande voie'));
      expect(result.advice, contains('20 h'));
    });

    test('l’emporte dans la prévision du jour', () {
      final forecast = ScoringService(now: () => _noon).computeDailyForecast(
        // demain 18 h, hors des créneaux échantillonnés
        _day(stormAt: const [30]),
        limestone,
        2,
      );

      expect(forecast[0].ccs, greaterThan(6));
      expect(forecast[1].thunderstormRisk, isTrue);
      expect(forecast[1].ccs, 0);
      expect(forecast[1].rating, 'dangerous');
    });

    test('déjà passé aujourd’hui : la journée reste ouverte', () {
      final forecast = ScoringService(
        now: () => _noon,
      ).computeDailyForecast(_day(stormAt: const [-3]), limestone, 1);

      expect(forecast.single.thunderstormRisk, isFalse);
      expect(forecast.single.ccs, greaterThan(6));
    });
  });

  group('Prévisions', () {
    test('journée entièrement pluvieuse : mouillée', () {
      final forecast = ScoringService(now: () => _noon).computeDailyForecast(
        _day(rain: {for (var h = -12; h <= 12; h++) h: 2}),
        limestone,
        1,
      );

      expect(forecast.single.rating, 'wet');
      expect(forecast.single.ccs, lessThanOrEqualTo(2));
    });

    test('meilleur créneau : après le séchage', () {
      final day = _day(rain: {2: 8});
      final scoring = ScoringService();
      final window = scoring.bestWindow(
        scoring.computeHourly(day, limestone),
        _noon,
      )!;

      expect(window.start.isAfter(_noon), isTrue);
      expect(window.end.hour, lessThanOrEqualTo(21));
      expect(window.ccs, greaterThan(6));
    });

    test('pas de créneau sous la pluie', () {
      final day = _day(rain: {for (var h = -47; h <= 0; h++) h: 5});
      final scoring = ScoringService();

      expect(
        scoring.bestWindow(scoring.computeHourly(day, limestone), _noon),
        isNull,
      );
    });

    test('23 jours d’heures en moins de 100 ms', () {
      final day = _day(hoursAhead: 16 * 24);
      final scoring = ScoringService();
      scoring.computeHourly(day, limestone);
      final watch = Stopwatch()..start();
      scoring.computeHourly(day, limestone);

      expect(watch.elapsedMilliseconds, lessThan(100));
    });
  });
}

final DateTime _noon = DateTime(2026, 4, 15, 12);

Site _site({
  String rockType = 'limestone',
  List<String> orientations = const ['est'],
  Map<String, double>? distribution,
  double wallAngle = 90,
}) {
  return Site(
    nom: 'Falaise type',
    latitude: 47.13,
    longitude: 4.78,
    rockType: rockType,
    wallOrientations: orientations,
    sectorDistribution: distribution,
    wallAngle: wallAngle,
    windExposure: 'moderate',
    department: '21',
    town: 'Dijon',
    climbingType: const ['sport'],
  );
}

/// Temps constant autour de [noon] : 7 jours passés, [hoursAhead] h à venir.
/// [rain] : { heures avant midi (négatif : après) : mm } ;
/// [probabilities] et [stormAt] : heures après midi.
WeatherData _day({
  DateTime? noon,
  double temperature = 13,
  double? temperatureBefore,
  double? felt,
  double humidity = 55,
  double windSpeed = 8,
  double? windDirection,
  double directRadiation = 100,
  double cloudCover = 0,
  double cape = 0,
  Map<int, double> rain = const {},
  Map<int, double> probabilities = const {},
  List<int> stormAt = const [],
  int hoursAhead = 48,
}) {
  final start = noon ?? _noon;
  final hourly = <HourlyWeather>[
    for (var h = -7 * 24; h < hoursAhead; h++)
      HourlyWeather(
        time: DateTime(start.year, start.month, start.day, start.hour + h),
        temperature: h < 0 ? temperatureBefore ?? temperature : temperature,
        apparentTemperature: felt,
        humidity: humidity,
        precipitation: rain[-h] ?? 0,
        uvIndex: 3,
        precipitationProbability: probabilities[h] ?? 5,
        weatherCode: stormAt.contains(h) ? 95 : 1,
        windSpeed: windSpeed,
        windDirection: windDirection,
        directRadiation: directRadiation,
        cloudCover: cloudCover,
        cape: cape,
      ),
  ];
  return WeatherData(
    temperature: temperature,
    apparentTemperature: felt,
    humidity: humidity,
    precipitation24h: 0,
    currentPrecipitation: rain[0] ?? 0,
    uvIndex: 3,
    windSpeed: windSpeed,
    windDirection: windDirection,
    directRadiation: directRadiation,
    cloudCover: cloudCover,
    precipitationProbability: probabilities[0] ?? 5,
    weatherCode: stormAt.contains(0) ? 95 : 1,
    tempMax: temperature + 3,
    tempMin: temperature - 3,
    daily: [
      for (var d = -7; d < 16; d++)
        DailyWeather(
          date: DateTime(start.year, start.month, start.day + d),
          tempMax: temperature + 3,
          tempMin: temperature - 3,
        ),
    ],
    hourly: hourly,
  );
}
