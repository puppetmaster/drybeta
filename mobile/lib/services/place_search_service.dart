import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class PlaceSearchResult {
  const PlaceSearchResult({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.admin1,
    this.country,
  });

  final String name;
  final double latitude;
  final double longitude;
  final String? admin1;
  final String? country;

  String get subtitle {
    final parts = <String>[
      if (admin1 != null && admin1!.isNotEmpty) admin1!,
      if (country != null && country!.isNotEmpty) country!,
    ];
    return parts.join(', ');
  }
}

class PlaceSearchService {
  PlaceSearchService({
    http.Client? client,
    Duration timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client(),
       _timeout = timeout;

  static const String _baseUrl =
      'https://geocoding-api.open-meteo.com/v1/search';

  final http.Client _client;
  final Duration _timeout;

  Future<List<PlaceSearchResult>> search(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) {
      return const <PlaceSearchResult>[];
    }

    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: <String, String>{
        'name': trimmedQuery,
        'count': '8',
        'language': 'fr',
        'format': 'json',
      },
    );

    try {
      return await _performSearch(uri);
    } on TimeoutException {
      throw const PlaceSearchException.network();
    } on http.ClientException {
      throw const PlaceSearchException.network();
    } on FormatException {
      throw const PlaceSearchException.invalidResponse();
    } on TypeError {
      throw const PlaceSearchException.invalidResponse();
    }
  }

  Future<List<PlaceSearchResult>> _performSearch(Uri uri) async {
    final response = await _client.get(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      throw PlaceSearchException.http(response.statusCode);
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final results = json['results'] as List<dynamic>? ?? const <dynamic>[];

    return results
        .whereType<Map<String, dynamic>>()
        .map(_parseResult)
        .toList(growable: false);
  }

  PlaceSearchResult _parseResult(Map<String, dynamic> json) {
    return PlaceSearchResult(
      name: json['name'] as String? ?? 'Lieu inconnu',
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      admin1: json['admin1'] as String?,
      country: json['country'] as String?,
    );
  }
}

class PlaceSearchException implements Exception {
  const PlaceSearchException._(this.message);

  const PlaceSearchException.network()
    : this._('Impossible de contacter le service de recherche de lieux.');

  const PlaceSearchException.invalidResponse()
    : this._('Le service de recherche a renvoyé une réponse invalide.');

  PlaceSearchException.http(int statusCode)
    : this._('Le service de recherche a répondu avec le code $statusCode.');

  final String message;
}
