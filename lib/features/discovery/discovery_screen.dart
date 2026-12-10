import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/widgets.dart';
import '../restaurants/restaurant_screen.dart';

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({super.key, this.map = false});
  final bool map;
  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  late Future<(List<Restaurant>, List<Json>)> future;
  final search = TextEditingController();
  final mapController = MapController();
  bool mapReady = false;
  int? category;
  double? budget, distanceKm;
  double rating = 0;
  bool open = false, dishesOnly = false, locating = false;
  String sort = 'rating', meal = 'all';
  Position? position;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    final repo = context.read<Repository>();
    future = (() async =>
        (await repo.restaurants(), await repo.categories()))();
  }

  @override
  void dispose() {
    search.dispose();
    mapController.dispose();
    super.dispose();
  }

  Future<void> locate() async {
    setState(() => locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Location disabled');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('Location denied');
      }
      final value = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (mounted) {
        setState(() => position = value);
        if (widget.map && mapReady) {
          mapController.move(LatLng(value.latitude, value.longitude), 14);
        }
      }
    } catch (_) {
      if (mounted) {
        message(
          context,
          'Chưa lấy được vị trí. Bật định vị và cấp quyền trong cài đặt ứng dụng.',
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  double distance(Restaurant r) => position == null
      ? double.infinity
      : Geolocator.distanceBetween(
              position!.latitude,
              position!.longitude,
              r.latitude,
              r.longitude,
            ) /
            1000;
  @override
  Widget build(BuildContext context) => AsyncPanel(
    future: future,
    retry: () => setState(load),
    builder: (data) {
      var visible = RestaurantFilter(
        query: search.text,
        categoryId: category,
        budget: budget,
        minRating: rating,
        openOnly: open,
      ).apply(data.$1, DateTime.now());
      visible = visible
          .where(
            (r) =>
                (meal == 'all' ||
                    (r.data['meal_periods'] as List? ?? []).contains(meal) ||
                    (r.data['meal_periods'] as List? ?? []).contains(
                      'all_day',
                    )) &&
                (distanceKm == null || distance(r) <= distanceKm!),
          )
          .toList();
      visible.sort(
        (a, b) => switch (sort) {
          'price' => a.minPrice.compareTo(b.minPrice),
          'price_desc' => b.maxPrice.compareTo(a.maxPrice),
          'distance' => distance(a).compareTo(distance(b)),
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
      final dishResults = <({Restaurant restaurant, Json dish})>[];
      for (final r in visible) {
        for (final d in r.dishes) {
          if (d['is_available'] != false &&
              normalizeSearch('${d['name']} ${d['description'] ?? ''}')
                  .contains(normalizeSearch(search.text.trim()))) {
            dishResults.add((restaurant: r, dish: d));
          }
        }
      }
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Tìm quán, món ăn, địa chỉ…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Xóa tìm kiếm',
                        onPressed: () => setState(search.clear),
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 60,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Tất cả'),
                    selected: category == null,
                    onSelected: (_) => setState(() => category = null),
                  ),
                ),
                for (final c in data.$2.where((c) => c['is_active'] != false))
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${c['icon'] ?? ''} ${c['name']}'),
                      selected: category == c['id'],
                      onSelected: (_) =>
                          setState(() => category = c['id'] as int),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${visible.length} quán phù hợp',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                if (!widget.map)
                  TextButton(
                    onPressed: () => setState(() => dishesOnly = !dishesOnly),
                    child: Text(dishesOnly ? 'Xem quán' : 'Xem món'),
                  ),
                IconButton(
                  tooltip: locating ? 'Đang định vị' : 'Dùng vị trí của tôi',
                  onPressed: locating ? null : locate,
                  icon: Icon(
                    position == null ? Icons.my_location : Icons.location_on,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => filters(data.$2),
                  icon: const Icon(Icons.tune),
                  label: const Text('Bộ lọc'),
                ),
              ],
            ),
          ),
          Expanded(
            child: widget.map
                ? mapView(visible)
                : RefreshIndicator(
                    onRefresh: () async {
                      setState(load);
                      await future;
                    },
                    child: visible.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 80),
                              EmptyState(
                                title: 'Chưa tìm thấy quán phù hợp',
                                detail: 'Thử từ khóa khác hoặc bỏ bớt bộ lọc.',
                              ),
                            ],
                          )
                        : dishesOnly
                        ? ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: dishResults.length,
                            itemBuilder: (c, i) {
                              final item = dishResults[i];
                              return Card(
                                child: ListTile(
                                  leading: SizedBox(
                                    width: 64,
                                    child: Photo(
                                      '${item.dish['thumbnail_url'] ?? ''}',
                                      height: 64,
                                    ),
                                  ),
                                  title: Text('${item.dish['name']}'),
                                  subtitle: Text(
                                    '${item.restaurant.name}\n${money(item.dish['price'])}',
                                  ),
                                  isThreeLine: true,
                                  onTap: () => openPage(
                                    context,
                                    RestaurantScreen(item.restaurant.id),
                                  ),
                                ),
                              );
                            },
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: visible.length,
                            itemBuilder: (_, i) => RestaurantCard(visible[i]),
                          ),
                  ),
          ),
        ],
      );
    },
  );
  Widget mapView(List<Restaurant> restaurants) => FlutterMap(
    mapController: mapController,
    options: MapOptions(
      onMapReady: () => mapReady = true,
      initialCenter: LatLng(
        position?.latitude ?? 21.013,
        position?.longitude ?? 105.525,
      ),
      initialZoom: 13,
    ),
    children: [
      TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.prm393.holafood_mobile',
      ),
      MarkerLayer(
        markers: [
          for (final r in restaurants)
            Marker(
              point: LatLng(r.latitude, r.longitude),
              width: 52,
              height: 52,
              child: IconButton.filled(
                tooltip: r.name,
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SingleChildScrollView(child: RestaurantCard(r)),
                    ),
                  ),
                ),
                icon: const Icon(Icons.restaurant),
              ),
            ),
          if (position != null)
            Marker(
              point: LatLng(position!.latitude, position!.longitude),
              width: 24,
              height: 24,
              child: const Icon(Icons.my_location, color: Colors.blue),
            ),
        ],
      ),
      SimpleAttributionLayer.singleLink(
        text: '© OpenStreetMap contributors',
        onTap: () => openExternal(
          context,
          Uri.parse('https://www.openstreetmap.org/copyright'),
        ),
      ),
    ],
  );
  Future<void> filters(List<Json> categories) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              24,
              8,
              24,
              24 + MediaQuery.viewInsetsOf(c).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Tìm đúng quán bạn muốn',
                  style: Theme.of(c).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<double>(
                  initialValue: budget ?? 0,
                  decoration: const InputDecoration(
                    labelText: 'Giá thấp nhất của quán',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 0,
                      child: Text('Mọi mức giá'),
                    ),
                    for (final value in [30000.0, 50000.0, 100000.0, 200000.0])
                      DropdownMenuItem(
                        value: value,
                        child: Text('Từ ${money(value)} trở xuống'),
                      ),
                  ],
                  onChanged: (v) => update(() => budget = v == 0 ? null : v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<double>(
                  initialValue: rating,
                  decoration: const InputDecoration(
                    labelText: 'Đánh giá tối thiểu',
                  ),
                  items: [
                    for (final value in [0.0, 3.0, 4.0, 4.5])
                      DropdownMenuItem(
                        value: value,
                        child: Text(value == 0 ? 'Mọi đánh giá' : '$value sao'),
                      ),
                  ],
                  onChanged: (v) => update(() => rating = v!),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: meal,
                  decoration: const InputDecoration(labelText: 'Bữa ăn'),
                  items: [
                    for (final e in {
                      'all': 'Mọi bữa',
                      'breakfast': 'Bữa sáng',
                      'lunch': 'Bữa trưa',
                      'dinner': 'Bữa tối',
                      'late_night': 'Ăn đêm',
                    }.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => update(() => meal = v!),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: sort,
                  decoration: const InputDecoration(labelText: 'Sắp xếp'),
                  items: [
                    for (final e in {
                      'rating': 'Đánh giá cao',
                      'price': 'Giá tăng dần',
                      'price_desc': 'Giá giảm dần',
                      'reviews': 'Nhiều đánh giá',
                      'views': 'Nhiều lượt xem',
                      'newest': 'Mới nhất',
                      'value': 'Ngon bổ rẻ',
                      if (position != null) 'distance': 'Gần nhất',
                    }.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => update(() => sort = v!),
                ),
                const SizedBox(height: 12),
                if (position != null)
                  DropdownButtonFormField<double>(
                    initialValue: distanceKm ?? 0,
                    decoration: const InputDecoration(labelText: 'Khoảng cách'),
                    items: [
                      for (final value in [0.0, 1.0, 3.0, 5.0, 10.0])
                        DropdownMenuItem(
                          value: value,
                          child: Text(
                            value == 0 ? 'Không giới hạn' : 'Trong $value km',
                          ),
                        ),
                    ],
                    onChanged: (v) =>
                        update(() => distanceKm = v == 0 ? null : v),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Chỉ quán đang mở'),
                  value: open,
                  onChanged: (v) => update(() => open = v),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('Áp dụng'),
                ),
                TextButton(
                  onPressed: () {
                    update(() {
                      budget = null;
                      rating = 0;
                      open = false;
                      sort = 'rating';
                      meal = 'all';
                      distanceKm = null;
                      category = null;
                    });
                  },
                  child: const Text('Xóa bộ lọc'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }
}
