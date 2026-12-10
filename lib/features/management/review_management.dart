import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';

class ReviewManagementScreen extends StatefulWidget {
  const ReviewManagementScreen({
    super.key,
    this.restaurantId,
    this.moderation = false,
  });
  final String? restaurantId;
  final bool moderation;
  @override
  State<ReviewManagementScreen> createState() => _ReviewManagementScreenState();
}

class _ReviewManagementScreenState extends State<ReviewManagementScreen> {
  late Future<List<Json>> _future;
  String _status = 'all';
  bool _unreplied = false, _busy = false;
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
  Future<void> _reply(Json review) async {
    final reply = await askText(
      context,
      'Phản hồi đánh giá',
      initial: review['owner_reply'] as String? ?? '',
    );
    if (reply == null || !mounted) return;
    if (reply.length > 5000) {
      message(context, 'Phản hồi tối đa 5.000 ký tự.');
      return;
    }
    await _run(
      () => context.read<Repository>().reply('${review['id']}', reply),
    );
  }

  Future<void> _moderate(Json review, bool approve) async {
    final reason = approve
        ? null
        : await askText(context, 'Lý do từ chối đánh giá');
    if ((!approve && reason == null) || !mounted) return;
    if (approve &&
        !await confirm(context, 'Duyệt và công khai đánh giá này?')) {
      return;
    }
    if (!mounted) return;
    await _run(
      () => context.read<Repository>().moderateReview(
        '${review['id']}',
        approve ? 'approved' : 'rejected',
        reason,
      ),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await perform(context, action);
    if (mounted) {
      setState(() => _busy = false);
      if (ok) _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final allowed = widget.moderation
        ? session.isAdmin
        : session.isOwner && widget.restaurantId != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.moderation ? 'Kiểm duyệt đánh giá' : 'Đánh giá của khách',
        ),
      ),
      body: !allowed
          ? const EmptyState(title: 'Bạn không có quyền truy cập.')
          : Column(
              children: [
                if (_busy) const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: widget.moderation
                      ? DropdownButtonFormField<String>(
                          initialValue: _status,
                          decoration: const InputDecoration(
                            labelText: 'Trạng thái',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: 'all',
                              child: Text('Tất cả'),
                            ),
                            for (final s in ['pending', 'approved', 'rejected'])
                              DropdownMenuItem(
                                value: s,
                                child: Text(statusLabel(s)),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => _status = v ?? 'all'),
                        )
                      : SwitchListTile(
                          title: const Text('Chỉ đánh giá chưa phản hồi'),
                          value: _unreplied,
                          onChanged: (v) => setState(() => _unreplied = v),
                        ),
                ),
                Expanded(
                  child: AsyncPanel(
                    future: _future,
                    retry: _reload,
                    builder: (data) {
                      final reviews = data
                          .where(
                            (r) => widget.moderation
                                ? _status == 'all' || r['status'] == _status
                                : r['status'] == 'approved' &&
                                      (!_unreplied ||
                                          (r['owner_reply'] as String? ?? '')
                                              .trim()
                                              .isEmpty),
                          )
                          .toList();
                      if (reviews.isEmpty) {
                        return const EmptyState(
                          title: 'Không có đánh giá phù hợp.',
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: reviews.length,
                        itemBuilder: (c, i) {
                          final r = reviews[i];
                          final author = r['profiles'] is Map
                              ? Json.from(r['profiles'] as Map)
                              : <String, dynamic>{};
                          final restaurant = r['restaurants'] is Map
                              ? Json.from(r['restaurants'] as Map)
                              : <String, dynamic>{};
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${author['full_name'] ?? 'Khách hàng'} · ${r['rating'] ?? r['overall_rating'] ?? r['stars'] ?? r['score'] ?? 5}/5',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  Text(
                                    '${restaurant['name'] ?? ''} · ${statusLabel(r['status'])}',
                                  ),
                                  Text('${r['created_at'] ?? ''}'),
                                  const SizedBox(height: 8),
                                  if ((r['title'] as String? ?? '').isNotEmpty)
                                    Text(
                                      '${r['title']}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  Text('${r['content'] ?? ''}'),
                                  if (rows(r['review_images']).isNotEmpty)
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        for (final image in rows(
                                          r['review_images'],
                                        ))
                                          SizedBox(
                                            width: 120,
                                            child: PrivatePhoto(
                                              '${image['image_url'] ?? image['storage_path'] ?? ''}',
                                            ),
                                          ),
                                      ],
                                    ),
                                  for (final video in rows(r['review_videos']))
                                    TextButton.icon(
                                      onPressed: () => openPage(
                                        context,
                                        VideoScreen(
                                          '${video['video_url'] ?? video['storage_path'] ?? ''}',
                                          private: true,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.play_circle_outline,
                                      ),
                                      label: const Text('Xem video đánh giá'),
                                    ),
                                  if ((r['reject_reason'] as String? ?? '')
                                      .isNotEmpty)
                                    Text(
                                      'Lý do từ chối: ${r['reject_reason']}',
                                    ),
                                  if ((r['owner_reply'] as String? ?? '')
                                      .isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      child: Text(
                                        'Chủ quán phản hồi: ${r['owner_reply']}',
                                      ),
                                    ),
                                  Wrap(
                                    spacing: 8,
                                    children: widget.moderation
                                        ? [
                                            if (r['status'] != 'approved')
                                              FilledButton.tonal(
                                                onPressed: _busy
                                                    ? null
                                                    : () => _moderate(r, true),
                                                child: const Text('Duyệt'),
                                              ),
                                            if (r['status'] != 'rejected')
                                              TextButton(
                                                onPressed: _busy
                                                    ? null
                                                    : () => _moderate(r, false),
                                                child: const Text('Từ chối'),
                                              ),
                                          ]
                                        : [
                                            TextButton(
                                              onPressed: _busy
                                                  ? null
                                                  : () => _reply(r),
                                              child: Text(
                                                (r['owner_reply'] as String? ??
                                                            '')
                                                        .isEmpty
                                                    ? 'Phản hồi'
                                                    : 'Sửa phản hồi',
                                              ),
                                            ),
                                          ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
