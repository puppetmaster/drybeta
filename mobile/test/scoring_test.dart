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
      final weather = _weather(
        temperature: 12,
        humidity: 80,
        windSpeed: 6,
        precipitation24h: 30,
        precipitation48h: 10,
      );

      final score = scoring.computeRDI(weather, wetLimestone);

      expect(score, inInclusiveRange(0, 2));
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

    test('condensation plafonne la friction autour de 2', () {
      final weather = _weather(temperature: 10, humidity: 92);

      expect(scoring.computeFI(weather, drySandstone), lessThanOrEqualTo(2));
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
              thunderstormProbability: 0,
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
              thunderstormProbability: 0,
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
              thunderstormProbability: 0,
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
              thunderstormProbability: 0,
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
    test('orage > 30 pourcent force le score a zero', () {
      final date = DateTime(2026, 6, 21, 14);
      final weather = _weather(
        thunderstormProbability: 0,
        hourly: <HourlyWeather>[
          HourlyWeather(
            time: date.add(const Duration(hours: 2)),
            temperature: 18,
            humidity: 45,
            precipitation: 0,
            uvIndex: 0,
            precipitationProbability: 10,
            thunderstormProbability: 50,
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
            thunderstormProbability: 0,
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
            thunderstormProbability: 0,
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

WeatherData _weather({
  double temperature = 13,
  double humidity = 50,
  double precipitation24h = 0,
  double precipitation48h = 0,
  double currentPrecipitation = 0,
  double uvIndex = 0,
  double windSpeed = 5,
  double directRadiation = 250,
  double precipitationProbability = 10,
  double thunderstormProbability = 0,
  double tempMax = 20,
  double tempMin = 10,
  List<DailyWeather>? daily,
  List<HourlyWeather> hourly = const <HourlyWeather>[],
}) {
  return WeatherData(
    temperature: temperature,
    humidity: humidity,
    precipitation24h: precipitation24h,
    precipitation48h: precipitation48h,
    currentPrecipitation: currentPrecipitation,
    uvIndex: uvIndex,
    windSpeed: windSpeed,
    directRadiation: directRadiation,
    precipitationProbability: precipitationProbability,
    thunderstormProbability: thunderstormProbability,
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
