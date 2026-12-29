import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/weather.dart';

// Hiérarchie : dangerous > wet > poor > fair > good > excellent
Color getRatingColor(String rating) {
  switch (rating) {
    case 'excellent':
      return const Color(0xFF28A055);
    case 'good':
      return const Color(0xFFBE8A08);
    case 'fair':
      return const Color(0xFFC86018);
    case 'poor':
      return const Color(0xFFC83018);
    case 'dangerous':
      return const Color(0xFFA01414);
    case 'wet':
      return const Color(0xFF2468B0);
    default:
      return Colors.grey;
  }
}

String getRatingLabel(String rating) {
  switch (rating) {
    case 'excellent':
      return '🟢 Excellent';
    case 'good':
      return '🟡 Bon';
    case 'fair':
      return '🟠 Acceptable';
    case 'poor':
      return '🔴 Médiocre';
    case 'dangerous':
      return '⛔ Dangereux';
    case 'wet':
      return '🌧️ Mouillé';
    default:
      return 'Inconnu';
  }
}

String getRatingText(String rating) {
  switch (rating) {
    case 'excellent':
      return 'Excellent';
    case 'good':
      return 'Bon';
    case 'fair':
      return 'Acceptable';
    case 'poor':
      return 'Médiocre';
    case 'dangerous':
      return 'Dangereux';
    case 'wet':
      return 'Mouillé';
    default:
      return 'Inconnu';
  }
}

String getRatingEmoji(String rating) {
  switch (rating) {
    case 'excellent':
      return '🟢';
    case 'good':
      return '🟡';
    case 'fair':
      return '🟠';
    case 'poor':
      return '🔴';
    case 'dangerous':
      return '⛔';
    case 'wet':
      return '🌧️';
    default:
      return '❓';
  }
}

// Détermine le rating à partir du score numérique CCS [0–10]
String ratingFromScore(double score) {
  if (score >= 8.0) return 'excellent';
  if (score >= 6.0) return 'good';
  if (score >= 4.0) return 'fair';
  if (score >= 2.0) return 'poor';
  return 'dangerous';
}

// Libellé du type de roche pour l'affichage
String rockTypeLabel(String rockType) {
  const labels = {
    'limestone': 'calcaire',
    'granite': 'granit',
    'sandstone': 'grès',
    'gneiss': 'gneiss',
    'basalt': 'basalte',
  };
  return labels[rockType] ?? rockType;
}

// Libellé de l'exposition au vent
String windExposureLabel(String exposure) {
  const labels = {
    'sheltered': 'abrité',
    'moderate': 'modéré',
    'exposed': 'exposé',
  };
  return labels[exposure] ?? exposure;
}

IconData getWeatherIconFromWeather(WeatherData weather) {
  if (weather.thunderstormProbability > 30) {
    return Icons.thunderstorm;
  }
  if (weather.currentPrecipitation > 0.1) {
    return Icons.grain;
  }
  if (weather.precipitationProbability > 60) {
    return Icons.shower;
  }
  if (weather.directRadiation > 400) {
    return Icons.wb_sunny;
  }
  if (weather.directRadiation > 120) {
    return Icons.cloud_queue;
  }
  return Icons.cloud;
}

String getWeatherLabelFromWeather(WeatherData weather) {
  if (weather.thunderstormProbability > 30) {
    return 'Risque orageux';
  }
  if (weather.currentPrecipitation > 0.1) {
    return 'Pluie en cours';
  }
  if (weather.precipitationProbability > 60) {
    return 'Risque de pluie';
  }
  if (weather.directRadiation > 400) {
    return 'Bien ensoleille';
  }
  if (weather.directRadiation > 120) {
    return 'Eclaircies';
  }
  return 'Ciel variable';
}
