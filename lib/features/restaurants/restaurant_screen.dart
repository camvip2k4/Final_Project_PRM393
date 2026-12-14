import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_preferences.dart';
import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';
import '../auth/auth_screen.dart';
import '../reviews/review_widgets.dart';

class RestaurantCard extends StatelessWidget {
  const RestaurantCard(this.restaurant, {super.key, this.distanceKm});
  final Restaurant restaurant;
  final double? distanceKm;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    final scheme = Theme.of(context).colorScheme;
    final signedIn = context.watch<SessionController>().signedIn;
    final prefs = context.watch<AppPreferences>();
    final fav = signedIn && prefs.isFavorite(r.id);
    final isOpen = r.isOpenAt(DateTime.now());
    final catName =
        r.categories.isNotEmpty ? '${r.categories.first['name']}' : r.name;

    return Card(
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
                  height: 168,
                  width: double.infinity,
                  fallbackCategory: catName,
                  fallbackLabel: r.name,
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: StatusBadge(
                    label: isOpen ? 'Đang mở cửa' : 'Ngoài giờ mở',
                    color: isOpen ? const Color(0xFF15803D) : Colors.white,
                    backgroundColor: isOpen
                        ? const Color(0xFFDCFCE7)
                        : Colors.black.withValues(alpha: 0.65),
                    icon: isOpen
                        ? Icons.check_circle_rounded
                        : Icons.schedule_rounded,
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 15,
                              color: Color(0xFFFBBF24),
                            ),
                            const SizedBox(width: 4),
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
                      const SizedBox(width: 6),
                      Material(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () {
                            if (!signedIn) {
                              message(
                                context,
                                'Đăng nhập để lưu quán yêu thích.',
                              );
                              openPage(context, const AuthScreen());
                              return;
                            }
                            prefs.toggleFavorite(r.id);
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(7),
                            child: Icon(
                              fav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 18,
                              color: fav ? const Color(0xFFFF5A5F) : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (distanceKm != null && distanceKm!.isFinite)
                  Positioned(
                    bottom: 10,
                    left: 10,
                    child: StatusBadge(
                      label: formatDistance(distanceKm!),
                      color: Colors.white,
                      backgroundColor: Colors.black.withValues(alpha: 0.68),
                      icon: Icons.near_me_rounded,
                      compact: true,
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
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
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (r.data['is_verified'] == true) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: 'Quán đã xác minh',
                          child: Icon(
                            Icons.verified_rounded,
                            size: 18,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 15,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          r.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        '${money(r.minPrice)} – ${money(r.maxPrice)}',
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${r.data['total_reviews'] ?? 0} đánh giá',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  if (r.categories.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in r.categories)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${c['icon'] ?? ''} ${c['name']}'.trim(),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontWeight: FontWeight.w500),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RestaurantScreen extends StatefulWidget {
  const RestaurantScreen(this.id, {super.key});
  final String id;

  @override
  State<RestaurantScreen> createState() => _RestaurantScreenState();
}

class _RestaurantScreenState extends State<RestaurantScreen> {
  late Future<(Restaurant, List<Json>, List<Json>)> future;
  String _reviewFilter = 'all';

  @override
  void initState() {
    super.initState();
    reload();
    unawaited(
      context.read<Repository>().trackVisit(widget.id).catchError((_) {}),
    );
  }

  void reload() {
    final repo = context.read<Repository>();
    future = () async {
      final results = await Future.wait([
        repo.restaurant(widget.id),
        repo.reviews(restaurantId: widget.id),
        repo.list(
          'restaurant_videos',
          field: 'restaurant_id',
          equal: widget.id,
        ),
      ]);
      return (
        results[0] as Restaurant,
        results[1] as List<Json>,
        results[2] as List<Json>,
      );
    }();
  }

  String _shareLink(Restaurant r) {
    final mapUrl = '${r.data['google_maps_url'] ?? ''}'.trim();
    if (mapUrl.startsWith('https://')) return mapUrl;
    return 'https://www.google.com/maps/search/?api=1&query=${r.latitude},${r.longitude}';
  }

  Future<void> _copyShareText(
    BuildContext sheetContext,
    String text,
    String notice,
  ) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (sheetContext.mounted) Navigator.pop(sheetContext);
    if (mounted) message(context, notice);
  }

  void _shareRestaurant(Restaurant r) {
    final link = _shareLink(r);
    final summary =
        '${r.name} (${r.rating.toStringAsFixed(1)}★)\n'
        'Địa chỉ: ${r.address}\n'
        'Giá: ${money(r.minPrice)} – ${money(r.maxPrice)}\n'
        '$link';
    final scheme = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Chia sẻ quán ăn',
                style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                r.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.link_rounded,
                      size: 18,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        link,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(sheetContext).textTheme.bodySmall,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sao chép liên kết',
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      onPressed: () => _copyShareText(
                        sheetContext,
                        link,
                        'Đã sao chép liên kết.',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ShareActionButton(
                    icon: Icons.link_rounded,
                    label: 'Sao chép link',
                    color: scheme.secondary,
                    onTap: () => _copyShareText(
                      sheetContext,
                      link,
                      'Đã sao chép liên kết.',
                    ),
                  ),
                  _ShareActionButton(
                    icon: Icons.facebook_rounded,
                    label: 'Facebook',
                    color: const Color(0xFF1877F2),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      final fbUri = Uri.https(
                        'www.facebook.com',
                        '/sharer/sharer.php',
                        {
                          'u': link,
                          'quote': '${r.name} – ${r.address}',
                        },
                      );
                      openExternal(context, fbUri);
                    },
                  ),
                  _ShareActionButton(
                    icon: Icons.share_rounded,
                    label: 'Zalo / Khác',
                    color: scheme.primary,
                    onTap: () {
                      Navigator.pop(sheetContext);
                      Share.share(link, subject: r.name);
                    },
                  ),
                  _ShareActionButton(
                    icon: Icons.article_outlined,
                    label: 'Chép mô tả',
                    color: scheme.tertiary,
                    onTap: () => _copyShareText(
                      sheetContext,
                      summary,
                      'Đã sao chép thông tin quán.',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Zalo, Messenger sẽ tự động hiển thị trong mục "Zalo / Khác" trên thiết bị đã cài đặt ứng dụng.',
                textAlign: TextAlign.center,
                style: Theme.of(sheetContext).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = context.watch<SessionController>().signedIn;
    final prefs = context.watch<AppPreferences>();
    final fav = signedIn && prefs.isFavorite(widget.id);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: AsyncPanel(
        future: future,
        retry: () => setState(reload),
        builder: (data) {
          final (r, reviews, videos) = data;
          final approved = reviews
              .where((e) => e['status'] == 'approved')
              .toList();
          final filteredReviews = approved.where((rev) {
            final rating = number(rev['overall_rating']);
            final hasMedia =
                rows(rev['review_images']).isNotEmpty ||
                rows(rev['review_videos']).isNotEmpty;
            return switch (_reviewFilter) {
              '5' => rating >= 5,
              '4' => rating >= 4 && rating < 5,
              'low' => rating <= 3,
              'media' => hasMedia,
              _ => true,
            };
          }).toList();

          final dishes = List<Json>.of(
            r.dishes.where((e) => e['is_available'] != false),
          )..sort((a, b) {
            final sig = (b['is_signature'] == true ? 1 : 0) -
                (a['is_signature'] == true ? 1 : 0);
            if (sig != 0) return sig;
            return number(a['sort_order']).compareTo(number(b['sort_order']));
          });

          final openTime = formatTimeShort(r.data['open_time']);
          final closeTime = formatTimeShort(r.data['close_time']);
          final isOpen = r.isOpenAt(DateTime.now());
          final catName = r.categories.isNotEmpty
              ? '${r.categories.first['name']}'
              : r.name;
          final overlayButtonStyle = IconButton.styleFrom(
            backgroundColor: Colors.black.withValues(alpha: 0.55),
            foregroundColor: Colors.white,
            side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
          );

          return DefaultTabController(
            length: 3,
            child: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverAppBar(
                  expandedHeight: 240,
                  pinned: true,
                  leading: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Center(
                      child: IconButton(
                        tooltip: 'Quay lại',
                        style: overlayButtonStyle,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                    ),
                  ),
                  actions: [
                    IconButton(
                      tooltip: fav ? 'Bỏ yêu thích' : 'Lưu yêu thích',
                      style: overlayButtonStyle,
                      onPressed: () {
                        if (!signedIn) {
                          message(context, 'Đăng nhập để lưu quán yêu thích.');
                          openPage(context, const AuthScreen());
                          return;
                        }
                        prefs.toggleFavorite(r.id);
                      },
                      icon: Icon(
                        fav
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: fav ? const Color(0xFFFF5A5F) : Colors.white,
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Chia sẻ quán',
                      style: overlayButtonStyle,
                      onPressed: () => _shareRestaurant(r),
                      icon: const Icon(Icons.share_outlined),
                    ),
                    const SizedBox(width: 8),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        Photo(
                          r.avatar,
                          height: 240,
                          width: double.infinity,
                          fallbackCategory: catName,
                          fallbackLabel: r.name,
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.35),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.5),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                r.name,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (r.data['is_verified'] == true) ...[
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Icon(
                                  Icons.verified_rounded,
                                  color: scheme.primary,
                                  size: 22,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusBadge(
                              label: isOpen ? 'Đang mở cửa' : 'Ngoài giờ mở',
                              color: isOpen
                                  ? const Color(0xFF15803D)
                                  : scheme.error,
                              icon: Icons.circle,
                              compact: true,
                            ),
                            StatusBadge(
                              label:
                                  '★ ${r.rating.toStringAsFixed(1)} (${r.data['total_reviews'] ?? 0})',
                              color: const Color(0xFFB45309),
                              backgroundColor: const Color(0xFFFEF3C7),
                              compact: true,
                            ),
                            Text(
                              '$openTime – $closeTime · ${openDaysLabel(r.data['open_days'])}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Expanded(child: Text(r.address)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.payments_outlined,
                              size: 18,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${money(r.minPrice)} – ${money(r.maxPrice)}',
                              style: TextStyle(
                                color: scheme.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        if ('${r.data['description'] ?? ''}'.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            '${r.data['description']}',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                        const SizedBox(height: 14),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () => openExternal(
                                  context,
                                  Uri.https('www.google.com', '/maps/search/', {
                                    'api': '1',
                                    'query': '${r.latitude},${r.longitude}',
                                  }),
                                ),
                                icon: const Icon(Icons.directions_outlined),
                                label: const Text('Chỉ đường'),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                ),
                              ),
                              if ('${r.data['phone'] ?? ''}'.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                FilledButton.tonalIcon(
                                  onPressed: () => openExternal(
                                    context,
                                    Uri(
                                      scheme: 'tel',
                                      path: '${r.data['phone']}',
                                    ),
                                  ),
                                  icon: const Icon(Icons.call_outlined),
                                  label: const Text('Gọi quán'),
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: () => _shareRestaurant(r),
                                icon: const Icon(Icons.share_outlined),
                                label: const Text('Chia sẻ'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: _shareLink(r)),
                                  );
                                  if (context.mounted) {
                                    message(
                                      context,
                                      'Đã sao chép liên kết.',
                                    );
                                  }
                                },
                                icon: const Icon(Icons.copy_outlined),
                                label: const Text('Sao chép'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _TabHeaderDelegate(
                    TabBar(
                      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                      labelStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                      tabs: [
                        Tab(text: 'Thực đơn (${dishes.length})'),
                        Tab(
                          text: 'Ảnh/Video (${r.images.length + videos.length})',
                        ),
                        Tab(text: 'Đánh giá (${approved.length})'),
                      ],
                    ),
                    scheme.surface,
                  ),
                ),
              ],
              body: TabBarView(
                children: [
                  RefreshIndicator(
                    onRefresh: () async {
                      setState(reload);
                      await future;
                    },
                    child: dishes.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 60),
                              EmptyState(
                                title: 'Quán chưa cập nhật thực đơn',
                                detail: 'Hãy quay lại sau nhé.',
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: dishes.length,
                            itemBuilder: (_, i) {
                              final dish = dishes[i];
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      Photo(
                                        '${dish['thumbnail_url'] ?? ''}',
                                        height: 74,
                                        width: 74,
                                        borderRadius: BorderRadius.circular(12),
                                        fallbackCategory: catName,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    '${dish['name']}',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleSmall
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                ),
                                                if (dish['is_signature'] == true)
                                                  const StatusBadge(
                                                    label: 'Đặc trưng',
                                                    color: Color(0xFFB45309),
                                                    backgroundColor:
                                                        Color(0xFFFEF3C7),
                                                    compact: true,
                                                  ),
                                              ],
                                            ),
                                            if ('${dish['description'] ?? ''}'
                                                .isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                '${dish['description']}',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ],
                                            const SizedBox(height: 6),
                                            Text(
                                              money(dish['price']),
                                              style: TextStyle(
                                                color: scheme.primary,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (r.images.isEmpty && videos.isEmpty)
                        const EmptyState(
                          icon: Icons.photo_library_outlined,
                          title: 'Chưa có ảnh hoặc video',
                          detail: 'Chủ quán chưa đăng tải thêm hình ảnh.',
                        ),
                      if (r.images.isNotEmpty)
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 1.25,
                              ),
                          itemCount: r.images.length,
                          itemBuilder: (_, i) {
                            final image = r.images[i];
                            return GestureDetector(
                              onTap: () => openPage(
                                context,
                                Scaffold(
                                  appBar: AppBar(
                                    title: Text(
                                      '${image['caption'] ?? 'Ảnh quán'}',
                                    ),
                                  ),
                                  body: InteractiveViewer(
                                    child: Center(
                                      child: Photo(
                                        '${image['image_url']}',
                                        height: 500,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              child: Photo(
                                '${image['image_url']}',
                                borderRadius: BorderRadius.circular(14),
                              ),
                            );
                          },
                        ),
                      for (final video in videos)
                        Card(
                          child: ListTile(
                            leading: Icon(
                              Icons.play_circle_fill_rounded,
                              color: scheme.primary,
                              size: 36,
                            ),
                            title: Text(
                              '${video['title'] ?? 'Video giới thiệu'}',
                            ),
                            subtitle: const Text('Chạm để xem video'),
                            onTap: () => openPage(
                              context,
                              VideoScreen('${video['video_url']}'),
                            ),
                          ),
                        ),
                    ],
                  ),
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (approved.isNotEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Column(
                                  children: [
                                    Text(
                                      r.rating.toStringAsFixed(1),
                                      style: Theme.of(context)
                                          .textTheme
                                          .displaySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: scheme.primary,
                                          ),
                                    ),
                                    const Text('trên 5.0'),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${approved.length} đánh giá',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: Column(
                                    children: [
                                      for (final criterion in {
                                        'taste_rating': 'Hương vị',
                                        'service_rating': 'Phục vụ',
                                        'ambience_rating': 'Không gian',
                                        'value_rating': 'Giá trị',
                                      }.entries)
                                        _CriterionBar(
                                          label: criterion.value,
                                          score: _averageValue(
                                            approved,
                                            criterion.key,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: () async {
                          final session = context.read<SessionController>();
                          if (!session.signedIn) {
                            openPage(context, const AuthScreen());
                            return;
                          }
                          if (!session.active) {
                            message(context, 'Tài khoản đã bị khóa.');
                            return;
                          }
                          await Navigator.push(
                            context,
                            MaterialPageRoute<bool>(
                              builder: (_) => ReviewEditor(r),
                            ),
                          );
                          if (mounted) setState(reload);
                        },
                        icon: const Icon(Icons.rate_review_outlined),
                        label: const Text('Viết đánh giá'),
                      ),
                      if (approved.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final f in {
                                'all': 'Tất cả (${approved.length})',
                                '5': '5 ★',
                                '4': '4 ★',
                                'low': '≤ 3 ★',
                                'media': 'Có ảnh/video',
                              }.entries)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(f.value),
                                    selected: _reviewFilter == f.key,
                                    onSelected: (_) =>
                                        setState(() => _reviewFilter = f.key),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      if (filteredReviews.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: EmptyState(
                            icon: Icons.reviews_outlined,
                            title: 'Chưa có đánh giá phù hợp',
                            detail: 'Hãy là người đầu tiên chia sẻ trải nghiệm!',
                          ),
                        ),
                      for (final review in filteredReviews)
                        ReviewCard(
                          review,
                          showRestaurantName: false,
                          reload: () => setState(reload),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  double? _averageValue(List<Json> reviews, String field) {
    final values = reviews
        .where((r) => r[field] != null)
        .map((r) => number(r[field]))
        .toList();
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }
}

class _CriterionBar extends StatelessWidget {
  const _CriterionBar({required this.label, required this.score});
  final String label;
  final double? score;

  @override
  Widget build(BuildContext context) {
    final value = score ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: value / 5,
                minHeight: 7,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 28,
            child: Text(
              score == null ? '—' : value.toStringAsFixed(1),
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabHeaderDelegate extends SliverPersistentHeaderDelegate {
  _TabHeaderDelegate(this.tabBar, this.color);
  final TabBar tabBar;
  final Color color;

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => Container(
    color: color,
    child: tabBar,
  );

  @override
  bool shouldRebuild(covariant _TabHeaderDelegate oldDelegate) =>
      oldDelegate.color != color || oldDelegate.tabBar != tabBar;
}

class _ShareActionButton extends StatelessWidget {
  const _ShareActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: color.withValues(alpha: 0.14),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
