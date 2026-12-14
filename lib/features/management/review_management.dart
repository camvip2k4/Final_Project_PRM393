import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/catalog_controller.dart';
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
  String _status = 'pending';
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
      maxLength: 5000,
      validator: (v) => maxLengthError(v, 5000, 'Phản hồi', required: true),
    );
    if (reply == null || !mounted) return;
    await _run(
      () => context.read<Repository>().reply('${review['id']}', reply),
    );
  }

  Future<void> _moderate(Json review, bool approve) async {
    final reason = approve
        ? null
        : await askText(
            context,
            'Lý do từ chối đánh giá',
            maxLength: 1000,
            validator: (v) =>
                maxLengthError(v, 1000, 'Lý do từ chối', required: true),
          );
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
      if (ok) {
        _reload();
        if (widget.moderation) {
          unawaited(context.read<CatalogController>().refresh());
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final scheme = Theme.of(context).colorScheme;
    final allowed = widget.moderation
        ? session.isAdmin
        : session.isOwner && widget.restaurantId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.moderation ? 'Kiểm duyệt đánh giá' : 'Đánh giá của khách',
        ),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: !allowed
          ? const EmptyState(title: 'Bạn không có quyền truy cập.')
          : AsyncPanel(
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

                return Column(
                  children: [
                    if (_busy) const LinearProgressIndicator(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                      child: widget.moderation
                          ? SizedBox(
                              height: 40,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  for (final e in {
                                    'pending': 'Chờ duyệt',
                                    'approved': 'Đã duyệt',
                                    'rejected': 'Từ chối',
                                    'all': 'Tất cả',
                                  }.entries)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                        label: Text(
                                          '${e.value} (${e.key == 'all' ? data.length : data.where((r) => r['status'] == e.key).length})',
                                        ),
                                        selected: _status == e.key,
                                        onSelected: (_) =>
                                            setState(() => _status = e.key),
                                      ),
                                    ),
                                ],
                              ),
                            )
                          : SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Chỉ đánh giá chưa phản hồi'),
                              value: _unreplied,
                              onChanged: (v) => setState(() => _unreplied = v),
                            ),
                    ),
                    Expanded(
                      child: reviews.isEmpty
                          ? const EmptyState(
                              title: 'Không có đánh giá phù hợp.',
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                6,
                                16,
                                24,
                              ),
                              itemCount: reviews.length,
                              itemBuilder: (c, i) {
                                final r = reviews[i];
                                final author = r['profiles'] is Map
                                    ? Json.from(r['profiles'] as Map)
                                    : <String, dynamic>{};
                                final restaurant = r['restaurants'] is Map
                                    ? Json.from(r['restaurants'] as Map)
                                    : <String, dynamic>{};
                                final status = '${r['status'] ?? 'pending'}';
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${author['full_name'] ?? 'Khách hàng'}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                            ),
                                            StatusBadge(
                                              label:
                                                  '★ ${r['rating'] ?? r['overall_rating'] ?? 5}/5',
                                              color: const Color(0xFFB45309),
                                              backgroundColor:
                                                  const Color(0xFFFEF3C7),
                                              compact: true,
                                            ),
                                            const SizedBox(width: 6),
                                            StatusBadge(
                                              label: statusLabel(status),
                                              color: switch (status) {
                                                'approved' => const Color(
                                                  0xFF15803D,
                                                ),
                                                'rejected' => scheme.error,
                                                _ => const Color(0xFFB45309),
                                              },
                                              compact: true,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${restaurant['name'] ?? ''} · ${formatDate(r['created_at'])}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                        const SizedBox(height: 10),
                                        if ((r['title'] as String? ?? '')
                                            .isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 4,
                                            ),
                                            child: Text(
                                              '${r['title']}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall,
                                            ),
                                          ),
                                        Text('${r['content'] ?? ''}'),
                                        if (rows(r['review_images']).isNotEmpty) ...[
                                          const SizedBox(height: 10),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: [
                                              for (final image in rows(
                                                r['review_images'],
                                              ))
                                                SizedBox(
                                                  width: 110,
                                                  child: PrivatePhoto(
                                                    '${image['image_url'] ?? image['storage_path'] ?? ''}',
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          10,
                                                        ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                        for (final video in rows(
                                          r['review_videos'],
                                        ))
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
                                            label: const Text(
                                              'Xem video đánh giá',
                                            ),
                                          ),
                                        if ((r['reject_reason'] as String? ??
                                                '')
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            'Lý do từ chối: ${r['reject_reason']}',
                                            style: TextStyle(
                                              color: scheme.error,
                                            ),
                                          ),
                                        ],
                                        if ((r['owner_reply'] as String? ?? '')
                                            .isNotEmpty)
                                          Container(
                                            width: double.infinity,
                                            margin: const EdgeInsets.only(
                                              top: 10,
                                            ),
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: scheme.surfaceContainer,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              'Chủ quán phản hồi: ${r['owner_reply']}',
                                            ),
                                          ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: widget.moderation
                                              ? [
                                                  if (status != 'approved')
                                                    FilledButton(
                                                      onPressed: _busy
                                                          ? null
                                                          : () => _moderate(
                                                              r,
                                                              true,
                                                            ),
                                                      style:
                                                          FilledButton.styleFrom(
                                                            minimumSize:
                                                                const Size(
                                                                  0,
                                                                  38,
                                                                ),
                                                          ),
                                                      child: const Text(
                                                        'Duyệt',
                                                      ),
                                                    ),
                                                  if (status != 'rejected')
                                                    OutlinedButton(
                                                      onPressed: _busy
                                                          ? null
                                                          : () => _moderate(
                                                              r,
                                                              false,
                                                            ),
                                                      style:
                                                          OutlinedButton.styleFrom(
                                                            minimumSize:
                                                                const Size(
                                                                  0,
                                                                  38,
                                                                ),
                                                            foregroundColor:
                                                                scheme.error,
                                                          ),
                                                      child: const Text(
                                                        'Từ chối',
                                                      ),
                                                    ),
                                                ]
                                              : [
                                                  FilledButton.tonal(
                                                    onPressed: _busy
                                                        ? null
                                                        : () => _reply(r),
                                                    style:
                                                        FilledButton.styleFrom(
                                                          minimumSize:
                                                              const Size(0, 38),
                                                        ),
                                                    child: Text(
                                                      (r['owner_reply']
                                                                      as String? ??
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
                            ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
