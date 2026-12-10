import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';
import 'admin_catalog.dart';
import 'request_management.dart';
import 'restaurant_editor.dart';
import 'restaurant_media.dart';
import 'review_management.dart';

class ManagementScreen extends StatefulWidget {
  const ManagementScreen({super.key});
  @override
  State<ManagementScreen> createState() => _ManagementScreenState();
}

class _ManagementScreenState extends State<ManagementScreen> {
  late Future<(List<Restaurant>, List<Json>, Map<String, int>)> _future;
  String? _selected;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<(List<Restaurant>, List<Json>, Map<String, int>)> _load() async {
    final repo = context.read<Repository>();
    final admin = context.read<SessionController>().isAdmin;
    final restaurants = await repo.restaurants(
      includeInactive: true,
      ownerId: admin ? null : repo.userId,
    );
    if (!admin) return (restaurants, <Json>[], <String, int>{});
    final users = await repo.list('profiles', limit: 5);
    final metrics = await repo.list('site_metrics', order: 'id');
    final counts = <String, int>{};
    for (final table in [
      'restaurants',
      'profiles',
      'reviews',
      'restaurant_requests',
      'categories',
    ]) {
      counts[table] = await repo.client.from(table).count();
    }
    counts['pending_reviews'] = await repo.client
        .from('reviews')
        .count()
        .eq('status', 'pending');
    counts['pending_requests'] = await repo.client
        .from('restaurant_requests')
        .count()
        .eq('status', 'pending');
    counts['visits'] = metrics.isEmpty
        ? 0
        : number(metrics.first['total_visits']).toInt();
    return (restaurants, users, counts);
  }

  void _reload() {
  setState(() {
    _future = _load();
  });
}

