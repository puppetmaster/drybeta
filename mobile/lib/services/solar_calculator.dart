import 'dart:math' as math;

class SunTimes {
  const SunTimes({required this.sunrise, required this.sunset});

  final DateTime sunrise;
  final DateTime sunset;
}

class SolarCalculator {
  const SolarCalculator();

  double solarDeclination(int dayOfYear) {
    final gamma = 2 * math.pi * (dayOfYear - 1) / 365;

    return 0.006918 -
        0.399912 * math.cos(gamma) +
        0.070257 * math.sin(gamma) -
        0.006758 * math.cos(2 * gamma) +
        0.000907 * math.sin(2 * gamma) -
        0.002697 * math.cos(3 * gamma) +
        0.00148 * math.sin(3 * gamma);
  }

  double equationOfTime(int dayOfYear) {
    final b = 2 * math.pi * (dayOfYear - 81) / 364;
    return 9.87 * math.sin(2 * b) - 7.53 * math.cos(b) - 1.5 * math.sin(b);
  }

  SunTimes sunriseSunset(double lat, double lon, DateTime date) {
    final dayOfYear = _dayOfYear(date);
    final declination = solarDeclination(dayOfYear);
    final latitude = _degToRad(lat);
    final solarZenith = _degToRad(90.8333);

    final cosHourAngle =
        ((math.cos(solarZenith) - math.sin(latitude) * math.sin(declination)) /
                (math.cos(latitude) * math.cos(declination)))
            .clamp(-1.0, 1.0);

    final hourAngle = math.acos(cosHourAngle);
    final equation = equationOfTime(dayOfYear);
    final timezoneOffsetMinutes = DateTime(
      date.year,
      date.month,
      date.day,
      12,
    ).timeZoneOffset.inMinutes;
    final solarNoonMinutes = 720 - 4 * lon - equation + timezoneOffsetMinutes;
    final deltaMinutes = _radToDeg(hourAngle) * 4;

    return SunTimes(
      sunrise: _dateAtMinutes(date, solarNoonMinutes - deltaMinutes),
      sunset: _dateAtMinutes(date, solarNoonMinutes + deltaMinutes),
    );
  }

  double wallSunHours(
    double wallAzimuth,
    double lat,
    double lon,
    DateTime date,
  ) {
    final sunTimes = sunriseSunset(lat, lon, date);
    const stepMinutes = 15;
    var minutes = 0;

    for (
      var sample = sunTimes.sunrise;
      !sample.isAfter(sunTimes.sunset);
      sample = sample.add(const Duration(minutes: stepMinutes))
    ) {
      final position = solarPosition(lat, lon, sample);
      final azimuthDelta = _angularDifference(position.azimuth, wallAzimuth);

      if (position.elevation > 0 && azimuthDelta < 90) {
        minutes += stepMinutes;
      }
    }

    return minutes / 60;
  }

  SolarPosition solarPosition(double lat, double lon, DateTime dateTime) {
    final dayOfYear = _dayOfYear(dateTime);
    final declination = solarDeclination(dayOfYear);
    final equation = equationOfTime(dayOfYear);
    final latitude = _degToRad(lat);
    final timezoneOffsetMinutes = dateTime.timeZoneOffset.inMinutes;
    final minutes = dateTime.hour * 60 + dateTime.minute + dateTime.second / 60;
    final trueSolarTime = (minutes + equation + 4 * lon - timezoneOffsetMinutes)
        .remainder(1440);
    final adjustedSolarTime = trueSolarTime < 0
        ? trueSolarTime + 1440
        : trueSolarTime;
    final hourAngle = _degToRad(adjustedSolarTime / 4 - 180);

    final sinElevation =
        math.sin(latitude) * math.sin(declination) +
        math.cos(latitude) * math.cos(declination) * math.cos(hourAngle);
    final elevation = math.asin(sinElevation.clamp(-1.0, 1.0));

    final azimuth = math.atan2(
      math.sin(hourAngle),
      math.cos(hourAngle) * math.sin(latitude) -
          math.tan(declination) * math.cos(latitude),
    );

    return SolarPosition(
      elevation: _radToDeg(elevation),
      azimuth: (_radToDeg(azimuth) + 180) % 360,
    );
  }

  double _degToRad(double degrees) => degrees * math.pi / 180;

  double _radToDeg(double radians) => radians * 180 / math.pi;

  int _dayOfYear(DateTime date) {
    final startOfYear = DateTime(date.year);
    return date.difference(startOfYear).inDays + 1;
  }

  DateTime _dateAtMinutes(DateTime date, double minutes) {
    final totalSeconds = (minutes * 60).round();
    final base = DateTime(date.year, date.month, date.day);
    return base.add(Duration(seconds: totalSeconds));
  }

  double _angularDifference(double a, double b) {
    final diff = (a - b).abs() % 360;
    return diff > 180 ? 360 - diff : diff;
  }
}

class SolarPosition {
  const SolarPosition({required this.elevation, required this.azimuth});

  final double elevation;
  final double azimuth;
}
