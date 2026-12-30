import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

/// Position refusée ou introuvable ; [message] est destiné au grimpeur.
class LocationException implements Exception {
  const LocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Lit la position par la localisation intégrée à Android, sans les services
/// Google (voir `Locator.kt`). Les autres plateformes n'ont pas ce code.
class LocationService {
  static const MethodChannel channel = MethodChannel('drybeta/location');

  static const Map<String, String> _messages = <String, String>{
    'disabled': 'La localisation est désactivée sur l’appareil.',
    'denied':
        'Autorise la localisation pour la météo et les sites autour de toi.',
    'blocked': 'La localisation est bloquée. Active-la dans les réglages.',
  };

  static const String _unavailable =
      'Impossible de récupérer la position actuelle.';

  Future<LatLng>? _pending;

  /// Deux appels simultanés partagent la même demande.
  Future<LatLng> currentPosition() =>
      _pending ??= _read().whenComplete(() => _pending = null);

  Future<LatLng> _read() async {
    try {
      final position = await channel.invokeMapMethod<String, double>(
        'getCurrentPosition',
      );
      return LatLng(position!['latitude']!, position['longitude']!);
    } on PlatformException catch (e) {
      throw LocationException(_messages[e.code] ?? _unavailable);
    } on MissingPluginException {
      throw const LocationException(_unavailable);
    }
  }
}
