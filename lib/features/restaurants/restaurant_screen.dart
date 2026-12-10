import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';
import '../auth/auth_screen.dart';
import '../reviews/review_widgets.dart';

class RestaurantCard extends StatelessWidget {
  const RestaurantCard(this.restaurant, {super.key});
  final Restaurant restaurant;
  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openPage(context, RestaurantScreen(r.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Photo(r.avatar, width: double.infinity),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (r.data['is_verified'] == true)
                        const Tooltip(
                          message: 'Quán đã xác minh',
                          child: Icon(Icons.verified_outlined, size: 20),
                        ),
                      const SizedBox(width: 8),
                      Text('★ ${r.rating.toStringAsFixed(1)}'),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(r.address, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  Text(
                    '${money(r.minPrice)} – ${money(r.maxPrice)}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final c in r.categories)
                        Text(
                          '${c['icon'] ?? ''} ${c['name']}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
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
      final r = await repo.restaurant(widget.id);
      final reviews = await repo.reviews(restaurantId: widget.id);
      final videos = await repo.list(
        'restaurant_videos',
        field: 'restaurant_id',
        equal: widget.id,
      );
      return (r, reviews, videos);
    }();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Chi tiết quán')),
    body: AsyncPanel(
      future: future,
      retry: () => setState(reload),
      builder: (data) {
        final (r, reviews, videos) = data;
        final approved = reviews
            .where((e) => e['status'] == 'approved')
            .toList();
        return RefreshIndicator(
          onRefresh: () async {
            setState(reload);
            await future;
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              Photo(r.avatar, height: 220, width: double.infinity),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.name,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '★ ${r.rating.toStringAsFixed(1)} · ${r.data['total_reviews'] ?? 0} đánh giá',
                    ),
                    const SizedBox(height: 8),
                    Text(r.address),
                    const SizedBox(height: 8),
                    Text('${money(r.minPrice)} – ${money(r.maxPrice)}'),
                    const SizedBox(height: 8),
                    Text(
                      '${r.data['open_time'] ?? ''} – ${r.data['close_time'] ?? ''} · ${r.isOpenAt(DateTime.now()) ? 'Đang mở cửa' : 'Ngoài giờ mở cửa hoặc chưa có lịch'}',
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: () => openExternal(
                            context,
                            Uri.https('www.google.com', '/maps/search/', {
                              'api': '1',
                              'query': '${r.latitude},${r.longitude}',
                            }),
                          ),
                          icon: const Icon(Icons.directions_outlined),
                          label: const Text('Chỉ đường'),
                        ),
                        if ('${r.data['phone'] ?? ''}'.isNotEmpty)
                          TextButton.icon(
                            onPressed: () => openExternal(
                              context,
                              Uri(scheme: 'tel', path: '${r.data['phone']}'),
                            ),
                            icon: const Icon(Icons.call_outlined),
                            label: const Text('Gọi quán'),
                          ),
                        TextButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(
                                text:
                                    '${r.name}\n${r.address}\nhttps://www.google.com/maps/search/?api=1&query=${r.latitude},${r.longitude}',
                              ),
                            );
                            if (context.mounted) {
                              message(context, 'Đã sao chép thông tin quán.');
                            }
                          },
                          icon: const Icon(Icons.copy_outlined),
                          label: const Text('Sao chép'),
                        ),
                      ],
                    ),
                    if ('${r.data['description'] ?? ''}'.isNotEmpty) ...[
                      const Divider(height: 32),
                      Text('${r.data['description']}'),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      'Thực đơn',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (r.dishes.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text('Quán chưa cập nhật thực đơn.'),
                      ),
                    for (final dish in r.dishes.where(
                      (e) => e['is_available'] != false,
                    ))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: SizedBox(
                          width: 64,
                          child: Photo(
                            '${dish['thumbnail_url'] ?? ''}',
                            height: 64,
                          ),
                        ),
                        title: Text(
                          '${dish['is_signature'] == true ? '★ ' : ''}${dish['name']}',
                        ),
                        subtitle: Text('${dish['description'] ?? ''}'),
                        trailing: Text(money(dish['price'])),
                      ),
                    if (r.images.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text(
                        'Không gian & hình ảnh',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 150,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final image in r.images)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: GestureDetector(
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
                                    width: 190,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    for (final video in videos)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.play_circle_outline),
                        title: Text('${video['title'] ?? 'Video giới thiệu'}'),
                        onTap: () => openPage(
                          context,
                          VideoScreen('${video['video_url']}'),
                        ),
                      ),
                    const SizedBox(height: 24),
                    Text(
                      'Đánh giá cộng đồng',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (approved.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          children: [
                            for (final criterion in {
                              'taste_rating': 'Hương vị',
                              'service_rating': 'Phục vụ',
                              'ambience_rating': 'Không gian',
                              'value_rating': 'Giá trị',
                            }.entries)
                              Text(
                                '${criterion.value}: ${average(approved, criterion.key)}',
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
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
                    if (approved.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text('Chưa có đánh giá được duyệt.'),
                      ),
                    for (final review in approved)
                      ReviewCard(review, reload: () => setState(reload)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
  String average(List<Json> reviews, String field) {
    final values = reviews
        .where((r) => r[field] != null)
        .map((r) => number(r[field]))
        .toList();
    return values.isEmpty
        ? 'Chưa có'
        : (values.reduce((a, b) => a + b) / values.length).toStringAsFixed(1);
  }
}
