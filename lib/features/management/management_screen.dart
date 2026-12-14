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
    final adminResults = await Future.wait<dynamic>([
      repo.list('profiles', limit: 5),
      repo.list('site_metrics', order: 'id'),
      repo.client.from('restaurants').count().then((v) => v),
      repo.client.from('profiles').count().then((v) => v),
      repo.client.from('reviews').count().then((v) => v),
      repo.client.from('restaurant_requests').count().then((v) => v),
      repo.client.from('categories').count().then((v) => v),
      repo.client.from('reviews').count().eq('status', 'pending').then((v) => v),
      repo.client
          .from('restaurant_requests')
          .count()
          .eq('status', 'pending')
          .then((v) => v),
    ]);
    final users = adminResults[0] as List<Json>;
    final metrics = adminResults[1] as List<Json>;
    final counts = <String, int>{
      'restaurants': adminResults[2] as int,
      'profiles': adminResults[3] as int,
      'reviews': adminResults[4] as int,
      'restaurant_requests': adminResults[5] as int,
      'categories': adminResults[6] as int,
      'pending_reviews': adminResults[7] as int,
      'pending_requests': adminResults[8] as int,
      'visits': metrics.isEmpty ? 0 : number(metrics.first['total_visits']).toInt(),
    };
    return (restaurants, users, counts);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (mounted) _reload();
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _adminOverviewTab(
    BuildContext context,
    List<Restaurant> restaurants,
    List<Json> latestUsers,
    Map<String, int> counts,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final pendingReviews = counts['pending_reviews'] ?? 0;
    final pendingRequests = counts['pending_requests'] ?? 0;

    final kpis = [
      (
        icon: Icons.storefront_rounded,
        label: 'Quán ăn',
        value: counts['restaurants'] ?? 0,
        highlight: false,
        onTap: () => _open(const AdminCatalogScreen(section: 'restaurants')),
      ),
      (
        icon: Icons.group_rounded,
        label: 'Người dùng',
        value: counts['profiles'] ?? 0,
        highlight: false,
        onTap: () => _open(const AdminCatalogScreen(section: 'profiles')),
      ),
      (
        icon: Icons.rate_review_rounded,
        label: 'Đánh giá chờ duyệt',
        value: pendingReviews,
        highlight: pendingReviews > 0,
        onTap: () => _open(const ReviewManagementScreen(moderation: true)),
      ),
      (
        icon: Icons.assignment_late_rounded,
        label: 'Yêu cầu chờ duyệt',
        value: pendingRequests,
        highlight: pendingRequests > 0,
        onTap: () => _open(const RequestManagementScreen()),
      ),
      (
        icon: Icons.reviews_rounded,
        label: 'Tổng đánh giá',
        value: counts['reviews'] ?? 0,
        highlight: false,
        onTap: () => _open(const ReviewManagementScreen(moderation: true)),
      ),
      (
        icon: Icons.trending_up_rounded,
        label: 'Lượt truy cập',
        value: counts['visits'] ?? 0,
        highlight: false,
        onTap: null,
      ),
    ];

    final latestRestaurants = (List<Restaurant>.of(restaurants)
          ..sort(
            (a, b) => '${b.data['created_at']}'.compareTo(
              '${a.data['created_at']}',
            ),
          ))
        .take(5)
        .toList();

    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _heading('Tổng quan hệ thống'),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 96,
            ),
            itemCount: kpis.length,
            itemBuilder: (_, i) {
              final kpi = kpis[i];
              return Card(
                margin: EdgeInsets.zero,
                color: kpi.highlight
                    ? scheme.primaryContainer.withValues(alpha: 0.48)
                    : null,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: kpi.onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              kpi.icon,
                              size: 20,
                              color: kpi.highlight
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                            const Spacer(),
                            Text(
                              '${kpi.value}',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: kpi.highlight ? scheme.primary : null,
                                  ),
                            ),
                          ],
                        ),
                        Text(
                          kpi.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: kpi.highlight
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          _heading('Danh mục quản trị'),
          Card(
            child: Column(
              children: [
                _AdminMenuTile(
                  icon: Icons.storefront_outlined,
                  title: 'Quản lý quán ăn',
                  subtitle: '${counts['restaurants'] ?? 0} quán trong hệ thống',
                  onTap: () => _open(
                    const AdminCatalogScreen(section: 'restaurants'),
                  ),
                ),
                const Divider(height: 1),
                _AdminMenuTile(
                  icon: Icons.category_outlined,
                  title: 'Quản lý danh mục',
                  subtitle: '${counts['categories'] ?? 0} danh mục món ăn',
                  onTap: () => _open(
                    const AdminCatalogScreen(section: 'categories'),
                  ),
                ),
                const Divider(height: 1),
                _AdminMenuTile(
                  icon: Icons.people_outline_rounded,
                  title: 'Quản lý người dùng',
                  subtitle: '${counts['profiles'] ?? 0} tài khoản thành viên',
                  onTap: () => _open(
                    const AdminCatalogScreen(section: 'profiles'),
                  ),
                ),
                const Divider(height: 1),
                _AdminMenuTile(
                  icon: Icons.fact_check_outlined,
                  title: 'Kiểm duyệt đánh giá',
                  subtitle: pendingReviews > 0
                      ? '$pendingReviews đánh giá đang chờ duyệt'
                      : 'Tất cả đánh giá đã được xử lý',
                  badgeCount: pendingReviews,
                  onTap: () => _open(
                    const ReviewManagementScreen(moderation: true),
                  ),
                ),
                const Divider(height: 1),
                _AdminMenuTile(
                  icon: Icons.assignment_turned_in_outlined,
                  title: 'Duyệt yêu cầu đăng ký quán',
                  subtitle: pendingRequests > 0
                      ? '$pendingRequests yêu cầu mới từ người dùng'
                      : 'Không có yêu cầu tồn đọng',
                  badgeCount: pendingRequests,
                  onTap: () => _open(const RequestManagementScreen()),
                ),
              ],
            ),
          ),
          _heading('Người dùng mới nhất'),
          if (latestUsers.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Chưa có người dùng.'),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < latestUsers.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: scheme.primaryContainer,
                        child: Text(
                          '${latestUsers[i]['full_name'] ?? 'U'}'
                                  .trim()
                                  .isNotEmpty
                              ? '${latestUsers[i]['full_name']}'
                                  .trim()[0]
                                  .toUpperCase()
                              : 'U',
                          style: TextStyle(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      title: Text(
                        '${latestUsers[i]['full_name'] ?? 'Chưa đặt tên'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        formatDate(latestUsers[i]['created_at']),
                      ),
                      trailing: StatusBadge(
                        label: roleLabel(
                          latestUsers[i]['role'] as String? ?? '',
                        ),
                        color: scheme.primary,
                        compact: true,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          _heading('Quán ăn mới nhất'),
          if (latestRestaurants.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Chưa có quán ăn.'),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < latestRestaurants.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      leading: Photo(
                        latestRestaurants[i].avatar,
                        height: 46,
                        width: 46,
                        borderRadius: BorderRadius.circular(10),
                        fallbackCategory: latestRestaurants[i].name,
                      ),
                      title: Text(
                        latestRestaurants[i].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        latestRestaurants[i].address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _open(
                        RestaurantEditor(restaurant: latestRestaurants[i]),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _pickRestaurant(
    List<Restaurant> restaurants,
    Restaurant selected,
  ) async {
    var query = '';
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, update) {
          final scheme = Theme.of(c).colorScheme;
          final filtered = restaurants.where((r) {
            if (query.isEmpty) return true;
            return normalizeSearch('${r.name} ${r.address}').contains(query);
          }).toList();
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(c).height * 0.72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Text(
                      'Chọn quán ăn (${restaurants.length})',
                      style: Theme.of(c).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Tìm theo tên hoặc địa chỉ quán…',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                      onChanged: (v) =>
                          update(() => query = normalizeSearch(v.trim())),
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? const EmptyState(title: 'Không tìm thấy quán phù hợp')
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (_, i) {
                              final r = filtered[i];
                              final isCurrent = r.id == selected.id;
                              final isActive = r.data['is_active'] != false;
                              return Card(
                                margin: EdgeInsets.zero,
                                color: isCurrent
                                    ? scheme.primaryContainer.withValues(
                                        alpha: 0.38,
                                      )
                                    : null,
                                clipBehavior: Clip.antiAlias,
                                child: ListTile(
                                  leading: Photo(
                                    r.avatar,
                                    height: 48,
                                    width: 48,
                                    borderRadius: BorderRadius.circular(10),
                                    fallbackCategory: r.name,
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          r.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: isCurrent
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                          ),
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
                                  subtitle: Text(
                                    '${isActive ? 'Hoạt động' : 'Tạm ẩn'} · ${r.address}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: isCurrent
                                      ? Icon(
                                          Icons.check_circle_rounded,
                                          color: scheme.primary,
                                        )
                                      : const Icon(Icons.chevron_right_rounded),
                                  onTap: () => Navigator.pop(c, r.id),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selected = picked);
    }
  }

  Widget _restaurantManagerTab(
    BuildContext context,
    List<Restaurant> restaurants,
    bool isAdmin,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final selected =
        restaurants.where((r) => r.id == _selected).firstOrNull ??
        restaurants.firstOrNull;

    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          FilledButton.icon(
            onPressed: () => _open(
              RestaurantEditor(requestMode: !isAdmin),
            ),
            icon: const Icon(Icons.add_business_rounded),
            label: Text(
              isAdmin ? 'Thêm quán ăn mới' : 'Đăng ký thêm quán ăn',
            ),
          ),
          const SizedBox(height: 16),
          if (restaurants.isEmpty)
            EmptyState(
              title: 'Chưa có quán ăn',
              detail: isAdmin
                  ? 'Nhấn "Thêm quán ăn mới" để bắt đầu quản lý thực đơn và đánh giá.'
                  : 'Nhấn "Đăng ký thêm quán ăn" để gửi yêu cầu mở quán tới quản trị viên.',
            )
          else if (selected != null) ...[
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: restaurants.length > 1
                    ? () => _pickRestaurant(restaurants, selected)
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.storefront_rounded,
                        color: scheme.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Đang chọn (${restaurants.length} quán)',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              selected.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                      if (restaurants.length > 1)
                        StatusBadge(
                          label: 'Đổi quán',
                          color: scheme.primary,
                          icon: Icons.unfold_more_rounded,
                          compact: true,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Photo(
                          selected.avatar,
                          height: 60,
                          width: 60,
                          borderRadius: BorderRadius.circular(12),
                          fallbackCategory: selected.name,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selected.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  StatusBadge(
                                    label: selected.data['is_active'] == false
                                        ? 'Tạm ẩn'
                                        : 'Hoạt động',
                                    color: selected.data['is_active'] == false
                                        ? scheme.error
                                        : const Color(0xFF15803D),
                                    compact: true,
                                  ),
                                  StatusBadge(
                                    label: selected.data['is_verified'] == true
                                        ? 'Đã xác minh'
                                        : 'Chưa xác minh',
                                    color: selected.data['is_verified'] == true
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                    compact: true,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _MiniStat(
                            label: 'Lượt xem',
                            value: '${selected.data['view_count'] ?? 0}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniStat(
                            label: 'Món ăn',
                            value: '${selected.dishes.length}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniStat(
                            label: 'Điểm TB',
                            value: selected.rating.toStringAsFixed(1),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniStat(
                            label: 'Đánh giá',
                            value: '${selected.data['total_reviews'] ?? 0}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () =>
                              _open(RestaurantEditor(restaurant: selected)),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Sửa thông tin'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () =>
                              _open(RestaurantMediaScreen(restaurant: selected)),
                          icon: const Icon(Icons.restaurant_menu_rounded, size: 18),
                          label: const Text('Món ăn / ảnh / video'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _open(
                            ReviewManagementScreen(restaurantId: selected.id),
                          ),
                          icon: const Icon(Icons.forum_outlined, size: 18),
                          label: const Text('Đánh giá / phản hồi'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            _heading('Đánh giá gần đây'),
            _RecentReviews(
              key: ValueKey('reviews-${selected.id}'),
              restaurantId: selected.id,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (session.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!session.isOwner) {
      return const Scaffold(
        body: EmptyState(
          title: 'Chỉ chủ quán và quản trị viên được truy cập.',
          detail: 'Tài khoản phải đang hoạt động.',
        ),
      );
    }

    if (session.isAdmin) {
      return DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Quản trị hệ thống'),
            actions: [
              IconButton(
                onPressed: _reload,
                tooltip: 'Tải lại',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Tổng quan'),
                Tab(text: 'Quản lý quán'),
              ],
            ),
          ),
          body: AsyncPanel(
            future: _future,
            retry: _reload,
            builder: (data) => TabBarView(
              children: [
                _adminOverviewTab(context, data.$1, data.$2, data.$3),
                _restaurantManagerTab(context, data.$1, true),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý quán ăn'),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: AsyncPanel(
        future: _future,
        retry: _reload,
        builder: (data) => _restaurantManagerTab(context, data.$1, false),
      ),
    );
  }
}

class _AdminMenuTile extends StatelessWidget {
  const _AdminMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: scheme.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badgeCount > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$badgeCount',
                style: TextStyle(
                  color: scheme.onPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
      onTap: onTap,
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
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
      if (approved.isEmpty) {
        return const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('Chưa có đánh giá được duyệt.'),
          ),
        );
      }
      return Card(
        child: Column(
          children: [
            for (var i = 0; i < approved.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              ListTile(
                title: Text(
                  '${approved[i]['rating'] ?? approved[i]['overall_rating'] ?? 5}/5 ★ · ${approved[i]['content'] ?? ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  (approved[i]['owner_reply'] as String? ?? '').isEmpty
                      ? 'Chưa phản hồi'
                      : 'Đã phản hồi',
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}
