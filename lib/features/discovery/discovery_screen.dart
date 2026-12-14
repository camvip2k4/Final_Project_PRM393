import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/catalog_controller.dart';
import '../../core/models.dart';
import '../../core/widgets.dart';
import '../restaurants/restaurant_screen.dart';
import 'filter_sheet.dart';

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({super.key, this.onOpenMap});
  final VoidCallback? onOpenMap;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final _search = TextEditingController();
  bool _dishesOnly = false;

  @override
  void initState() {
    super.initState();
    final catalog = context.read<CatalogController>();
    _search.text = catalog.query;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) catalog.ensureLoaded();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<bool> _locate(
    CatalogController catalog, {
    bool sortByDistanceOnFallback = false,
  }) async {
    final result = await catalog.locate();
    if (!mounted) return false;
    if (result.error == null) {
      message(
        context,
        result.notice ?? 'Đã cập nhật vị trí hiện tại của bạn.',
      );
      return true;
    }
    if (result.canUseFallback) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error!),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Dùng ĐH FPT',
            onPressed: () {
              catalog.useHoaLacCampusLocation();
              if (sortByDistanceOnFallback) {
                catalog.applyFilters(
                  budget: catalog.budget,
                  minRating: catalog.minRating,
                  meal: catalog.meal,
                  sort: 'distance',
                  distanceKm: catalog.distanceKm,
                  openOnly: catalog.openOnly,
                );
              }
            },
          ),
        ),
      );
    } else {
      message(context, result.error!);
    }
    return false;
  }

  Future<void> _openLocationMenu(CatalogController catalog) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.my_location_rounded),
                title: const Text('Cập nhật GPS từ thiết bị'),
                subtitle: const Text('Đọc lại tọa độ hiện tại của máy'),
                onTap: () {
                  Navigator.pop(c);
                  _locate(catalog);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.school_rounded,
                  color: Theme.of(c).colorScheme.primary,
                ),
                title: const Text('Đặt nhanh tại ĐH FPT Hòa Lạc'),
                subtitle: const Text('21.0130, 105.5250 · Tiện khi demo máy ảo'),
                onTap: () {
                  Navigator.pop(c);
                  catalog.useHoaLacCampusLocation();
                  message(context, 'Đã đặt vị trí tại ĐH FPT Hòa Lạc.');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openRandomPicker(CatalogController catalog) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RandomFoodSheet(catalog: catalog),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    if (_search.text != catalog.query) {
      _search.value = TextEditingValue(
        text: catalog.query,
        selection: TextSelection.collapsed(offset: catalog.query.length),
      );
    }

    if (catalog.loading && !catalog.loaded) {
      return const SafeArea(child: Center(child: CircularProgressIndicator()));
    }
    if (catalog.error != null && !catalog.loaded) {
      return SafeArea(
        child: EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Chưa tải được dữ liệu',
          detail: catalog.error,
          action: FilledButton.tonal(
            onPressed: catalog.refresh,
            child: const Text('Thử lại'),
          ),
        ),
      );
    }

    final visible = catalog.filteredRestaurants;
    final dishes = catalog.filteredDishes;
    final now = DateTime.now();
    final featured = catalog.hasAnyCriteria || _dishesOnly
        ? const <Restaurant>[]
        : (List<Restaurant>.of(catalog.restaurants)
                ..sort((a, b) {
                  final scoreA =
                      a.rating * 2 +
                      (a.data['is_verified'] == true ? 1.5 : 0) +
                      (a.isOpenAt(now) ? 0.5 : 0);
                  final scoreB =
                      b.rating * 2 +
                      (b.data['is_verified'] == true ? 1.5 : 0) +
                      (b.isOpenAt(now) ? 0.5 : 0);
                  return scoreB.compareTo(scoreA);
                }))
              .take(6)
              .toList();
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: catalog.refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'HolaFood',
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: catalog.locating
                                    ? null
                                    : () => _openLocationMenu(catalog),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 2,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        catalog.position == null
                                            ? Icons.location_on_outlined
                                            : Icons.my_location_rounded,
                                        size: 14,
                                        color: catalog.position == null
                                            ? scheme.onSurfaceVariant
                                            : scheme.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        catalog.locating
                                            ? 'Đang định vị…'
                                            : catalog.position != null
                                            ? 'Gần bạn · Hòa Lạc'
                                            : 'Khu vực Hòa Lạc',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Hôm nay ăn gì?',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: catalog.restaurants.isEmpty
                          ? null
                          : () => _openRandomPicker(catalog),
                      icon: const Icon(Icons.casino_outlined, size: 20),
                      label: const Text('Quay món'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _search,
                        onChanged: catalog.setQuery,
                        decoration: InputDecoration(
                          hintText: 'Tìm quán, món ăn, khu vực…',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Xóa tìm kiếm',
                                  onPressed: () {
                                    _search.clear();
                                    catalog.setQuery('');
                                  },
                                  icon: const Icon(Icons.close_rounded),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Badge(
                      isLabelVisible: catalog.activeFilterCount > 0,
                      label: Text('${catalog.activeFilterCount}'),
                      child: IconButton.filledTonal(
                        tooltip: 'Bộ lọc nâng cao',
                        onPressed: () =>
                            showCatalogFilterSheet(context, catalog),
                        icon: const Icon(Icons.tune_rounded),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(50, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('Tất cả'),
                        selected: catalog.categoryId == null,
                        onSelected: (_) => catalog.setCategory(null),
                      ),
                    ),
                    for (final c in catalog.categories.where(
                      (c) => c['is_active'] != false,
                    ))
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('${c['icon'] ?? ''} ${c['name']}'.trim()),
                          selected: catalog.categoryId == c['id'],
                          onSelected: (_) => catalog.setCategory(
                            catalog.categoryId == c['id']
                                ? null
                                : c['id'] as int,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        avatar: const Icon(Icons.schedule_rounded, size: 16),
                        label: const Text('Đang mở'),
                        selected: catalog.openOnly,
                        onSelected: (_) => catalog.toggleOpenOnly(),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        avatar: const Icon(Icons.star_rounded, size: 16),
                        label: const Text('4.0★+'),
                        selected: catalog.minRating >= 4.0,
                        onSelected: (_) => catalog.toggleMinRating4(),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: Icon(
                          catalog.position != null
                              ? Icons.near_me_rounded
                              : Icons.my_location_rounded,
                          size: 16,
                        ),
                        label: const Text('Gần tôi'),
                        onPressed: catalog.locating
                            ? null
                            : () async {
                                await _locate(
                                  catalog,
                                  sortByDistanceOnFallback: true,
                                );
                                if (catalog.position != null) {
                                  catalog.applyFilters(
                                    budget: catalog.budget,
                                    minRating: catalog.minRating,
                                    meal: catalog.meal,
                                    sort: 'distance',
                                    distanceKm: catalog.distanceKm,
                                    openOnly: catalog.openOnly,
                                  );
                                }
                              },
                      ),
                      if (widget.onOpenMap != null) ...[
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: const Icon(Icons.map_outlined, size: 16),
                          label: const Text('Xem bản đồ'),
                          onPressed: widget.onOpenMap,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (featured.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Row(
                    children: [
                      Text(
                        'Nổi bật tại Hòa Lạc',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Được yêu thích',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 222,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: featured.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => _FeaturedRestaurantCard(
                      restaurant: featured[i],
                      distanceKm: catalog.position == null
                          ? null
                          : catalog.distanceTo(featured[i]),
                    ),
                  ),
                ),
              ),
            ],
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _dishesOnly
                            ? '${dishes.length} món phù hợp'
                            : '${visible.length} quán phù hợp',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Quán')),
                        ButtonSegment(value: true, label: Text('Món ăn')),
                      ],
                      selected: {_dishesOnly},
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                      ),
                      onSelectionChanged: (values) =>
                          setState(() => _dishesOnly = values.first),
                    ),
                  ],
                ),
              ),
            ),
            if ((_dishesOnly && dishes.isEmpty) ||
                (!_dishesOnly && visible.isEmpty))
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: _dishesOnly
                      ? Icons.ramen_dining_outlined
                      : Icons.restaurant_outlined,
                  title: _dishesOnly
                      ? 'Chưa tìm thấy món phù hợp'
                      : 'Chưa tìm thấy quán phù hợp',
                  detail: 'Thử từ khóa khác hoặc bỏ bớt bộ lọc.',
                  action: catalog.hasAnyCriteria
                      ? FilledButton.tonal(
                          onPressed: () {
                            _search.clear();
                            catalog.setQuery('');
                            catalog.resetFilters();
                          },
                          child: const Text('Xóa tất cả bộ lọc'),
                        )
                      : null,
                ),
              )
            else if (_dishesOnly)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.78,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _DishGridCard(item: dishes[i]),
                    childCount: dishes.length,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverList.builder(
                  itemCount: visible.length,
                  itemBuilder: (_, i) => RestaurantCard(
                    visible[i],
                    distanceKm: catalog.position == null
                        ? null
                        : catalog.distanceTo(visible[i]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedRestaurantCard extends StatelessWidget {
  const _FeaturedRestaurantCard({required this.restaurant, this.distanceKm});
  final Restaurant restaurant;
  final double? distanceKm;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    final scheme = Theme.of(context).colorScheme;
    final categoryName =
        r.categories.isNotEmpty ? '${r.categories.first['name']}' : r.name;
    return SizedBox(
      width: 240,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openPage(context, RestaurantScreen(r.id)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Photo(
                    r.avatar,
                    height: 118,
                    width: double.infinity,
                    fallbackCategory: categoryName,
                    fallbackLabel: r.name,
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: Color(0xFFFBBF24),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            r.rating.toStringAsFixed(1),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (r.data['is_verified'] == true) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: scheme.primary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${money(r.minPrice)} – ${money(r.maxPrice)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        if (distanceKm != null && distanceKm!.isFinite)
                          Text(
                            formatDistance(distanceKm!),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DishGridCard extends StatelessWidget {
  const _DishGridCard({required this.item});
  final ({Restaurant restaurant, Json dish}) item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dish = item.dish;
    final r = item.restaurant;
    final cat =
        r.categories.isNotEmpty ? '${r.categories.first['name']}' : '${dish['name']}';
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openPage(context, RestaurantScreen(r.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Photo(
                  '${dish['thumbnail_url'] ?? ''}',
                  height: 112,
                  width: double.infinity,
                  fallbackCategory: cat,
                ),
                if (dish['is_signature'] == true)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: StatusBadge(
                      label: 'Đặc trưng',
                      color: const Color(0xFFB45309),
                      backgroundColor: const Color(0xFFFEF3C7),
                      icon: Icons.star_rounded,
                      compact: true,
                    ),
                  ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${dish['name']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      money(dish['price']),
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RandomFoodSheet extends StatefulWidget {
  const _RandomFoodSheet({required this.catalog});
  final CatalogController catalog;

  @override
  State<_RandomFoodSheet> createState() => _RandomFoodSheetState();
}

class _RandomFoodSheetState extends State<_RandomFoodSheet> {
  final _random = Random();
  double? _maxBudget;
  bool _openOnly = true;
  bool _spinning = false;
  Restaurant? _picked;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<Restaurant> _candidates() {
    final now = DateTime.now();
    return widget.catalog.restaurants.where((r) {
      if (_openOnly && !r.isOpenAt(now)) return false;
      if (_maxBudget != null && r.minPrice > _maxBudget!) return false;
      return true;
    }).toList();
  }

  void _spin() {
    final pool = _candidates();
    if (pool.isEmpty) {
      message(
        context,
        'Không có quán nào khớp điều kiện. Hãy thử nới lỏng ngân sách hoặc bỏ lọc đang mở.',
      );
      return;
    }
    _timer?.cancel();
    setState(() => _spinning = true);
    var ticks = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 90), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      ticks++;
      setState(() {
        _picked = pool[_random.nextInt(pool.length)];
      });
      if (ticks >= 10) {
        t.cancel();
        setState(() => _spinning = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final poolCount = _candidates().length;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.casino_rounded, color: scheme.primary, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hôm nay ăn gì ở Hòa Lạc?',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Đang có $poolCount quán phù hợp để quay ngẫu nhiên',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in <double?, String>{
                  null: 'Mọi mức giá',
                  40000: '≤ 40.000 đ',
                  60000: '≤ 60.000 đ',
                  100000: '≤ 100.000 đ',
                }.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _maxBudget == entry.key,
                    onSelected: _spinning
                        ? null
                        : (_) => setState(() => _maxBudget = entry.key),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Chỉ chọn quán đang mở cửa'),
              value: _openOnly,
              onChanged: _spinning
                  ? null
                  : (v) => setState(() => _openOnly = v),
            ),
            const SizedBox(height: 8),
            if (_picked != null) ...[
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                child: Card(
                  key: ValueKey(_picked!.id),
                  color: scheme.primaryContainer.withValues(alpha: 0.35),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Photo(
                          _picked!.avatar,
                          height: 72,
                          width: 72,
                          borderRadius: BorderRadius.circular(12),
                          fallbackCategory: _picked!.categories.isNotEmpty
                              ? '${_picked!.categories.first['name']}'
                              : _picked!.name,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _picked!.name,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _picked!.address,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '★ ${_picked!.rating.toStringAsFixed(1)} · ${money(_picked!.minPrice)} – ${money(_picked!.maxPrice)}',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _spinning ? null : _spin,
                    icon: const Icon(Icons.shuffle_rounded),
                    label: Text(
                      _spinning
                          ? 'Đang chọn…'
                          : _picked == null
                          ? 'Quay ngay'
                          : 'Quay lại',
                    ),
                  ),
                ),
                if (_picked != null && !_spinning) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        final id = _picked!.id;
                        Navigator.pop(context);
                        openPage(context, RestaurantScreen(id));
                      },
                      child: const Text('Xem quán'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
