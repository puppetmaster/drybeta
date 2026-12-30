import 'dart:math' as math;

/// Borne une note entre 0 et 10.
double clampScore(double value) => value.clamp(0, 10).toDouble();

double degToRad(double degrees) => degrees * math.pi / 180;

/// Écart entre deux azimuts, de 0 à 180°.
double angularDifference(double a, double b) {
  final diff = (a - b).abs() % 360;
  return diff > 180 ? 360 - diff : diff;
}

/// Interpolation linéaire par paliers ; [points] : (x, y), x croissants.
double interpolate(double value, List<(double, double)> points) {
  if (value <= points.first.$1) return points.first.$2;
  for (var i = 1; i < points.length; i++) {
    final (x0, y0) = points[i - 1];
    final (x1, y1) = points[i];
    if (value <= x1) return y0 + (y1 - y0) * (value - x0) / (x1 - x0);
  }
  return points.last.$2;
}

/// Pression de vapeur saturante (kPa), formule de Magnus-Tetens.
double saturationPressure(double temp) =>
    0.6108 * math.exp(17.625 * temp / (243.04 + temp));

/// Point de rosée (°C), formule de Magnus-Tetens.
double dewPoint(double tempAir, double humidity) {
  final bounded = humidity.clamp(1, 100).toDouble();
  final gamma = math.log(bounded / 100) + 17.625 * tempAir / (243.04 + tempAir);
  return 243.04 * gamma / (17.625 - gamma);
}
