import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/study_place.dart';

class PlacesApiException implements Exception {
  const PlacesApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class _ProviderDiagnostics {
  bool anySocketError = false;
  PlacesApiException? lastError;
}

class PlacesService {
  PlacesService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _overpassEndpoints = <String>[
    'https://overpass.private.coffee/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass-api.de/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  ];

  static const _userAgent =
      'BeatTheScroll-CITE2026/1.0 (https://github.com/beat-the-scroll)';

  Future<List<StudyPlace>> fetchNearbyStudyPlaces({
    required double lat,
    required double lon,
    StudyPlaceCategory category = StudyPlaceCategory.all,
    int radiusMeters = 8000,
  }) async {
    final diag = _ProviderDiagnostics();

    // Launch Overpass mirror race and resilient Photon search in parallel so
    // overloaded Overpass mirrors never stall results by 18+ seconds.
    final overpassFuture = _fetchFirstOverpassSuccess(
      lat: lat,
      lon: lon,
      category: category,
      radiusMeters: radiusMeters,
      diag: diag,
    );
    final photonFuture = _fetchFromPhotonFallback(
      lat: lat,
      lon: lon,
      category: category,
      diag: diag,
    );

    final photonPlaces = await photonFuture;

    List<StudyPlace> overpassPlaces = const [];
    if (photonPlaces.isNotEmpty) {
      // Give fast Overpass mirrors a short grace window for rich tags (Wi-Fi/hours),
      // then return Photon results without keeping the student waiting.
      overpassPlaces = await overpassFuture.timeout(
        const Duration(milliseconds: 1500),
        onTimeout: () => const [],
      );
    } else {
      overpassPlaces = await overpassFuture.timeout(
        const Duration(seconds: 5),
        onTimeout: () => const [],
      );
    }

    final merged = _mergePlaces(overpassPlaces, photonPlaces);
    if (merged.isNotEmpty) return merged;

    // Fallback: polite sequential Nominatim search if both Overpass and Photon
    // came back empty or errored out.
    final nominatimPlaces = await _fetchFromNominatimFallback(
      lat: lat,
      lon: lon,
      category: category,
      diag: diag,
    );
    if (nominatimPlaces.isNotEmpty) return nominatimPlaces;

    if (diag.anySocketError && !(await _hasInternetAccess())) {
      throw const PlacesApiException(
        'No internet connection. Connect to Wi-Fi or mobile data to load nearby study spots.',
      );
    }

    if (diag.lastError != null) throw diag.lastError!;
    throw const PlacesApiException(
      'Places service is temporarily busy. Tap Try Again in a moment.',
    );
  }

  List<StudyPlace> _mergePlaces(
    List<StudyPlace> primary,
    List<StudyPlace> secondary,
  ) {
    if (primary.isEmpty) return secondary;
    if (secondary.isEmpty) return primary;

    final result = <StudyPlace>[...primary];
    final seenIds = primary.map((p) => p.id).toSet();
    final seenNames = primary.map((p) => p.name.trim().toLowerCase()).toSet();

    for (final place in secondary) {
      final normName = place.name.trim().toLowerCase();
      if (!seenIds.add(place.id) || seenNames.contains(normName)) {
        continue;
      }
      seenNames.add(normName);
      result.add(place);
    }

    result.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return result;
  }

  Future<List<StudyPlace>> _fetchFirstOverpassSuccess({
    required double lat,
    required double lon,
    required StudyPlaceCategory category,
    required int radiusMeters,
    required _ProviderDiagnostics diag,
  }) {
    final query = _buildOverpassQuery(
      lat: lat,
      lon: lon,
      category: category,
      radiusMeters: radiusMeters,
    );
    final completer = Completer<List<StudyPlace>>();
    var pending = _overpassEndpoints.length;

    for (final endpoint in _overpassEndpoints) {
      () async {
        try {
          final response = await _client
              .post(
                Uri.parse(endpoint),
                headers: const {
                  'Content-Type': 'application/x-www-form-urlencoded',
                  'User-Agent': _userAgent,
                },
                body: {'data': query},
              )
              .timeout(const Duration(seconds: 5));

          if (response.statusCode == 200) {
            final results = _parseOverpassJson(
              response.body,
              userLat: lat,
              userLon: lon,
            );
            if (results.isNotEmpty && !completer.isCompleted) {
              completer.complete(results);
            }
          } else if (response.statusCode == 429 || response.statusCode >= 500) {
            diag.lastError ??= PlacesApiException(
              'Places server is busy (HTTP ${response.statusCode}). Please retry.',
            );
          }
        } on SocketException {
          diag.anySocketError = true;
          diag.lastError ??= const PlacesApiException(
            'Could not reach Places server. Check your internet and try again.',
          );
        } on http.ClientException {
          diag.anySocketError = true;
          diag.lastError ??= const PlacesApiException(
            'Places connection was interrupted. Tap Try Again.',
          );
        } on TimeoutException {
          diag.lastError ??= const PlacesApiException(
            'Places search timed out. Pull down or tap Try Again.',
          );
        } on FormatException {
          diag.lastError ??= const PlacesApiException(
            'Received unexpected data from Places API.',
          );
        } catch (_) {
          diag.lastError ??= const PlacesApiException(
            'Unable to load nearby study spots right now.',
          );
        } finally {
          pending -= 1;
          if (pending == 0 && !completer.isCompleted) {
            completer.complete(const []);
          }
        }
      }();
    }

    return completer.future;
  }

  Future<bool> _hasInternetAccess() async {
    for (final host in const ['google.com', 'one.one.one.one']) {
      try {
        final lookup = await InternetAddress.lookup(host)
            .timeout(const Duration(seconds: 3));
        if (lookup.isNotEmpty && lookup.first.rawAddress.isNotEmpty) {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  Future<List<StudyPlace>> _fetchFromPhotonFallback({
    required double lat,
    required double lon,
    required StudyPlaceCategory category,
    required _ProviderDiagnostics diag,
  }) async {
    const delta = 0.14;
    final bbox =
        '${lon - delta},${lat - delta},${lon + delta},${lat + delta}';

    final queries = <(String q, StudyPlaceCategory cat)>[
      if (category == StudyPlaceCategory.all ||
          category == StudyPlaceCategory.library)
        ('library', StudyPlaceCategory.library),
      if (category == StudyPlaceCategory.all ||
          category == StudyPlaceCategory.studyCentre)
        ('university', StudyPlaceCategory.studyCentre),
      if (category == StudyPlaceCategory.all ||
          category == StudyPlaceCategory.cafe)
        ('cafe', StudyPlaceCategory.cafe),
    ];

    final seenIds = <String>{};
    final places = <StudyPlace>[];

    // Query each category independently so a single timeout never discards
    // valid responses from the remaining categories.
    await Future.wait(
      queries.map((entry) async {
        try {
          final uri = Uri.https('photon.komoot.io', '/api/', {
            'q': entry.$1,
            'lat': '$lat',
            'lon': '$lon',
            'bbox': bbox,
            'lang': 'en',
            'limit': '15',
          });
          final res = await _client
              .get(uri, headers: const {'User-Agent': _userAgent})
              .timeout(const Duration(seconds: 5));
          if (res.statusCode != 200) return;

          final decoded = jsonDecode(res.body) as Map<String, dynamic>;
          final features = decoded['features'] as List<dynamic>? ?? const [];
          for (final raw in features) {
            if (raw is! Map<String, dynamic>) continue;
            final place = StudyPlace.fromPhotonFeature(
              raw,
              userLat: lat,
              userLon: lon,
              fallbackCategory: entry.$2,
            );
            if (place == null || !seenIds.add(place.id)) continue;
            places.add(place);
          }
        } on SocketException {
          diag.anySocketError = true;
        } on http.ClientException {
          diag.anySocketError = true;
        } on TimeoutException {
          diag.lastError ??= const PlacesApiException(
            'Places search timed out. Pull down or tap Try Again.',
          );
        } catch (_) {}
      }),
    );

    places.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return places;
  }

  Future<List<StudyPlace>> _fetchFromNominatimFallback({
    required double lat,
    required double lon,
    required StudyPlaceCategory category,
    required _ProviderDiagnostics diag,
  }) async {
    const delta = 0.14;
    final viewbox =
        '${lon - delta},${lat - delta},${lon + delta},${lat + delta}';

    final queries = <(String q, StudyPlaceCategory cat)>[
      if (category == StudyPlaceCategory.all ||
          category == StudyPlaceCategory.library)
        ('library', StudyPlaceCategory.library),
      if (category == StudyPlaceCategory.all ||
          category == StudyPlaceCategory.studyCentre)
        ('university', StudyPlaceCategory.studyCentre),
      if (category == StudyPlaceCategory.all ||
          category == StudyPlaceCategory.cafe)
        ('cafe', StudyPlaceCategory.cafe),
    ];

    final seenIds = <String>{};
    final places = <StudyPlace>[];

    // Query sequentially to respect Nominatim rate limits.
    for (final entry in queries) {
      try {
        final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
          'q': entry.$1,
          'format': 'jsonv2',
          'addressdetails': '1',
          'accept-language': 'en',
          'viewbox': viewbox,
          'bounded': '1',
          'limit': '12',
        });
        final res = await _client
            .get(uri, headers: const {'User-Agent': _userAgent})
            .timeout(const Duration(seconds: 5));
        if (res.statusCode != 200) continue;

        final list = jsonDecode(res.body) as List<dynamic>;
        for (final raw in list) {
          if (raw is! Map<String, dynamic>) continue;
          final place = StudyPlace.fromNominatimJson(
            raw,
            userLat: lat,
            userLon: lon,
            fallbackCategory: entry.$2,
          );
          if (place == null || !seenIds.add(place.id)) continue;
          places.add(place);
        }
      } on SocketException {
        diag.anySocketError = true;
      } on http.ClientException {
        diag.anySocketError = true;
      } on TimeoutException {
        diag.lastError ??= const PlacesApiException(
          'Places search timed out. Pull down or tap Try Again.',
        );
      } catch (_) {}
    }

    places.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return places;
  }

  String _buildOverpassQuery({
    required double lat,
    required double lon,
    required StudyPlaceCategory category,
    required int radiusMeters,
  }) {
    final clauses = <String>[];
    if (category == StudyPlaceCategory.all ||
        category == StudyPlaceCategory.library) {
      clauses.add('nwr["amenity"="library"](around:$radiusMeters,$lat,$lon);');
    }
    if (category == StudyPlaceCategory.all ||
        category == StudyPlaceCategory.studyCentre) {
      clauses.add('nwr["amenity"="university"](around:$radiusMeters,$lat,$lon);');
      clauses.add('nwr["amenity"="college"](around:$radiusMeters,$lat,$lon);');
      clauses.add(
        'nwr["amenity"="coworking_space"](around:$radiusMeters,$lat,$lon);',
      );
      clauses.add(
        'nwr["amenity"="community_centre"](around:$radiusMeters,$lat,$lon);',
      );
      clauses.add('nwr["office"="coworking"](around:$radiusMeters,$lat,$lon);');
    }
    if (category == StudyPlaceCategory.all ||
        category == StudyPlaceCategory.cafe) {
      clauses.add('nwr["amenity"="cafe"](around:$radiusMeters,$lat,$lon);');
    }

    return '''
[out:json][timeout:5];
(
  ${clauses.join('\n  ')}
);
out center 40;
''';
  }

  List<StudyPlace> _parseOverpassJson(
    String body, {
    required double userLat,
    required double userLon,
  }) {
    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final elements = decoded['elements'] as List<dynamic>? ?? const [];

    final seenIds = <String>{};
    final places = <StudyPlace>[];

    for (final raw in elements) {
      if (raw is! Map<String, dynamic>) continue;
      final place = StudyPlace.fromOverpassElement(
        raw,
        userLat: userLat,
        userLon: userLon,
      );
      if (place == null || !seenIds.add(place.id)) continue;
      places.add(place);
    }

    places.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return places;
  }
}
