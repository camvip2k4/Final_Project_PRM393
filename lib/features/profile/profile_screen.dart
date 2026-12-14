import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_preferences.dart';
import '../../core/catalog_controller.dart';
import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';
import '../auth/auth_screen.dart';
import '../management/management_screen.dart';
import '../management/restaurant_editor.dart';
import '../restaurants/restaurant_screen.dart';
import '../reviews/review_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool busy = false;

  Widget _themeCard(BuildContext context, AppPreferences prefs) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.palette_outlined, size: 20),
              const SizedBox(width: 8),
              Text(
                'Giao diện ứng dụng',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined, size: 18),
                  label: Text('Hệ thống'),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined, size: 18),
                  label: Text('Sáng'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined, size: 18),
                  label: Text('Tối'),
                ),
              ],
              selected: {prefs.themeMode},
              showSelectedIcon: false,
              onSelectionChanged: (values) =>
                  prefs.setThemeMode(values.first),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final prefs = context.watch<AppPreferences>();
    final scheme = Theme.of(context).colorScheme;

    if (!session.signedIn) {
      return SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.person_outline_rounded,
                        size: 44,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Cùng khám phá HolaFood',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Đăng nhập để viết đánh giá, đăng ký quán ăn và trò chuyện với trợ lý AI.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => openPage(context, const AuthScreen()),
                        child: const Text('Đăng nhập / Đăng ký'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _themeCard(context, prefs),
          ],
        ),
      );
    }

    if (session.loading) {
      return const SafeArea(child: Center(child: CircularProgressIndicator()));
    }
    if (session.error != null) {
      return SafeArea(
        child: EmptyState(
          title: 'Chưa tải được hồ sơ',
          detail: session.error,
          action: FilledButton(
            onPressed: session.refresh,
            child: const Text('Thử lại'),
          ),
        ),
      );
    }

    final profile = session.profile ?? {};
    final email =
        context.read<Repository>().client.auth.currentUser?.email ?? '';

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: session.refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  ClipOval(
                    child: Photo(
                      '${profile['avatar_url'] ?? ''}',
                      height: 76,
                      width: 76,
                      fallbackIcon: Icons.person_rounded,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${profile['full_name'] ?? 'Thành viên'}',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (email.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            StatusBadge(
                              label: roleLabel(session.role),
                              color: scheme.primary,
                              compact: true,
                            ),
                            if (!session.active)
                              StatusBadge(
                                label: 'Tài khoản bị khóa',
                                color: scheme.error,
                                compact: true,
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
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.favorite_outline_rounded),
                  title: const Text('Quán yêu thích'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${prefs.favoriteIds.length}',
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: () =>
                      openPage(context, const FavoriteRestaurantsScreen()),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.rate_review_outlined),
                  title: const Text('Đánh giá của tôi'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => openPage(context, const MyReviewsScreen()),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Sửa hồ sơ'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: session.active
                      ? () => openPage(context, const ProfileEditor())
                      : null,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_reset_rounded),
                  title: const Text('Đổi mật khẩu'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: session.active
                      ? () =>
                            openPage(context, const AuthScreen(recovery: true))
                      : null,
                ),
              ],
            ),
          ),
          Card(
            child: Column(
              children: [
                if (!session.isAdmin) ...[
                  ListTile(
                    leading: const Icon(Icons.add_business_outlined),
                    title: Text(
                      session.isOwner
                          ? 'Đăng ký thêm quán ăn'
                          : 'Đăng ký quán ăn',
                    ),
                    subtitle: const Text('Gửi hồ sơ quán mới để quản trị viên duyệt'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: session.active
                        ? () => openPage(
                            context,
                            const RestaurantEditor(requestMode: true),
                          )
                        : null,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.assignment_outlined),
                    title: const Text('Yêu cầu đăng ký của tôi'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => openPage(context, const MyRequestsScreen()),
                  ),
                ],
                if (session.isOwner && !session.isAdmin)
                  const Divider(height: 1),
                if (session.isOwner) ...[
                  ListTile(
                    leading: Icon(
                      Icons.storefront_rounded,
                      color: scheme.primary,
                    ),
                    title: Text(
                      session.isAdmin
                          ? 'Quản trị hệ thống'
                          : 'Quản lý quán của tôi',
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: session.isAdmin
                        ? const Text(
                            'Quản lý quán ăn, danh mục, người dùng & kiểm duyệt',
                          )
                        : null,
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: scheme.primary,
                    ),
                    onTap: () => openPage(context, const ManagementScreen()),
                  ),
                ],
              ],
            ),
          ),
          _themeCard(context, prefs),
          Card(
            child: ListTile(
              leading: Icon(Icons.logout_rounded, color: scheme.error),
              title: Text(
                'Đăng xuất',
                style: TextStyle(
                  color: scheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
              enabled: !busy,
              onTap: () async {
                setState(() => busy = true);
                await perform(
                  context,
                  session.signOut,
                  success: 'Đã đăng xuất.',
                );
                if (mounted) setState(() => busy = false);
              },
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class FavoriteRestaurantsScreen extends StatelessWidget {
  const FavoriteRestaurantsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<AppPreferences>();
    final catalog = context.watch<CatalogController>();
    final favorites = catalog.restaurants
        .where((r) => prefs.isFavorite(r.id))
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text('Quán yêu thích (${favorites.length})')),
      body: favorites.isEmpty
          ? const EmptyState(
              icon: Icons.favorite_border_rounded,
              title: 'Chưa có quán yêu thích',
              detail:
                  'Chạm vào biểu tượng trái tim ở thẻ quán để lưu lại danh sách quán tủ của bạn.',
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: favorites.length,
              itemBuilder: (_, i) => RestaurantCard(
                favorites[i],
                distanceKm: catalog.position == null
                    ? null
                    : catalog.distanceTo(favorites[i]),
              ),
            ),
    );
  }
}

class ProfileEditor extends StatefulWidget {
  const ProfileEditor({super.key});
  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  final key = GlobalKey<FormState>();
  late final TextEditingController name, phone;
  String? avatar;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    final p = context.read<SessionController>().profile;
    name = TextEditingController(text: '${p?['full_name'] ?? ''}');
    phone = TextEditingController(text: '${p?['phone'] ?? ''}');
    avatar = p?['avatar_url'] as String?;
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sửa hồ sơ')),
    body: Form(
      key: key,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: ClipOval(
              child: Photo(
                avatar ?? '',
                height: 100,
                width: 100,
                fallbackIcon: Icons.person_rounded,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    try {
                      final value = await pickUpload(
                        context,
                        bucket: 'avatars',
                      );
                      if (value != null && mounted) {
                        setState(() => avatar = value);
                      }
                    } catch (e) {
                      if (context.mounted) message(context, readableError(e));
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Đổi ảnh đại diện'),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: name,
            maxLength: 120,
            validator: fullNameError,
            decoration: const InputDecoration(
              labelText: 'Họ và tên',
              counterText: '',
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: phone,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            validator: (v) => phoneError(v),
            decoration: const InputDecoration(
              labelText: 'Số điện thoại',
              counterText: '',
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    if (!key.currentState!.validate()) return;
                    setState(() => busy = true);
                    final session = context.read<SessionController>();
                    final repo = context.read<Repository>();
                    final ok = await perform(context, () async {
                      await repo.update('profiles', repo.userId!, {
                        'full_name': name.text.trim(),
                        'phone': phone.text.trim(),
                        'avatar_url': avatar,
                      });
                      await session.refresh();
                    });
                    if (!context.mounted) return;
                    if (ok) {
                      Navigator.pop(context);
                    } else {
                      setState(() => busy = false);
                    }
                  },
            child: Text(busy ? 'Đang lưu…' : 'Lưu hồ sơ'),
          ),
        ],
      ),
    ),
  );
}

class MyReviewsScreen extends StatefulWidget {
  const MyReviewsScreen({super.key});
  @override
  State<MyReviewsScreen> createState() => _MyReviewsScreenState();
}

class _MyReviewsScreenState extends State<MyReviewsScreen> {
  late Future<List<Json>> future;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    future = context.read<Repository>().reviews(mine: true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Đánh giá của tôi')),
    body: AsyncPanel(
      future: future,
      retry: () => setState(load),
      builder: (data) {
        final helpful = data.fold<double>(
          0,
          (sum, r) => sum + number(r['helpful_count']),
        );
        final avg = data.isEmpty
            ? 0.0
            : data.fold<double>(
                    0,
                    (sum, r) => sum + number(r['overall_rating']),
                  ) /
                  data.length;
        return RefreshIndicator(
          onRefresh: () async {
            setState(load);
            await future;
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _SummaryMetric(label: 'Đánh giá', value: '${data.length}'),
                      _SummaryMetric(
                        label: 'Điểm TB',
                        value: avg.toStringAsFixed(1),
                      ),
                      _SummaryMetric(
                        label: 'Hữu ích',
                        value: '${helpful.round()}',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (data.isEmpty)
                const EmptyState(
                  title: 'Bạn chưa có đánh giá',
                  detail: 'Mở một quán và chia sẻ trải nghiệm của bạn.',
                ),
              for (final r in data)
                ReviewCard(
                  r,
                  showStatus: true,
                  allowManage: true,
                  reload: () => setState(load),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      const SizedBox(height: 2),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class MyRequestsScreen extends StatefulWidget {
  const MyRequestsScreen({super.key});
  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  late Future<List<Json>> future;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    final repo = context.read<Repository>();
    future = repo.list(
      'restaurant_requests',
      field: 'user_id',
      equal: repo.userId,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Yêu cầu đăng ký quán')),
    body: AsyncPanel(
      future: future,
      retry: () => setState(load),
      builder: (data) => data.isEmpty
          ? const EmptyState(title: 'Chưa có yêu cầu')
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final r in data)
                  Card(
                    child: ListTile(
                      title: Text(
                        '${(r['request_data'] as Map?)?['name'] ?? 'Quán ăn'}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${statusLabel(r['status'])} · ${formatDate(r['created_at'])}${r['reject_reason'] == null ? '' : '\nLý do: ${r['reject_reason']}'}',
                      ),
                      isThreeLine: r['reject_reason'] != null,
                    ),
                  ),
              ],
            ),
    ),
  );
}
