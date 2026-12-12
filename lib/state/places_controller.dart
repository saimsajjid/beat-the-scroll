import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/haversine.dart';
import '../models/place_review.dart';
import '../models/study_place.dart';
import '../services/firestore_service.dart';
import '../services/location_service.dart';
import '../services/places_service.dart';

class PlacesController extends ChangeNotifier {
  PlacesController({
    required this._locationService,
    required this._placesService,
    required this._firestoreService,
  });

  final LocationService _locationService;
  final PlacesService _placesService;
  final FirestoreService _firestoreService;

  StreamSubscription<List<StudyPlace>>? _favouritesSub;
  Timer? _searchDebounce;

  String? _uid;
  double? _userLat;
  double? _userLon;

  List<StudyPlace> _allPlaces = [];
  List<StudyPlace> _favourites = [];
  StudyPlaceCategory _selectedCategory = StudyPlaceCategory.all;
  String _searchQuery = '';

  bool _isLoading = false;
  String? _errorMessage;
  LocationFailureKind? _locationFailureKind;
  bool _hasLoadedOnce = false;

  double? get userLat => _userLat;
  double? get userLon => _userLon;
  StudyPlaceCategory get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  LocationFailureKind? get locationFailureKind => _locationFailureKind;
  bool get hasLoadedOnce => _hasLoadedOnce;
  List<StudyPlace> get favourites => _favourites;

  Set<String> get favouriteIds => _favourites.map((p) => p.id).toSet();

  List<StudyPlace> get filteredPlaces {
    final q = _searchQuery.trim().toLowerCase();
    return _allPlaces.where((place) {
      if (_selectedCategory != StudyPlaceCategory.all &&
          place.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return place.name.toLowerCase().contains(q) ||
          place.address.toLowerCase().contains(q) ||
          place.category.label.toLowerCase().contains(q);
    }).toList();
  }

  void bindUser(String? uid) {
    if (_uid == uid) return;
    _uid = uid;
    _favouritesSub?.cancel();
    _favourites = [];
    if (uid != null) {
      _favouritesSub = _firestoreService.watchFavourites(uid).listen((items) {
        _favourites = _withUpdatedDistances(items);
        notifyListeners();
      });
    }
    notifyListeners();
  }

  List<StudyPlace> _withUpdatedDistances(List<StudyPlace> items) {
    if (_userLat == null || _userLon == null) return items;
    return items.map((place) {
      final km = calculateHaversineKm(
        startLat: _userLat!,
        startLon: _userLon!,
        endLat: place.lat,
        endLon: place.lon,
      );
      return place.copyWith(distanceKm: km);
    }).toList();
  }

  Future<void> loadNearbyPlaces({bool forceRefresh = false}) async {
    if (_isLoading) return;
    if (_hasLoadedOnce && !forceRefresh && _allPlaces.isNotEmpty) return;

    _isLoading = true;
    _errorMessage = null;
    _locationFailureKind = null;
    notifyListeners();

    try {
      double lat;
      double lon;
      try {
        final pos = await _locationService.getCurrentPosition(
          preferFresh: forceRefresh,
        );
        lat = pos.latitude;
        lon = pos.longitude;
        _userLat = lat;
        _userLon = lon;
        _favourites = _withUpdatedDistances(_favourites);
      } on LocationFailure catch (e) {
        if (e.kind == LocationFailureKind.timeoutOrUnavailable &&
            _userLat != null &&
            _userLon != null) {
          lat = _userLat!;
          lon = _userLon!;
        } else {
          rethrow;
        }
      }

      final fetched = await _placesService.fetchNearbyStudyPlaces(
        lat: lat,
        lon: lon,
        category: StudyPlaceCategory.all,
      );
      _allPlaces = fetched;
      _hasLoadedOnce = true;
    } on LocationFailure catch (e) {
      _locationFailureKind = e.kind;
      _errorMessage = e.message;
    } on PlacesApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Something went wrong while loading nearby study spots.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void selectCategory(StudyPlaceCategory category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    notifyListeners();
    if (_allPlaces.isEmpty && !_isLoading) {
      loadNearbyPlaces(forceRefresh: true);
    }
  }

  void updateSearchQuery(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      _searchQuery = query;
      notifyListeners();
    });
  }

  void clearSearchQuery() {
    _searchDebounce?.cancel();
    _searchQuery = '';
    notifyListeners();
  }

  bool isFavourite(String placeId) => favouriteIds.contains(placeId);

  Future<void> toggleFavourite(StudyPlace place) async {
    final uid = _uid;
    if (uid == null) return;
    if (isFavourite(place.id)) {
      await _firestoreService.removeFavourite(uid: uid, placeId: place.id);
    } else {
      await _firestoreService.addFavourite(uid: uid, place: place);
    }
  }

  Stream<List<PlaceReview>> watchPlaceReviews(String placeId) {
    return _firestoreService.watchPlaceReviews(placeId);
  }

  Future<void> submitReview({
    required StudyPlace place,
    required String authorName,
    required int rating,
    required String comment,
  }) async {
    final uid = _uid;
    if (uid == null) {
      throw StateError('Sign in to submit a review.');
    }
    await _firestoreService.submitReview(
      placeId: place.id,
      placeName: place.name,
      uid: uid,
      authorName: authorName,
      rating: rating,
      comment: comment,
    );
  }

  Future<void> openLocationSettings() => _locationService.openLocationSettings();

  Future<void> openAppSettings() => _locationService.openAppSettings();

  @override
  void dispose() {
    _favouritesSub?.cancel();
    _searchDebounce?.cancel();
    super.dispose();
  }
}
