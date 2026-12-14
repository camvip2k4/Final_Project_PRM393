import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/catalog_controller.dart';
import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';
import '../auth/auth_screen.dart';
import '../restaurants/restaurant_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  List<Json> messages = [];
  String? sessionId, error;
  String? ownerId;
  bool busy = false;
  int generation = 0;

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty || busy) return;
    if (text.length > 2000) {
      message(context, 'Tin nhắn tối đa 2.000 ký tự.');
      return;
    }
    final repo = context.read<Repository>();
    final requestedOwner = repo.userId;
    final requestGeneration = ++generation;

    setState(() {
      busy = true;
      error = null;
      messages.add({'role': 'user', 'content': text});
      input.clear();
    });
    _scrollToBottom();

    try {
      final result = await repo.chat(text, sessionId);
      if (!mounted ||
          repo.userId != requestedOwner ||
          requestGeneration != generation) {
        return;
      }
      setState(() {
        sessionId = result['session_id'] as String;
        messages.add({
          'role': 'assistant',
          'content': result['reply'],
          'restaurant_ids': result['restaurant_ids'] ?? [],
        });
      });
      _scrollToBottom();
    } catch (e) {
      if (mounted &&
          requestGeneration == generation &&
          repo.userId == requestedOwner) {
        setState(() {
          if (messages.isNotEmpty && messages.last['role'] == 'user') {
            messages.removeLast();
          }
          input.text = text;
          error = readableError(e);
        });
      }
    } finally {
      if (mounted && requestGeneration == generation) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> history() async {
    if (busy) return;
    final repo = context.read<Repository>();
    final requestedOwner = repo.userId;
    final requestGeneration = ++generation;
    setState(() => busy = true);
    bool current() =>
        mounted &&
        generation == requestGeneration &&
        repo.userId == requestedOwner;
    try {
      var sessions = await repo.list(
        'chat_sessions',
        field: 'user_id',
        equal: requestedOwner,
      );
      if (!mounted || !current()) return;
      final id = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (c) => StatefulBuilder(
          builder: (c, updateSheet) => SafeArea(
            child: sessions.isEmpty
                ? const EmptyState(title: 'Chưa có cuộc trò chuyện')
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                        child: Text(
                          'Lịch sử trò chuyện',
                          style: Theme.of(c).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: sessions.length,
                          itemBuilder: (_, i) {
                            final s = sessions[i];
                            final sid = '${s['id']}';
                            return ListTile(
                              leading: const Icon(Icons.chat_bubble_outline),
                              title: Text(
                                '${s['title']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(formatDate(s['created_at'])),
                              trailing: IconButton(
                                tooltip: 'Xóa cuộc trò chuyện',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  if (!await confirm(
                                    c,
                                    'Xóa cuộc trò chuyện này?',
                                  )) {
                                    return;
                                  }
                                  try {
                                    await repo.deleteChatSession(sid);
                                    updateSheet(() {
                                      sessions = sessions
                                          .where((item) => '${item['id']}' != sid)
                                          .toList();
                                    });
                                    if (sessionId == sid && mounted) {
                                      setState(() {
                                        sessionId = null;
                                        messages = [];
                                      });
                                    }
                                  } catch (e) {
                                    if (mounted) {
                                      message(context, readableError(e));
                                    }
                                  }
                                },
                              ),
                              onTap: () => Navigator.pop(c, sid),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      );
      if (id == null || !current()) return;
      final data = await repo.list(
        'chat_messages',
        field: 'session_id',
        equal: id,
        ascending: true,
      );
      if (current()) {
        setState(() {
          sessionId = id;
          messages = data;
          error = null;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted && current()) message(context, readableError(e));
    } finally {
      if (current()) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final catalog = context.watch<CatalogController>();
    final currentOwner = context.read<Repository>().userId;
    if (ownerId != currentOwner) {
      ownerId = currentOwner;
      generation++;
      busy = false;
      input.clear();
      messages = [];
      sessionId = null;
      error = null;
    }

    if (!session.signedIn) {
      return SafeArea(
        child: EmptyState(
          icon: Icons.auto_awesome_outlined,
          title: 'Trợ lý ẩm thực Hòa Lạc',
          detail:
              'Đăng nhập để trò chuyện cùng trợ lý và nhận gợi ý quán ăn chuẩn xác từ dữ liệu trên HolaFood.',
          action: FilledButton(
            onPressed: () => openPage(context, const AuthScreen()),
            child: const Text('Đăng nhập'),
          ),
        ),
      );
    }
    if (!session.active) {
      return const SafeArea(
        child: EmptyState(
          title: 'Tài khoản đã bị khóa',
          detail: 'Không thể sử dụng trợ lý AI.',
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final itemCount = messages.length + (busy ? 1 : 0);

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: scheme.primary.withValues(alpha: 0.14),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: scheme.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trợ lý ăn uống',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Đề xuất quán & món theo sở thích của bạn',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Lịch sử trò chuyện',
                  onPressed: busy ? null : history,
                  icon: const Icon(Icons.history_rounded),
                ),
                IconButton(
                  tooltip: 'Cuộc trò chuyện mới',
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          generation++;
                          sessionId = null;
                          messages = [];
                          error = null;
                        }),
                  icon: const Icon(Icons.add_comment_outlined),
                ),
              ],
            ),
          ),
          Expanded(
            child: messages.isEmpty
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Icon(
                            Icons.ramen_dining_rounded,
                            size: 38,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Một bữa ngon,\nđúng ý bạn.',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Hãy chia sẻ món bạn thèm, ngân sách dự kiến hoặc đi nhóm mấy người — trợ lý sẽ lọc đúng quán đang có tại Hòa Lạc cho bạn.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          'Gợi ý nhanh',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        for (final prompt in [
                          (
                            icon: Icons.savings_outlined,
                            text: 'Gợi ý bữa trưa dưới 50.000 đồng',
                          ),
                          (
                            icon: Icons.local_fire_department_outlined,
                            text: 'Tìm quán lẩu nướng đi nhóm bạn ở Hòa Lạc',
                          ),
                          (
                            icon: Icons.local_cafe_outlined,
                            text: 'Quán cà phê yên tĩnh ngồi học bài gần FPT',
                          ),
                          (
                            icon: Icons.nights_stay_outlined,
                            text: 'Tối nay ăn phở hay bún ở đâu ngon?',
                          ),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: busy
                                  ? null
                                  : () {
                                      input.text = prompt.text;
                                      send();
                                    },
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: scheme.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      prompt.icon,
                                      size: 20,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        prompt.text,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 14,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: itemCount,
                    itemBuilder: (c, i) {
                      if (busy && i == messages.length) {
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: scheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Text('Đang tìm quán phù hợp…'),
                              ],
                            ),
                          ),
                        );
                      }
                      final m = messages[i];
                      final isUser = m['role'] == 'user';
                      final ids = (m['restaurant_ids'] as List? ?? [])
                          .map((e) => '$e')
                          .toList();
                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * .86,
                          ),
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isUser
                                ? scheme.primary
                                : scheme.surface,
                            border: isUser
                                ? null
                                : Border.all(color: scheme.outlineVariant),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(18),
                              topRight: const Radius.circular(18),
                              bottomLeft: Radius.circular(isUser ? 18 : 4),
                              bottomRight: Radius.circular(isUser ? 4 : 18),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SelectableText(
                                '${m['content']}',
                                style: TextStyle(
                                  color: isUser
                                      ? scheme.onPrimary
                                      : scheme.onSurface,
                                  height: 1.4,
                                ),
                              ),
                              if (ids.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                for (final id in ids)
                                  _ChatRestaurantCard(
                                    id: id,
                                    restaurant: catalog.findById(id),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (error != null)
            Container(
              width: double.infinity,
              color: scheme.errorContainer.withValues(alpha: 0.5),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 18, color: scheme.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      error!,
                      style: TextStyle(color: scheme.error, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: input,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      textInputAction: TextInputAction.send,
                      decoration: const InputDecoration(
                        hintText: 'Hỏi về món ngon, giá, khu vực…',
                        counterText: '',
                      ),
                      onSubmitted: (_) => send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Gửi tin nhắn',
                    onPressed: busy ? null : send,
                    icon: const Icon(Icons.send_rounded),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatRestaurantCard extends StatelessWidget {
  const _ChatRestaurantCard({required this.id, required this.restaurant});
  final String id;
  final Restaurant? restaurant;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (restaurant == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: OutlinedButton.icon(
          onPressed: () => openPage(context, RestaurantScreen(id)),
          icon: const Icon(Icons.restaurant_rounded, size: 18),
          label: const Text('Xem quán được gợi ý'),
        ),
      );
    }
    final r = restaurant!;
    final cat = r.categories.isNotEmpty
        ? '${r.categories.first['name']}'
        : r.name;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openPage(context, RestaurantScreen(r.id)),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Photo(
                  r.avatar,
                  height: 56,
                  width: 56,
                  borderRadius: BorderRadius.circular(10),
                  fallbackCategory: cat,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        r.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '★ ${r.rating.toStringAsFixed(1)} · ${money(r.minPrice)} – ${money(r.maxPrice)}',
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
