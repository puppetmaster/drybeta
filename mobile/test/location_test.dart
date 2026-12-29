import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/services/location_service.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWeather extends WeatherService {
  final List<(double, double)> calls = <(double, double)>[];

  @override
  Future<WeatherData> fetchWeather(double lat, double lon) async {
    calls.add((lat, lon));
    return WeatherData.empty();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void android(Future<Object?> Function(MethodCall call)? handler) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(LocationService.channel, handler);

  tearDown(() => android(null));

  test('rend la position donnée par Android', () async {
    android((call) async {
      expect(call.method, 'getCurrentPosition');
      return <String, double>{'latitude': 47.1, 'longitude': 4.8};
    });

    final position = await LocationService().currentPosition();

    expect(position.latitude, 47.1);
    expect(position.longitude, 4.8);
  });

  test('deux demandes simultanées n’en font qu’une', () async {
    var calls = 0;
    android((_) async {
      calls++;
      return <String, double>{'latitude': 47.1, 'longitude': 4.8};
    });
    final service = LocationService();

    await Future.wait(<Future<void>>[
      service.currentPosition(),
      service.currentPosition(),
    ]);
    expect(calls, 1);

    await service.currentPosition();
    expect(calls, 2);
  });

  for (final (code, text) in <(String, String)>[
    ('disabled', 'désactivée'),
    ('denied', 'Autorise'),
    ('blocked', 'réglages'),
    ('unavailable', 'Impossible'),
  ]) {
    test('explique l’échec « $code »', () async {
      android((_) async => throw PlatformException(code: code));

      await expectLater(
        LocationService().currentPosition(),
        throwsA(
          isA<LocationException>().having(
            (e) => e.message,
            'message',
            contains(text),
          ),
        ),
      );
    });
  }

  test('échoue proprement là où le code Android manque', () async {
    await expectLater(
      LocationService().currentPosition(),
      throwsA(isA<LocationException>()),
    );
  });

  group('Ma position', () {
    late _FakeWeather weather;
    late SiteController controller;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      weather = _FakeWeather();
      controller = SiteController(weatherService: weather);
      await controller.loadSites();
    });

    tearDown(() => controller.dispose());

    test(
      'charge la météo sur place et trouve le site le plus proche',
      () async {
        // à 0,01° au nord d'Arcenant (47.1333, 4.85), soit environ 1,1 km
        android(
          (_) async => <String, double>{'latitude': 47.1433, 'longitude': 4.85},
        );

        await controller.loadCurrentLocationWeather();

        expect(controller.placeErrorMessage, isNull);
        expect(controller.selectedPlace?.name, 'Ma position');
        expect(weather.calls.last, (47.1433, 4.85));
        expect(controller.selectedPlaceNearestSite?.nom, 'Arcenant');
        expect(controller.selectedPlaceDistanceKm, closeTo(1.11, 0.01));
        expect(controller.isLoadingPlaceWeather, isFalse);
      },
    );

    test('affiche la raison d’un refus', () async {
      android((_) async => throw PlatformException(code: 'blocked'));

      await controller.loadCurrentLocationWeather();

      expect(controller.placeErrorMessage, contains('réglages'));
      expect(controller.selectedPlace, isNull);
      expect(controller.isLoadingPlaceWeather, isFalse);
    });
  });
}
