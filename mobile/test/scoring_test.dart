import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/scoring/ci_calculator.dart';
import 'package:meteogrimpe_app/services/scoring/geometry_score.dart';
import 'package:meteogrimpe_app/services/scoring/hydric_memory.dart';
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
  }) => ScoringService(profile: profile)
      .computeHourly(w, site ?? limestone)
      .firstWhere((r) => r.evaluatedAt == (at ?? _noon));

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

      expect(result.rdi, inInclusiveRange(0, 3));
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

    test('froid, sec et au soleil : le bloc est à la fête', () {
      final at = DateTime(2026, 1, 15, 13);
      final day = _day(
        noon: at,
        temperature: 3,
        humidity: 60,
        directRadiation: 200,
      );
      final south = _site(orientations: ['sud']);
      double note(ClimberProfile p) =>
          score(day, site: south, profile: p, at: at).ccs;

      expect(score(day, site: south, at: at).fi, greaterThan(8));
      expect(
        note(ClimberProfile.boulderer),
        greaterThanOrEqualTo(note(ClimberProfile.beginner)),
      );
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
          w.ceilings(rdi: 10, fi: 10, ci: 10, si: 2)['SI']!;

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
      // l'adhérence, elle, ne connaît que le rocher et l'air
      expect(on(1, t: 5).fi, on(4, t: 5).fi);
    });

    test('l’air froid et humide coupe moins l’adhérence que l’air doux', () {
      expect(
        on(1, t: 1, hum: 80).fi / on(1, t: 1).fi,
        greaterThan(on(4, t: 14, hum: 80).fi / on(4, t: 14).fi),
      );
    });

    test('la note ne saute pas quand la saison change', () {
      for (final (before, after) in [
        (DateTime(2026, 2, 28, 12), DateTime(2026, 3, 1, 12)),
        (DateTime(2026, 5, 31, 12), DateTime(2026, 6, 1, 12)),
        (DateTime(2026, 8, 31, 12), DateTime(2026, 9, 1, 12)),
        (DateTime(2026, 11, 30, 12), DateTime(2026, 12, 1, 12)),
      ]) {
        for (final temperature in [0.0, 8.0, 25.0]) {
          double note(DateTime at) => score(
            _day(noon: at, temperature: temperature),
            at: at,
          ).ccs;
          expect(note(after), closeTo(note(before), 0.15), reason: '$after');
        }
      }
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

      final noon = _day().hourly.firstWhere((h) => h.time == _noon);
      expect(
        mostlySouth.wallRadiation(noon),
        greaterThan(even.wallRadiation(noon)),
      );
    });
  });

  group('Note', () {
    test('granit, 15 °C, 50 %, vent 10, sec : excellent', () {
      final result = score(
        _day(temperature: 15, humidity: 50, windSpeed: 10),
        site: _site(rockType: 'granite'),
      );

      expect(result.ccs, greaterThan(8));
    });

    test('calcaire, 8 °C, 85 %, ciel gris, pluie hier : moins de 5', () {
      expect(
        score(
          _day(temperature: 8, humidity: 85, rain: {20: 8}, directRadiation: 0),
        ).ccs,
        lessThan(5),
      );
    });

    test('rocher mouillé : 4 au plus, puis 2 au-delà de 4 h de séchage', () {
      final soon = score(_day(rain: {2: 8}));
      final late = score(_day(rain: {1: 20}, directRadiation: 0));

      expect(soon.drying.hoursToDry, inInclusiveRange(2, 4));
      expect(soon.ccs, lessThanOrEqualTo(4));
      expect(late.drying.hoursToDry, greaterThan(4));
      expect(late.ccs, lessThanOrEqualTo(2));
    });

    test('il pleut : 2 au plus', () {
      final result = score(_day(rain: {0: 5}));

      expect(result.ccs, lessThanOrEqualTo(2));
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
  });

  group('Autour d’un orage possible', () {
    test('ni juste avant, ni juste après ; le matin reste ouvert', () {
      final risky = _day(cape: 1500, probabilities: {6: 60});
      CCSResult at(int h) => score(risky, at: _noon.add(Duration(hours: h)));

      expect(at(-1).ccs, greaterThan(6));
      for (final h in [3, 5, 6, 8, 12]) {
        expect(at(h).ccs * 1.0, lessThanOrEqualTo(3), reason: '+$h h');
      }
    });

    test('après un orage prévu aussi', () {
      final result = score(
        _day(stormAt: const [1]),
        at: _noon.add(const Duration(hours: 4)),
      );
      expect(result.ccs, inInclusiveRange(0.1, 3));
      expect(result.advice, contains('orage'));
    });

    test('un point de risque en plus ne fait pas basculer la note', () {
      double? last;
      for (var risk = 20.0; risk <= 70; risk++) {
        final note = score(_day(cape: 1500, probabilities: {2: risk})).ccs;
        if (last != null) expect((note - last).abs(), lessThan(0.8));
        last = note;
      }
      expect(last, lessThanOrEqualTo(3));
    });
  });

  group('Soleil sur la paroi', () {
    HourlyWeather sunny(DateTime time) => HourlyWeather(
      time: time,
      temperature: 10,
      humidity: 50,
      precipitation: 0,
      uvIndex: 3,
      precipitationProbability: 0,
      windSpeed: 5,
      directRadiation: 200,
    );
    double wall(String face, DateTime time, {double angle = 90}) =>
        GeometryScore(
          _site(orientations: [face], wallAngle: angle),
        ).wallRadiation(sunny(time));

    test('bas l’hiver, il chauffe une face sud plus que le sol', () {
      // 21 décembre à 12 h : soleil à 19° de haut, soit 200 / tan(19°)
      expect(
        wall('sud', DateTime(2026, 12, 21, 12)),
        inInclusiveRange(520, 620),
      );
    });

    test('haut l’été, il la frôle', () {
      expect(wall('sud', DateTime(2026, 6, 21, 13)), lessThan(130));
    });

    test('dalle au soleil d’été, dévers à l’ombre', () {
      final noon = DateTime(2026, 6, 21, 13);
      expect(wall('sud', noon, angle: 60), greaterThan(2 * wall('sud', noon)));
      expect(wall('sud', noon, angle: 120), 0);
    });

    test('face nord à midi : rien', () {
      expect(wall('nord', DateTime(2026, 12, 21, 12)), 0);
    });
  });

  group('Eau, neige et gel', () {
    test('jamais plus vite que le soleil ne le permet', () {
      for (final h in _day(
        temperature: 35,
        humidity: 10,
        windSpeed: 60,
        directRadiation: 900,
      ).hourly) {
        expect(
          HydricMemory.hourlyDrying(h, GeometryScore(_site())),
          lessThanOrEqualTo(1.2),
        );
      }
    });

    test('le calcaire suinte plus longtemps que le granit', () {
      final day = _day(
        rain: {for (var h = 1; h <= 60; h++) h: 1},
        hoursAhead: 16 * 24,
      );
      double wait(String rock) =>
          score(day, site: _site(rockType: rock)).drying.hoursToDry!;

      expect(wait('limestone'), greaterThan(wait('granite') + 12));
    });

    test('gelé : l’eau reste, et on ne grimpe pas dessus', () {
      final result = score(
        _day(temperature: -4, temperatureBefore: 2, rain: {1: 3}),
        site: _site(orientations: ['nord']),
      );

      expect(result.drying.isFrozen, isTrue);
      expect(result.ccs, lessThanOrEqualTo(2));
      expect(result.advice, contains('gelé'));
    });

    test('neige : elle tient au froid, puis mouille en fondant', () {
      final snow = _day(
        temperature: 6,
        temperatureBefore: -5,
        rain: {for (var h = 1; h <= 10; h++) h: 2},
      );
      final north = _site(orientations: ['nord']);

      expect(score(snow, site: north).drying.snowMm, greaterThan(15));
      expect(
        score(_day(temperature: -4, rain: {30: 5})).advice,
        contains('Neige'),
      );
      expect(
        score(
          snow,
          site: north,
          at: _noon.add(const Duration(hours: 5)),
        ).drying.isWet,
        isTrue,
      );
    });
  });

  group('Horizon de l’alerte', () {
    for (final (hours, isAlert) in [(6, true), (7, false)]) {
      test('orage dans $hours h : ${isAlert ? 'note à 0' : 'conseil'}', () {
        final result = score(_day(stormAt: [hours]));
        expect(result.thunderstormAlert, isAlert);
        expect(result.ccs == 0, isAlert);
      });
    }

    test('air instable et pluie probable : stabilité au plus à 2', () {
      final result = score(
        _day(cape: 2500, probabilities: {for (var h = 0; h < 24; h++) h: 60}),
      );
      expect(result.si, lessThanOrEqualTo(2));
      expect(result.advice, startsWith('Orage possible'));
    });
  });

  group('Étapes du calcul', () {
    /// Refait la note à partir des étapes, comme l'écran « Calcul » les montre.
    double replay(CCSResult r) {
      final calc = r.calculation;
      if (r.thunderstormAlert) return 0;
      var note = math.min(calc.average, calc.ceiling) - calc.rainPenalty;
      if (calc.wetCap case final cap?) note = math.min(note, cap);
      if (calc.stormCap case final cap?) note = math.min(note, cap);
      return note.clamp(0, 10) * calc.dayFactor;
    }

    test('elles redonnent la note, à toute heure et pour tout profil', () {
      final days = [
        _day(),
        _day(rain: {2: 8}),
        _day(rain: {for (var h = -12; h <= 12; h++) h: 2}),
        _day(stormAt: const [8]),
        _day(temperature: 34),
      ];
      for (final day in days) {
        for (final profile in ClimberProfile.values) {
          for (final r in ScoringService(
            profile: profile,
          ).computeHourly(day, limestone)) {
            expect(replay(r), closeTo(r.ccs, 1e-9));
          }
        }
      }
    });
  });

  group('Prévisions', () {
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
  return WeatherData(hourly: hourly);
}
