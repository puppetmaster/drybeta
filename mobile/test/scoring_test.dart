import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/weather.dart';

void main() {
  final scoring = ScoringService();
  final drySandstone = Site(
    nom: 'Bloc Sec',
    latitude: 47.0,
    longitude: 6.0,
    rockType: 'sandstone',
    wallOrientations: const <String>['sud'],
    wallAngle: 110,
    windExposure: 'moderate',
    department: '25',
    town: 'Besancon',
    climbingType: const <String>['bloc'],
  );
  final wetLimestone = Site(
    nom: 'Falaises Humides',
    latitude: 47.0,
    longitude: 6.0,
    rockType: 'limestone',
    wallOrientations: const <String>['nord'],
    wallAngle: 80,
    windExposure: 'moderate',
    department: '39',
    town: 'Baume',
    climbingType: const <String>['sport'],
  );

  final limestoneEast = _site();

  group('RDI', () {
    test('gres sans pluie recente garde un score eleve', () {
      final weather = _weather(
        temperature: 14,
        humidity: 45,
        windSpeed: 10,
        directRadiation: 300,
      );

      final score = scoring.computeRDI(weather, drySandstone);

      expect(score, greaterThan(9));
    });

    test('calcaire avec forte pluie recente chute fortement', () {
      final day = _day(rain: <int, double>{1: 20, 3: 20}, humidity: 80);

      expect(
        scoring.computeRDI(day, wetLimestone, date: _noon),
        inInclusiveRange(0, 2),
      );
    });

    test('le temps ecoule depuis la pluie compte', () {
      final recent = _day(rain: <int, double>{1: 8});
      final old = _day(rain: <int, double>{23: 8});

      expect(scoring.computeRDI(recent, limestoneEast, date: _noon), lessThan(8));
      expect(scoring.computeRDI(old, limestoneEast, date: _noon), 10);
    });

    test('une forte pluie d il y a trois jours peut encore compter', () {
      final day = _day(
        rain: <int, double>{70: 20},
        temperature: 2,
        humidity: 95,
        windSpeed: 2,
        directRadiation: 0,
      );

      expect(scoring.computeRDI(day, wetLimestone, date: _noon), lessThan(5));
    });

    test('sans soleil le rocher seche plus lentement', () {
      final cloudy = _day(rain: <int, double>{2: 8}, directRadiation: 0);
      final sunny = _day(rain: <int, double>{2: 8}, directRadiation: 300);

      final slow = scoring.dryingAt(cloudy, limestoneEast, _noon);
      final fast = scoring.dryingAt(sunny, limestoneEast, _noon);

      expect(slow.hoursToDry!, greaterThan(1.5 * fast.hoursToDry!));
    });

    test('roche, orientation et inclinaison changent le sechage', () {
      final day = _day(
        rain: <int, double>{3: 12},
        temperature: 5,
        humidity: 80,
      );
      double wait(Site site) => scoring.dryingAt(day, site, _noon).hoursToDry!;

      expect(
        wait(_site(orientation: 'nord')),
        greaterThan(1.8 * wait(_site(orientation: 'sud'))),
      );
      expect(
        wait(_site(rockType: 'sandstone')),
        greaterThan(wait(_site(rockType: 'granite'))),
      );
      expect(wait(_site(wallAngle: 60)), greaterThan(wait(_site(wallAngle: 120))));
    });

    test('estime l heure de sechage', () {
      final drying = scoring.dryingAt(
        _day(rain: <int, double>{1: 8}),
        limestoneEast,
        _noon,
      );

      expect(drying.waterMm, greaterThan(0));
      expect(drying.dryAt!.isAfter(_noon), isTrue);
      expect(drying.dryAt!.difference(_noon).inHours, lessThan(12));
    });

    test('pas d heure de sechage si la pluie dure jusqu au bout', () {
      final drying = scoring.dryingAt(
        _day(rain: <int, double>{for (var h = -47; h <= 0; h++) h: 5}),
        limestoneEast,
        _noon,
      );

      expect(drying.dryAt, isNull);
      expect(drying.hoursToDry, isNull);
    });

    test('pluie active force RDI a zero', () {
      final weather = _weather(currentPrecipitation: 0.5);

      expect(scoring.computeRDI(weather, drySandstone), 0);
    });
  });

  group('FI', () {
    test('temperature et humidite ideales donnent un score eleve', () {
      final weather = _weather(
        temperature: 13,
        humidity: 50,
        directRadiation: 0,
      );

      expect(scoring.computeFI(weather, drySandstone), greaterThan(9));
    });

    test('humidite a 90 pourcent ecrase la friction', () {
      final weather = _weather(temperature: 13, humidity: 90);

      expect(scoring.computeFI(weather, drySandstone), lessThan(1));
    });

    test('air humide sur un rocher a la temperature de l air : pas de condensation', () {
      final day = _day(temperature: 6, humidity: 84);

      expect(scoring.hasCondensation(day, limestoneEast, _noon), isFalse);
    });

    test('redoux humide sur un rocher froid : condensation', () {
      final day = _day(
        temperature: 10,
        humidity: 80,
        temperatureBefore: 0,
        directRadiation: 0,
      );

      expect(scoring.hasCondensation(day, limestoneEast, _noon), isTrue);
      expect(
        scoring.computeFI(day, limestoneEast, date: _noon),
        lessThanOrEqualTo(2),
      );
    });

    test('pluie active fixe FI a 0.5', () {
      final weather = _weather(currentPrecipitation: 0.5);

      expect(scoring.computeFI(weather, drySandstone), 0.5);
    });

    test('paroi a l ombre ne surchauffe pas artificiellement', () {
      final scoringAtSummerAfternoon = ScoringService(
        now: () => DateTime(2026, 6, 21, 14),
      );
      final weather = _weather(
        temperature: 20,
        humidity: 50,
        directRadiation: 800,
      );

      final rockTemp = scoringAtSummerAfternoon.estimateRockTemperature(
        weather,
        wetLimestone,
        DateTime(2026, 6, 21, 14),
      );

      expect(rockTemp, lessThanOrEqualTo(20));
      expect(rockTemp, greaterThanOrEqualTo(17));
    });

    test('paroi en plein soleil reste dans une plage conservative', () {
      final scoringAtSummerAfternoon = ScoringService(
        now: () => DateTime(2026, 6, 21, 14),
      );
      final weather = _weather(
        temperature: 20,
        humidity: 50,
        directRadiation: 900,
      );

      final rockTemp = scoringAtSummerAfternoon.estimateRockTemperature(
        weather,
        drySandstone,
        DateTime(2026, 6, 21, 14),
      );

      expect(rockTemp, lessThanOrEqualTo(30));
    });

    test(
      'inertie thermique conserve un peu de chaleur apres une baisse de soleil',
      () {
        final scoringAtSummerAfternoon = ScoringService(
          now: () => DateTime(2026, 6, 21, 15),
        );
        final weather = _weather(
          temperature: 20,
          humidity: 50,
          directRadiation: 0,
          hourly: <HourlyWeather>[
            HourlyWeather(
              time: DateTime(2026, 6, 21, 12),
              temperature: 19,
              humidity: 50,
              precipitation: 0,
              uvIndex: 7,
              precipitationProbability: 0,
              windSpeed: 5,
              directRadiation: 800,
            ),
            HourlyWeather(
              time: DateTime(2026, 6, 21, 13),
              temperature: 20,
              humidity: 50,
              precipitation: 0,
              uvIndex: 8,
              precipitationProbability: 0,
              windSpeed: 5,
              directRadiation: 850,
            ),
            HourlyWeather(
              time: DateTime(2026, 6, 21, 14),
              temperature: 20,
              humidity: 50,
              precipitation: 0,
              uvIndex: 5,
              precipitationProbability: 0,
              windSpeed: 5,
              directRadiation: 300,
            ),
            HourlyWeather(
              time: DateTime(2026, 6, 21, 15),
              temperature: 20,
              humidity: 50,
              precipitation: 0,
              uvIndex: 0,
              precipitationProbability: 0,
              windSpeed: 5,
              directRadiation: 0,
            ),
          ],
        );

        final rockTemp = scoringAtSummerAfternoon.estimateRockTemperature(
          weather,
          drySandstone,
          DateTime(2026, 6, 21, 15),
        );

        expect(rockTemp, greaterThan(20));
        expect(rockTemp, lessThanOrEqualTo(30));
      },
    );
  });

  group('CI', () {
    test('conditions calmes et douces donnent un score eleve', () {
      final weather = _weather(temperature: 18, windSpeed: 0);

      expect(scoring.computeCI(weather, drySandstone, 4), greaterThan(8));
    });

    test('vent tres fort degrade fortement le confort', () {
      final weather = _weather(temperature: 18, windSpeed: 70);

      expect(scoring.computeCI(weather, drySandstone, 2), lessThan(6));
    });
  });

  group('SI', () {
    test('risque orageux rend la stabilite basse', () {
      final weather = _weather(
        precipitationProbability: 80,
        tempMax: 28,
        tempMin: 10,
      );

      expect(scoring.computeSI(weather), lessThan(4));
    });
  });

  group('CCS global', () {
    test('un critere tres mauvais plafonne la note', () {
      final day = _day(humidity: 89);
      final result = scoring.compute(day, limestoneEast, _noon);
      final worst = <double>[
        result.rdi,
        result.fi,
        result.ci,
        result.si,
      ].reduce((a, b) => a < b ? a : b);

      expect(worst, lessThan(3));
      expect(result.ccs, lessThanOrEqualTo(worst + 2.1));
    });

    test('rocher mouille : 4 au plus, puis 2 au-dela de 4 h de sechage', () {
      final soon = scoring.compute(
        _day(rain: <int, double>{2: 8}),
        limestoneEast,
        _noon,
      );
      final late = scoring.compute(
        _day(rain: <int, double>{1: 20}, directRadiation: 0),
        limestoneEast,
        _noon,
      );

      expect(soon.hoursToDry, inInclusiveRange(2, 4));
      expect(soon.ccs, lessThanOrEqualTo(4));
      expect(soon.rating, 'wet');
      expect(soon.summaryMessage, contains('sec vers'));
      expect(late.hoursToDry, greaterThan(4));
      expect(late.ccs, lessThanOrEqualTo(2));
    });

    test('il pleut : 2 au plus', () {
      final result = scoring.compute(
        _day(rain: <int, double>{0: 5}),
        limestoneEast,
        _noon,
      );

      expect(result.ccs, lessThanOrEqualTo(2));
      expect(result.rating, 'wet');
    });

    test('journee seche de printemps : note haute', () {
      final result = scoring.compute(
        _day(humidity: 45),
        limestoneEast,
        _noon,
      );

      expect(result.ccs, greaterThan(8));
      expect(result.rating, 'excellent');
    });

    test('orage plus de 6 h apres : la note de l heure n est pas annulee', () {
      final day = _day(humidity: 45, stormAt: const <int>[8]);

      expect(scoring.compute(day, limestoneEast, _noon).ccs, greaterThan(8));
    });

    test('un orage dans la journee l emporte dans la prevision du jour', () {
      final forecast = ScoringService(now: () => _noon).computeDailyForecast(
        // demain 18 h, hors des créneaux échantillonnés
        _day(humidity: 45, stormAt: const <int>[30]),
        limestoneEast,
        2,
      );

      expect(forecast[0].ccs, greaterThan(8));
      expect(forecast[1].thunderstormRisk, isTrue);
      expect(forecast[1].ccs, 0);
      expect(forecast[1].rating, 'dangerous');
    });

    test('un orage deja passe aujourd hui n annule pas la journee', () {
      final forecast = ScoringService(now: () => _noon).computeDailyForecast(
        _day(humidity: 45, stormAt: const <int>[-3]),
        limestoneEast,
        1,
      );

      expect(forecast.single.thunderstormRisk, isFalse);
      expect(forecast.single.ccs, greaterThan(8));
    });

    test('journee entierement pluvieuse : prevision mouillee', () {
      final forecast = ScoringService(now: () => _noon).computeDailyForecast(
        _day(rain: <int, double>{for (var h = -12; h <= 12; h++) h: 2}),
        limestoneEast,
        1,
      );

      expect(forecast.single.rating, 'wet');
      expect(forecast.single.ccs, lessThanOrEqualTo(2));
    });

    test('orage dans les 6 h force le score a zero', () {
      final date = DateTime(2026, 6, 21, 14);
      final weather = _weather(
        hourly: <HourlyWeather>[
          HourlyWeather(
            time: date.add(const Duration(hours: 2)),
            temperature: 18,
            humidity: 45,
            precipitation: 0,
            uvIndex: 0,
            precipitationProbability: 10,
            weatherCode: 95,
            windSpeed: 8,
            directRadiation: 500,
          ),
        ],
      );

      final result = scoring.compute(weather, drySandstone, date);

      expect(result.ccs, 0);
      expect(result.rating, 'dangerous');
      expect(result.thunderstormAlert, isTrue);
    });

    test('pluie active donne le rating wet', () {
      final date = DateTime(2026, 6, 21, 14);
      final weather = _weather(
        temperature: 18,
        humidity: 45,
        currentPrecipitation: 1.0,
        directRadiation: 400,
        windSpeed: 8,
      );

      final result = scoring.compute(weather, drySandstone, date);

      expect(result.rating, 'wet');
      expect(result.ccs, lessThan(6));
    });

    test('computeHourly utilise les extremes du bon jour', () {
      final weather = _weather(
        precipitationProbability: 5,
        tempMax: 20,
        tempMin: 10,
        daily: <DailyWeather>[
          DailyWeather(date: DateTime(2026, 6, 21), tempMax: 20, tempMin: 10),
          DailyWeather(date: DateTime(2026, 6, 22), tempMax: 34, tempMin: 12),
        ],
        hourly: <HourlyWeather>[
          HourlyWeather(
            time: DateTime(2026, 6, 21, 14),
            temperature: 18,
            humidity: 45,
            precipitation: 0,
            uvIndex: 6,
            precipitationProbability: 5,
            windSpeed: 8,
            directRadiation: 500,
          ),
          HourlyWeather(
            time: DateTime(2026, 6, 22, 14),
            temperature: 29,
            humidity: 45,
            precipitation: 0,
            uvIndex: 7,
            precipitationProbability: 5,
            windSpeed: 8,
            directRadiation: 700,
          ),
        ],
      );

      final results = scoring.computeHourly(weather, drySandstone);

      expect(results, hasLength(2));
      expect(results[1].si, lessThan(results[0].si));
    });
  });
}