  Future<void> _open(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) _reload();
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
  Widget _stat(String label, Object value) => ListTile(
    dense: true,
    title: Text(label),
    trailing: Text('$value', style: Theme.of(context).textTheme.titleMedium),
  );
  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (session.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!session.isOwner) {
      return const EmptyState(
        title: 'Chỉ chủ quán và quản trị viên được truy cập.',
        detail: 'Tài khoản phải đang hoạt động.',
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(session.isAdmin ? 'Quản trị hệ thống' : 'Quản lý quán ăn'),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: AsyncPanel(
        future: _future,
        retry: _reload,
        builder: (data) {
          final restaurants = data.$1;
          final selected =
              restaurants.where((r) => r.id == _selected).firstOrNull ??
              restaurants.firstOrNull;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (session.isAdmin) ...[
                _heading('Tổng quan'),
                for (final e in {
                  'restaurants': 'Quán ăn',
                  'profiles': 'Người dùng',
                  'reviews': 'Đánh giá',
                  'categories': 'Danh mục',
                  'restaurant_requests': 'Yêu cầu đăng ký',
                  'pending_reviews': 'Đánh giá chờ duyệt',
                  'pending_requests': 'Yêu cầu chờ duyệt',
                  'visits': 'Lượt truy cập ứng dụng',
                }.entries)
                  _stat(e.value, data.$3[e.key] ?? 0),
                _heading('Quản trị'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonal(
                      onPressed: () => _open(
                        const AdminCatalogScreen(section: 'restaurants'),
                      ),
                      child: const Text('Quán ăn'),
                    ),
                    FilledButton.tonal(
                      onPressed: () => _open(
                        const AdminCatalogScreen(section: 'categories'),
                      ),
                      child: const Text('Danh mục'),
                    ),
                    FilledButton.tonal(
                      onPressed: () =>
                          _open(const AdminCatalogScreen(section: 'profiles')),
                      child: const Text('Người dùng'),
                    ),
                    FilledButton.tonal(
                      onPressed: () =>
                          _open(const ReviewManagementScreen(moderation: true)),
                      child: const Text('Kiểm duyệt đánh giá'),
                    ),
                    FilledButton.tonal(
                      onPressed: () => _open(const RequestManagementScreen()),
                      child: const Text('Yêu cầu đăng ký'),
                    ),
                  ],
                ),
                _heading('Người dùng mới nhất'),
                if (data.$2.isEmpty) const Text('Chưa có người dùng.'),
                for (final user in data.$2)
                  ListTile(
                    title: Text('${user['full_name'] ?? ''}'),
                    subtitle: Text(
                      '${roleLabel(user['role'] as String? ?? '')} · ${user['created_at'] ?? ''}',
                    ),
                  ),
                _heading('Quán ăn mới nhất'),
                for (final r
                    in (List<Restaurant>.of(restaurants)..sort(
                          (a, b) => '${b.data['created_at']}'.compareTo(
                            '${a.data['created_at']}',
                          ),
                        ))
                        .take(5))
                  ListTile(
                    title: Text(r.name),
                    subtitle: Text(r.address),
                    onTap: () => _open(RestaurantEditor(restaurant: r)),
                  ),
              ],
              _heading(
                session.isAdmin ? 'Quản lý nội dung quán' : 'Quán ăn của bạn',
              ),
              FilledButton.icon(
                onPressed: () => _open(const RestaurantEditor()),
                icon: const Icon(Icons.add),
                label: const Text('Thêm quán ăn'),
              ),
              if (restaurants.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Chưa có quán ăn. Thêm quán để bắt đầu quản lý.'),
                ),
              if (selected != null) ...[
                DropdownButtonFormField<String>(
                  key: ValueKey(selected.id),
                  initialValue: selected.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Chọn quán ăn'),
                  items: restaurants
                      .map(
                        (r) => DropdownMenuItem(
                          value: r.id,
                          child: Text(r.name, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selected = v),
                ),
                _stat('Lượt xem', selected.data['view_count'] ?? 0),
                _stat('Món ăn', selected.dishes.length),
                _stat(
                  'Điểm đánh giá trung bình',
                  selected.rating.toStringAsFixed(1),
                ),
                _stat(
                  'Tổng đánh giá đã duyệt',
                  selected.data['total_reviews'] ?? 0,
                ),
                _stat(
                  'Trạng thái',
                  selected.data['is_active'] == false ? 'Tạm ẩn' : 'Hoạt động',
                ),
                _stat(
                  'Xác minh',
                  selected.data['is_verified'] == true
                      ? 'Đã xác minh'
                      : 'Chưa xác minh',
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () =>
                          _open(RestaurantEditor(restaurant: selected)),
                      child: const Text('Sửa thông tin'),
                    ),
                    OutlinedButton(
                      onPressed: () =>
                          _open(RestaurantMediaScreen(restaurant: selected)),
                      child: const Text('Món ăn / ảnh / video'),
                    ),
                    OutlinedButton(
                      onPressed: () => _open(
                        ReviewManagementScreen(restaurantId: selected.id),
                      ),
                      child: const Text('Đánh giá / phản hồi'),
                    ),
                  ],
                ),
                _heading('Đánh giá gần đây'),
                _RecentReviews(
                  key: ValueKey('reviews-${selected.id}'),
                  restaurantId: selected.id,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _RecentReviews extends StatefulWidget {
  const _RecentReviews({super.key, required this.restaurantId});
  final String restaurantId;
  @override
  State<_RecentReviews> createState() => _RecentReviewsState();
}

class _RecentReviewsState extends State<_RecentReviews> {
  late Future<List<Json>> _future;
  @override
  void initState() {
    super.initState();
    _reload();
  }

void _reload() {
  setState(() {
    _future = context.read<Repository>().reviews(
      restaurantId: widget.restaurantId,
    );
  });
}

  @override
  Widget build(BuildContext context) => AsyncPanel(
    future: _future,
    retry: _reload,
    builder: (data) {
      final approved = data
          .where((r) => r['status'] == 'approved')
          .take(5)
          .toList();
      if (approved.isEmpty) return const Text('Chưa có đánh giá được duyệt.');
      return Column(
        children: [
          for (final r in approved)
            ListTile(
              title: Text(
  '${r['rating'] ?? r['overall_rating'] ?? r['stars'] ?? r['score'] ?? 5}/5 · ${r['content'] ?? ''}',
),
              subtitle: Text(
                (r['owner_reply'] as String? ?? '').isEmpty
                    ? 'Chưa phản hồi'
                    : 'Đã phản hồi',
              ),
            ),
        ],
      );
    },
  );
}
