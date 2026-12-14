import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/catalog_controller.dart';
import '../../core/models.dart';
import '../../core/widgets.dart';
import '../restaurants/restaurant_screen.dart';
import 'filter_sheet.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const _holaCenter = LatLng(21.013, 105.525);

  final _mapController = MapController();
  final _search = TextEditingController();
  PageController? _pageController;
  bool _mapReady = false;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.88);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CatalogController>().ensureLoaded();
    });
  }

  @override
  void dispose() {
    _mapController.dispose();
    _search.dispose();
    _pageController?.dispose();
    super.dispose();
  }

  void _focusRestaurant(List<Restaurant> list, int index, {bool animatePage = false}) {
    if (index < 0 || index >= list.length) return;
    setState(() => _selectedIndex = index);
    final r = list[index];
    if (_mapReady) {
      _mapController.move(LatLng(r.latitude, r.longitude), 15);
    }
    if (animatePage && _pageController?.hasClients == true) {
      _pageController!.animateToPage(
        index,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _locate(CatalogController catalog) async {
    final result = await catalog.locate();
    if (!mounted) return;
    if (result.error == null && catalog.position != null && _mapReady) {
      _mapController.move(
        LatLng(catalog.position!.latitude, catalog.position!.longitude),
        14.5,
      );
      if (result.notice != null) {
        message(context, result.notice!);
      }
      return;
    }
    if (result.error != null) {
      if (result.canUseFallback) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error!),
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'Dùng ĐH FPT',
              onPressed: () {
                catalog.useHoaLacCampusLocation();
                if (_mapReady) {
                  _mapController.move(_holaCenter, 14.5);
                }
              },
            ),
          ),
        );
      } else {
        message(context, result.error!);
      }
    }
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
    final visible = catalog.filteredRestaurants;
    if (_selectedIndex >= visible.length) {
      _selectedIndex = 0;
    }
    final scheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            onMapReady: () => _mapReady = true,
            initialCenter: catalog.position != null
                ? LatLng(
                    catalog.position!.latitude,
                    catalog.position!.longitude,
                  )
                : _holaCenter,
            initialZoom: 14,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.prm393.holafood_mobile',
            ),
            MarkerLayer(
              markers: [
                for (var i = 0; i < visible.length; i++)
                  Marker(
                    point: LatLng(visible[i].latitude, visible[i].longitude),
                    width: 82,
                    height: 44,
                    child: GestureDetector(
                      onTap: () =>
                          _focusRestaurant(visible, i, animatePage: true),
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: i == _selectedIndex
                                ? scheme.primary
                                : scheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: i == _selectedIndex
                                  ? Colors.white
                                  : scheme.primary,
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.restaurant_rounded,
                                size: 13,
                                color: i == _selectedIndex
                                    ? Colors.white
                                    : scheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                visible[i].rating > 0
                                    ? visible[i].rating.toStringAsFixed(1)
                                    : 'Mới',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: i == _selectedIndex
                                      ? Colors.white
                                      : scheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (catalog.position != null)
                  Marker(
                    point: LatLng(
                      catalog.position!.latitude,
                      catalog.position!.longitude,
                    ),
                    width: 28,
                    height: 28,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.blue.withValues(alpha: 0.35),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            SimpleAttributionLayer.singleLink(
              text: '© OpenStreetMap',
              onTap: () => openExternal(
                context,
                Uri.parse('https://www.openstreetmap.org/copyright'),
              ),
            ),
          ],
        ),
        SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Material(
                        elevation: 2,
                        borderRadius: BorderRadius.circular(14),
                        color: scheme.surface,
                        child: TextField(
                          controller: _search,
                          onChanged: catalog.setQuery,
                          decoration: InputDecoration(
                            hintText: 'Tìm quán trên bản đồ Hòa Lạc…',
                            prefixIcon: const Icon(Icons.search_rounded),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            suffixIcon: _search.text.isEmpty
                                ? null
                                : IconButton(
                                    onPressed: () {
                                      _search.clear();
                                      catalog.setQuery('');
                                    },
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Badge(
                      isLabelVisible: catalog.activeFilterCount > 0,
                      label: Text('${catalog.activeFilterCount}'),
                      child: Material(
                        elevation: 2,
                        borderRadius: BorderRadius.circular(14),
                        color: scheme.surface,
                        child: IconButton(
                          tooltip: 'Bộ lọc',
                          onPressed: () =>
                              showCatalogFilterSheet(context, catalog),
                          icon: Icon(Icons.tune_rounded, color: scheme.primary),
                          style: IconButton.styleFrom(
                            minimumSize: const Size(50, 50),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text('Tất cả (${visible.length})'),
                        selected: catalog.categoryId == null,
                        onSelected: (_) => catalog.setCategory(null),
                      ),
                    ),
                    for (final c in catalog.categories.where(
                      (c) => c['is_active'] != false,
                    ))
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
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
            ],
          ),
        ),
        Positioned(
          right: 14,
          bottom: visible.isEmpty ? 28 : 164,
          child: Column(
            children: [
              FloatingActionButton.small(
                heroTag: 'map_center_holalac',
                tooltip: 'Về trung tâm Hòa Lạc',
                onPressed: () {
                  if (_mapReady) _mapController.move(_holaCenter, 14);
                },
                child: const Icon(Icons.home_work_outlined),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'map_locate',
                tooltip: 'Vị trí của tôi',
                onPressed: catalog.locating ? null : () => _locate(catalog),
                child: catalog.locating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        catalog.position == null
                            ? Icons.my_location_rounded
                            : Icons.gps_fixed_rounded,
                      ),
              ),
            ],
          ),
        ),
        if (visible.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: 14,
            height: 136,
            child: PageView.builder(
              controller: _pageController,
              itemCount: visible.length,
              onPageChanged: (index) => _focusRestaurant(visible, index),
              itemBuilder: (_, i) {
                final r = visible[i];
                final isOpen = r.isOpenAt(DateTime.now());
                final dist = catalog.position == null
                    ? null
                    : catalog.distanceTo(r);
                final cat = r.categories.isNotEmpty
                    ? '${r.categories.first['name']}'
                    : r.name;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Card(
                    elevation: 4,
                    margin: EdgeInsets.zero,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => openPage(context, RestaurantScreen(r.id)),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            Photo(
                              r.avatar,
                              height: 110,
                              width: 100,
                              borderRadius: BorderRadius.circular(12),
                              fallbackCategory: cat,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          r.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        '★ ${r.rating.toStringAsFixed(1)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    r.address,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                                  const Spacer(),
                                  Row(
                                    children: [
                                      StatusBadge(
                                        label: isOpen ? 'Đang mở' : 'Đóng cửa',
                                        color: isOpen
                                            ? const Color(0xFF15803D)
                                            : scheme.onSurfaceVariant,
                                        compact: true,
                                      ),
                                      const Spacer(),
                                      if (dist != null && dist.isFinite)
                                        Text(
                                          '${formatDistance(dist)} · ',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      Text(
                                        money(r.minPrice),
                                        style: TextStyle(
                                          color: scheme.primary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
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
                  ),
                );
              },
            ),
          )
        else if (catalog.loaded)
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text('Không có quán nào khớp bộ lọc trên bản đồ.'),
                    ),
                    TextButton(
                      onPressed: () {
                        _search.clear();
                        catalog.setQuery('');
                        catalog.resetFilters();
                      },
                      child: const Text('Đặt lại'),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
