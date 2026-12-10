import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';
import '../auth/auth_screen.dart';
import '../management/management_screen.dart';
import '../management/restaurant_editor.dart';
import '../reviews/review_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (!session.signedIn) {
      return EmptyState(
        icon: Icons.person_outline,
        title: 'Cùng khám phá HolaFood',
        detail:
            'Đăng nhập để đánh giá, đăng ký quán và trò chuyện với trợ lý AI.',
        action: FilledButton(
          onPressed: () => openPage(context, const AuthScreen()),
          child: const Text('Đăng nhập / Đăng ký'),
        ),
      );
    }
    if (session.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (session.error != null) {
      return EmptyState(
        title: 'Chưa tải được hồ sơ',
        detail: session.error,
        action: FilledButton(
          onPressed: session.refresh,
          child: const Text('Thử lại'),
        ),
      );
    }
    final profile = session.profile ?? {};
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                ClipOval(
                  child: Photo(
                    '${profile['avatar_url'] ?? ''}',
                    height: 84,
                    width: 84,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${profile['full_name'] ?? 'Thành viên'}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  context.read<Repository>().client.auth.currentUser?.email ??
                      '',
                ),
                const SizedBox(height: 8),
                Text(roleLabel(session.role)),
                if (!session.active)
                  const Text('Tài khoản đã bị khóa. Liên hệ quản trị viên.'),
              ],
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.edit_outlined),
          title: const Text('Sửa hồ sơ'),
          onTap: session.active
              ? () => openPage(context, const ProfileEditor())
              : null,
        ),
        ListTile(
          leading: const Icon(Icons.rate_review_outlined),
          title: const Text('Đánh giá của tôi'),
          onTap: () => openPage(context, const MyReviewsScreen()),
        ),
        ListTile(
          leading: const Icon(Icons.add_business_outlined),
          title: const Text('Đăng ký quán ăn'),
          onTap: session.active
              ? () =>
                    openPage(context, const RestaurantEditor(requestMode: true))
              : null,
        ),
        ListTile(
          leading: const Icon(Icons.assignment_outlined),
          title: const Text('Yêu cầu đăng ký của tôi'),
          onTap: () => openPage(context, const MyRequestsScreen()),
        ),
        if (session.isOwner)
          ListTile(
            leading: const Icon(Icons.storefront_outlined),
            title: Text(
              session.isAdmin ? 'Quản trị hệ thống' : 'Quản lý quán của tôi',
            ),
            onTap: () => openPage(context, const ManagementScreen()),
          ),
        ListTile(
          leading: const Icon(Icons.lock_reset),
          title: const Text('Đổi mật khẩu'),
          onTap: session.active
              ? () => openPage(context, const AuthScreen(recovery: true))
              : null,
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Đăng xuất'),
          enabled: !busy,
          onTap: () async {
            setState(() => busy = true);
            await perform(context, session.signOut, success: 'Đã đăng xuất.');
            if (mounted) setState(() => busy = false);
          },
        ),
      ],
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
              child: Photo(avatar ?? '', height: 100, width: 100),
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
            validator: requiredText,
            decoration: const InputDecoration(labelText: 'Họ và tên'),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Số điện thoại'),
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
            ? 0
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
              Text(
                '${data.length} đánh giá · Điểm trung bình ${avg.toStringAsFixed(1)} · ${helpful.round()} lượt hữu ích',
              ),
              const SizedBox(height: 16),
              if (data.isEmpty)
                const EmptyState(
                  title: 'Bạn chưa có đánh giá',
                  detail: 'Mở một quán và chia sẻ trải nghiệm của bạn.',
                ),
              for (final r in data)
                ReviewCard(r, showStatus: true, reload: () => setState(load)),
            ],
          ),
        );
      },
    ),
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
                      ),
                      subtitle: Text(
                        '${statusLabel(r['status'])}${r['reject_reason'] == null ? '' : '\nLý do: ${r['reject_reason']}'}',
                      ),
                      isThreeLine: r['reject_reason'] != null,
                    ),
                  ),
              ],
            ),
    ),
  );
}
