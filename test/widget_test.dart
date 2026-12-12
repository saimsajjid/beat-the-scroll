import 'dart:convert';
import 'package:beat_the_scroll/core/formatters.dart';
import 'package:beat_the_scroll/core/haversine.dart';
import 'package:beat_the_scroll/main.dart';
import 'package:beat_the_scroll/models/focus_session.dart';
import 'package:beat_the_scroll/models/study_place.dart';
import 'package:beat_the_scroll/services/places_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('Haversine distance calculates ~0 km for identical points', () {
    final km = calculateHaversineKm(
      startLat: 33.6518,
      startLon: 73.1566,
      endLat: 33.6518,
      endLon: 73.1566,
    );
    expect(km, closeTo(0.0, 0.001));
    expect(formatDistanceKm(0.42), '420 m');
    expect(formatDistanceKm(2.34), '2.3 km');
  });

  test('Overpass JSON element parses study place and calculates distance', () {
    final place = StudyPlace.fromOverpassElement(
      {
        'type': 'node',
        'id': 12345,
        'lat': 33.6550,
        'lon': 73.1600,
        'tags': {
          'name': 'Junaid Zaidi Library',
          'amenity': 'library',
          'addr:street': 'Park Road',
          'addr:city': 'Islamabad',
          'internet_access': 'wlan',
        },
      },
      userLat: 33.6518,
      userLon: 73.1566,
    );

    expect(place, isNotNull);
    expect(place!.name, 'Junaid Zaidi Library');
    expect(place.category, StudyPlaceCategory.library);
    expect(place.address, 'Park Road, Islamabad');
    expect(place.hasWifi, isTrue);
    expect(place.distanceKm, greaterThan(0.2));
  });

  test('Photon GeoJSON feature parses fallback study place', () {
    final place = StudyPlace.fromPhotonFeature(
      {
        'type': 'Feature',
        'properties': {
          'osm_type': 'N',
          'osm_id': 999,
          'osm_key': 'amenity',
          'osm_value': 'cafe',
          'name': 'Quiet Roast Cafe',
          'street': 'Jinnah Avenue',
          'city': 'Islamabad',
        },
        'geometry': {
          'type': 'Point',
          'coordinates': [73.1600, 33.6550],
        },
      },
      userLat: 33.6518,
      userLon: 73.1566,
    );

    expect(place, isNotNull);
    expect(place!.name, 'Quiet Roast Cafe');
    expect(place.category, StudyPlaceCategory.cafe);
    expect(place.address, 'Jinnah Avenue, Islamabad');
  });

  test('Nominatim JSON parses fallback library with English address', () {
    final place = StudyPlace.fromNominatimJson(
      {
        'place_id': 4242,
        'name': 'National Library',
        'lat': '33.7267',
        'lon': '73.1016',
        'type': 'library',
        'address': {
          'road': 'Constitution Avenue',
          'suburb': 'G-5',
          'city': 'Islamabad',
        },
      },
      userLat: 33.6518,
      userLon: 73.1566,
      fallbackCategory: StudyPlaceCategory.library,
    );

    expect(place, isNotNull);
    expect(place!.name, 'National Library');
    expect(place.category, StudyPlaceCategory.library);
    expect(place.address, 'Constitution Avenue, G-5, Islamabad');
  });

  test('FocusSession points scale properly and clock formats safely', () {
    expect(FocusSession.calculatePoints(1), 10);
    expect(FocusSession.calculatePoints(25), 50);
    expect(FocusSession.calculatePoints(45), 90);
    expect(FocusSession.calculatePoints(60), 120);
    expect(formatClockSeconds(1500), '25:00');
    expect(formatClockSeconds(65), '01:05');
  });

  test('StringX hides missing and literal null values', () {
    const String? missing = null;
    expect(missing.orPlaceholder('Student'), 'Student');
    expect('null'.orPlaceholder(), '-');
    expect('  '.isUsable, isFalse);
    expect('Asadullah'.isUsable, isTrue);
  });

  test('PlacesService recovers via Photon when Overpass mirrors fail and one category errors',
      () async {
    final mockClient = MockClient((request) async {
      if (request.url.host.contains('overpass') ||
          request.url.host.contains('maps.mail.ru')) {
        return http.Response('Gateway Timeout', 504);
      }
      if (request.url.host == 'photon.komoot.io') {
        final q = request.url.queryParameters['q'];
        if (q == 'cafe') {
          return http.Response('Too Many Requests', 429);
        }
        return http.Response(
          jsonEncode({
            'type': 'FeatureCollection',
            'features': [
              {
                'type': 'Feature',
                'properties': {
                  'osm_type': 'N',
                  'osm_id': q == 'library' ? 101 : 202,
                  'osm_key': 'amenity',
                  'osm_value': q == 'library' ? 'library' : 'university',
                  'name': q == 'library' ? 'COMSATS Library' : 'COMSATS Campus',
                  'city': 'Abbottabad',
                },
                'geometry': {
                  'type': 'Point',
                  'coordinates': [73.245, 34.198],
                },
              },
            ],
          }),
          200,
        );
      }
      return http.Response('[]', 200);
    });

    final service = PlacesService(client: mockClient);
    final places = await service.fetchNearbyStudyPlaces(
      lat: 34.197,
      lon: 73.243,
    );

    expect(places.length, 2);
    expect(places.map((p) => p.name), containsAll(['COMSATS Library', 'COMSATS Campus']));
  });

  testWidgets('BeatTheScrollApp renders setup fallback safely without Firebase',
      (tester) async {
    await tester.pumpWidget(
      const BeatTheScrollApp(firebaseInitError: 'Missing google-services.json'),
    );
    expect(find.text('Firebase setup needed'), findsOneWidget);
  });
}