final DateTime _noon = DateTime(2026, 4, 15, 12);

Site _site({
  String rockType = 'limestone',
  String orientation = 'est',
  double wallAngle = 90,
}) {
  return Site(
    nom: 'Falaise type',
    latitude: 47.13,
    longitude: 4.78,
    rockType: rockType,
    wallOrientations: <String>[orientation],
    wallAngle: wallAngle,
    windExposure: 'moderate',
    department: '21',
    town: 'Dijon',
    climbingType: const <String>['sport'],
  );
}

/// Temps constant autour de [_noon] : 7 jours passés, 2 jours à venir.
/// [rain] : { heures avant midi (négatif : après) : mm } ; [stormAt] : heures après midi.
WeatherData _day({
  double temperature = 13,
  double? temperatureBefore,
  double humidity = 60,
  double windSpeed = 8,
  double directRadiation = 100,
  Map<int, double> rain = const <int, double>{},
  List<int> stormAt = const <int>[],
}) {
  final hourly = <HourlyWeather>[
    for (var h = -7 * 24; h < 48; h++)
      HourlyWeather(
        time: DateTime(2026, 4, 15, 12 + h),
        temperature: h < 0 ? temperatureBefore ?? temperature : temperature,
        humidity: humidity,
        precipitation: rain[-h] ?? 0,
        uvIndex: 3,
        precipitationProbability: 5,
        weatherCode: stormAt.contains(h) ? 95 : 1,
        windSpeed: windSpeed,
        directRadiation: directRadiation,
      ),
  ];
  return _weather(
    temperature: temperature,
    humidity: humidity,
    currentPrecipitation: rain[0] ?? 0,
    windSpeed: windSpeed,
    directRadiation: directRadiation,
    precipitationProbability: 5,
    tempMax: temperature + 3,
    tempMin: temperature - 3,
    daily: <DailyWeather>[
      for (var d = -7; d < 2; d++)
        DailyWeather(
          date: DateTime(2026, 4, 15 + d),
          tempMax: temperature + 3,
          tempMin: temperature - 3,
        ),
    ],
    hourly: hourly,
  );
}

WeatherData _weather({
  double temperature = 13,
  double humidity = 50,
  double precipitation24h = 0,
  double currentPrecipitation = 0,
  double uvIndex = 0,
  double windSpeed = 5,
  double directRadiation = 250,
  double precipitationProbability = 10,
  int weatherCode = 0,
  double tempMax = 20,
  double tempMin = 10,
  List<DailyWeather>? daily,
  List<HourlyWeather> hourly = const <HourlyWeather>[],
}) {
  return WeatherData(
    temperature: temperature,
    humidity: humidity,
    precipitation24h: precipitation24h,
    currentPrecipitation: currentPrecipitation,
    uvIndex: uvIndex,
    windSpeed: windSpeed,
    directRadiation: directRadiation,
    precipitationProbability: precipitationProbability,
    weatherCode: weatherCode,
    tempMax: tempMax,
    tempMin: tempMin,
    daily:
        daily ??
        <DailyWeather>[
          DailyWeather(
            date: DateTime(2026, 6, 21),
            tempMax: tempMax,
            tempMin: tempMin,
          ),
        ],
    hourly: hourly,
  );
}
