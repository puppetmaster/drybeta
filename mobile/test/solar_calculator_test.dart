import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/services/solar_calculator.dart';

void main() {
  const calculator = SolarCalculator();

  test(
    'lever et coucher a Besancon en ete restent dans une plage realiste',
    () {
      final times = calculator.sunriseSunset(
        47.2378,
        6.0241,
        DateTime(2026, 6, 21),
      );

      final sunriseMinutes = times.sunrise.hour * 60 + times.sunrise.minute;
      final sunsetMinutes = times.sunset.hour * 60 + times.sunset.minute;

      expect(sunriseMinutes, inInclusiveRange(320, 380));
      expect(sunsetMinutes, inInclusiveRange(1240, 1305));
    },
  );

  test('paroi sud en ete recoit beaucoup de soleil', () {
    final hours = calculator.wallSunHours(
      180,
      47.2378,
      6.0241,
      DateTime(2026, 6, 21),
    );

    expect(hours, greaterThan(8));
  });

  test('paroi nord en hiver recoit presque aucun soleil', () {
    final hours = calculator.wallSunHours(
      0,
      47.2378,
      6.0241,
      DateTime(2026, 12, 15),
    );

    expect(hours, lessThanOrEqualTo(0.5));
  });
}
