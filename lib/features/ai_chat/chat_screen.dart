import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
    });
    try {
      final result = await repo.chat(text, sessionId);
      if (!mounted ||
          repo.userId != requestedOwner ||
          requestGeneration != generation) {
        return;
      }
      setState(() {
        sessionId = result['session_id'] as String;
        messages.add({'role': 'user', 'content': text});
        messages.add({
          'role': 'assistant',
          'content': result['reply'],
          'restaurant_ids': result['restaurant_ids'] ?? [],
        });
        input.clear();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) {
          scroll.animateTo(
            scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (_) {
      if (mounted &&
          requestGeneration == generation &&
          repo.userId == requestedOwner) {
        setState(
          () => error = 'Chưa nhận được phản hồi. Kiểm tra mạng hoặc thử lại sau. Tin nhắn của bạn vẫn được giữ.',
        );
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
      final sessions = await repo.list(
        'chat_sessions',
        field: 'user_id',
        equal: requestedOwner,
      );
      if (!mounted || !current()) return;
      final id = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: sessions.isEmpty
              ? const EmptyState(title: 'Chưa có cuộc trò chuyện')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final s in sessions)
                      ListTile(
                        leading: const Icon(Icons.chat_bubble_outline),
                        title: Text(
                          '${s['title']}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => Navigator.pop(c, '${s['id']}'),
                      ),
                  ],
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
      return EmptyState(
        icon: Icons.forum_outlined,
        title: 'Hôm nay ăn gì?',
        detail: 'Đăng nhập để trò chuyện với trợ lý và nhận đề xuất từ quán thật trên HolaFood.',
        action: FilledButton(
          onPressed: () => openPage(context, const AuthScreen()),
          child: const Text('Đăng nhập'),
        ),
      );
    }
    if (!session.active) {
      return const EmptyState(
        title: 'Tài khoản đã bị khóa',
        detail: 'Không thể sử dụng trợ lý AI.',
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              const Expanded(child: Text('Gợi ý từ dữ liệu HolaFood')),
              IconButton(
                tooltip: 'Lịch sử trò chuyện',
                onPressed: busy ? null : history,
                icon: const Icon(Icons.history),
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
                      Icon(
                        Icons.ramen_dining,
                        size: 48,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Một bữa ngon,\nđúng ý bạn.',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Cho biết món bạn thích, ngân sách và khu vực. AI chỉ đề xuất quán có trong hệ thống; giá và giờ mở cửa có thể thay đổi.',
                      ),
                      const SizedBox(height: 24),
                      for (final text in [
                        'Gợi ý bữa trưa dưới 50.000 đồng',
                        'Tôi muốn ăn bún ở Hòa Lạc',
                        'Quán nào phù hợp đi cùng bạn bè?',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: OutlinedButton(
                            onPressed: busy
                                ? null
                                : () {
                                    input.text = text;
                                    send();
                                  },
                            child: Text(text),
                          ),
                        ),
                      const SizedBox(height: 16),
                      Text(
                        'Tin nhắn được gửi đến Groq để xử lý. Không nhập mật khẩu hoặc thông tin nhạy cảm.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (c, i) {
                    final m = messages[i];
                    final user = m['role'] == 'user';
                    return Align(
                      alignment: user
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .88,
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: user
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Theme.of(context).colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SelectableText('${m['content']}'),
                            for (final id in m['restaurant_ids'] as List? ?? [])
                              TextButton.icon(
                                onPressed: () =>
                                    openPage(context, RestaurantScreen('$id')),
                                icon: const Icon(Icons.restaurant),
                                label: const Text('Xem quán được gợi ý'),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (busy) const LinearProgressIndicator(),
        if (error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      hintText: 'Bạn muốn ăn gì?',
                      counterText: '',
                    ),
                    onSubmitted: (_) => send(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Gửi tin nhắn',
                  onPressed: busy ? null : send,
                  icon: const Icon(Icons.send_outlined),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
