import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'models.dart';
import 'repository.dart';

class CatalogController extends ChangeNotifier {
  CatalogController(this.repository);

  final Repository repository;

  List<Restaurant> restaurants = [];
  List<Json> categories = [];
  bool loading = false;
  bool loaded = false;
  String? error;

  String query = '';
  int? categoryId;
  double? budget;
  double? distanceKm;
  double minRating = 0;
  bool openOnly = false;
  String sort = 'rating';
  String meal = 'all';

  Position? position;
  bool locating = false;

  Future<void> ensureLoaded() async {
    if (loaded || loading) return;
    await refresh();
  }

  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        repository.restaurants(),
        repository.categories(),
      ]);
      restaurants = results[0] as List<Restaurant>;
      categories = results[1] as List<Json>;
      loaded = true;
    } catch (_) {
      error = 'Chưa tải được danh sách quán. Kiểm tra kết nối rồi thử lại.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<({String? error, String? notice, bool canUseFallback})> locate() async {
    locating = true;
    notifyListeners();
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return (
          error:
              'Dịch vụ vị trí (GPS) trên máy đang tắt. Hãy bật Vị trí rồi thử lại.',
          notice: null,
          canUseFallback: true,
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return (
          error: 'Bạn chưa cấp quyền vị trí cho ứng dụng.',
          notice: null,
          canUseFallback: false,
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return (
          error: 'Quyền vị trí bị chặn. Mở Cài đặt ứng dụng để cấp lại quyền.',
          notice: null,
          canUseFallback: false,
        );
      }

      Position? resolved;
      if (defaultTargetPlatform == TargetPlatform.android) {
        try {
          resolved = await Geolocator.getCurrentPosition(
            locationSettings: AndroidSettings(
              accuracy: LocationAccuracy.medium,
              forceLocationManager: true,
              timeLimit: const Duration(seconds: 5),
            ),
          );
        } catch (_) {}
      }

      if (resolved == null) {
        try {
          resolved = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.medium,
              timeLimit: Duration(seconds: 6),
            ),
          );
        } catch (_) {}
      }

      resolved ??= await Geolocator.getLastKnownPosition();

      if (resolved != null) {
        final isEmulatorDefault =
            (resolved.latitude - 37.422).abs() < 0.05 &&
            (resolved.longitude - (-122.084)).abs() < 0.05;
        if (isEmulatorDefault) {
          useHoaLacCampusLocation();
          return (
            error: null,
            notice:
                'GPS máy ảo đang ở mặc định (Mỹ) — đã tự chuyển về ĐH FPT Hòa Lạc.',
            canUseFallback: false,
          );
        }
        position = resolved;
        return (error: null, notice: null, canUseFallback: false);
      }

      return (
        error:
            'Máy chưa có tín hiệu GPS (trên máy ảo Android, bấm "..." → Location → Set Location về Hòa Lạc).',
        notice: null,
        canUseFallback: true,
      );
    } catch (_) {
      return (
        error:
            'Chưa lấy được vị trí. Kiểm tra GPS hoặc dùng vị trí mẫu ĐH FPT Hòa Lạc.',
        notice: null,
        canUseFallback: true,
      );
    } finally {
      locating = false;
      notifyListeners();
    }
  }

  void useHoaLacCampusLocation() {
    position = Position(
      latitude: 21.0130,
      longitude: 105.5250,
      timestamp: DateTime.now(),
      accuracy: 50,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
    notifyListeners();
  }

  double distanceTo(Restaurant r) => position == null
      ? double.infinity
      : Geolocator.distanceBetween(
              position!.latitude,
              position!.longitude,
              r.latitude,
              r.longitude,
            ) /
            1000;

  Restaurant? findById(String id) {
    for (final r in restaurants) {
      if (r.id == id) return r;
    }
    return null;
  }

  int get activeFilterCount {
    var count = 0;
    if (budget != null) count++;
    if (minRating > 0) count++;
    if (meal != 'all') count++;
    if (distanceKm != null) count++;
    if (openOnly) count++;
    if (sort != 'rating') count++;
    return count;
  }

  bool get hasAnyCriteria =>
      query.trim().isNotEmpty || categoryId != null || activeFilterCount > 0;

  List<Restaurant> get filteredRestaurants {
    final now = DateTime.now();
    var visible = RestaurantFilter(
      query: query,
      categoryId: categoryId,
      budget: budget,
      minRating: minRating,
      openOnly: openOnly,
    ).apply(restaurants, now);

    visible = visible
        .where(
          (r) =>
              (meal == 'all' ||
                  (r.data['meal_periods'] as List? ?? []).contains(meal) ||
                  (r.data['meal_periods'] as List? ?? []).contains('all_day')) &&
              (distanceKm == null || distanceTo(r) <= distanceKm!),
        )
        .toList();

    visible.sort(
      (a, b) => switch (sort) {
        'price' => a.minPrice.compareTo(b.minPrice),
        'price_desc' => b.maxPrice.compareTo(a.maxPrice),
        'distance' => distanceTo(a).compareTo(distanceTo(b)),
        'reviews' => number(
          b.data['total_reviews'],
        ).compareTo(number(a.data['total_reviews'])),
        'views' => number(
          b.data['view_count'],
        ).compareTo(number(a.data['view_count'])),
        'newest' => '${b.data['created_at']}'.compareTo(
          '${a.data['created_at']}',
        ),
        'value' => (b.rating / (b.minPrice > 0 ? b.minPrice : 1)).compareTo(
          a.rating / (a.minPrice > 0 ? a.minPrice : 1),
        ),
        _ => b.rating.compareTo(a.rating),
      },
    );
    return visible;
  }

  List<({Restaurant restaurant, Json dish})> get filteredDishes {
    final text = normalizeSearch(query.trim());
    final results = <({Restaurant restaurant, Json dish})>[];
    for (final r in filteredRestaurants) {
      for (final d in r.dishes) {
        if (d['is_available'] == false) continue;
        final dishText = normalizeSearch(
          '${d['name']} ${d['description'] ?? ''}',
        );
        if (text.isEmpty ||
            dishText.contains(text) ||
            normalizeSearch(r.name).contains(text)) {
          results.add((restaurant: r, dish: d));
        }
      }
    }
    return results;
  }

  void setQuery(String value) {
    if (query == value) return;
    query = value;
    notifyListeners();
  }

  void setCategory(int? id) {
    categoryId = id;
    notifyListeners();
  }

  void toggleOpenOnly() {
    openOnly = !openOnly;
    notifyListeners();
  }

  void toggleMinRating4() {
    minRating = minRating >= 4.0 ? 0 : 4.0;
    notifyListeners();
  }

  void applyFilters({
    double? budget,
    required double minRating,
    required String meal,
    required String sort,
    double? distanceKm,
    required bool openOnly,
  }) {
    this.budget = budget;
    this.minRating = minRating;
    this.meal = meal;
    this.sort = sort;
    this.distanceKm = distanceKm;
    this.openOnly = openOnly;
    notifyListeners();
  }

  void resetFilters() {
    categoryId = null;
    budget = null;
    distanceKm = null;
    minRating = 0;
    openOnly = false;
    sort = 'rating';
    meal = 'all';
    notifyListeners();
  }
}
