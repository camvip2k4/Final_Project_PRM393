import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/catalog_controller.dart';
import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';
import '../auth/auth_screen.dart';

class ReviewCard extends StatefulWidget {
  const ReviewCard(
    this.review, {
    super.key,
    required this.reload,
    this.showStatus = false,
    this.showRestaurantName = true,
    this.allowManage = false,
  });
  final Json review;
  final VoidCallback reload;
  final bool showStatus;
  final bool showRestaurantName;
  final bool allowManage;

  @override
  State<ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<ReviewCard> {
  bool busy = false;

  Future<void> _delete() async {
    if (!await confirm(context, 'Xóa đánh giá này? Thao tác không thể hoàn tác.')) {
      return;
    }
    if (!mounted) return;
    setState(() => busy = true);
    final ok = await perform(
      context,
      () => context.read<Repository>().deleteReview('${widget.review['id']}'),
      success: 'Đã xóa đánh giá.',
    );
    if (mounted) {
      setState(() => busy = false);
      if (ok) {
        widget.reload();
        try {
          unawaited(context.read<CatalogController>().refresh());
        } catch (_) {}
      }
    }
  }

  Future<void> _edit() async {
    final r = widget.review;
    final restaurantMap = r['restaurants'] as Map?;
    final restaurantId = '${r['restaurant_id']}';
    final restaurantName = '${restaurantMap?['name'] ?? 'Quán ăn'}';
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => ReviewEditor(
          Restaurant({
            'id': restaurantId,
            'name': restaurantName,
            'dishes': const [],
          }),
          existingReview: r,
        ),
      ),
    );
    if (changed == true && mounted) widget.reload();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.review;
    final author = r['profiles'] as Map?;
    final restaurant = r['restaurants'] as Map?;
    final avatarUrl = '${author?['avatar_url'] ?? ''}';
    final authorName = author?['full_name'] as String? ?? 'Thành viên HolaFood';
    final dateText = formatDate(r['created_at']);
    final scheme = Theme.of(context).colorScheme;
    final status = '${r['status'] ?? 'pending'}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                avatarUrl.isNotEmpty
                    ? ClipOval(
                        child: Photo(avatarUrl, height: 42, width: 42),
                      )
                    : CircleAvatar(
                        radius: 21,
                        backgroundColor: scheme.primaryContainer,
                        child: Text(
                          authorName.isNotEmpty
                              ? authorName.trim()[0].toUpperCase()
                              : 'H',
                          style: TextStyle(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        authorName,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (widget.showRestaurantName && restaurant != null)
                        Text(
                          '${restaurant['name']}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      else if (dateText.isNotEmpty)
                        Text(
                          dateText,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
                StatusBadge(
                  label: '★ ${number(r['overall_rating']).toStringAsFixed(0)}/5',
                  color: const Color(0xFFB45309),
                  backgroundColor: const Color(0xFFFEF3C7),
                  compact: true,
                ),
              ],
            ),
            if (widget.showRestaurantName && dateText.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                dateText,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text('${r['content']}'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final entry in {
                  'Hương vị': 'taste_rating',
                  'Phục vụ': 'service_rating',
                  'Không gian': 'ambience_rating',
                  'Giá trị': 'value_rating',
                }.entries)
                  if (r[entry.value] != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${entry.key}: ${r[entry.value]}/5',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
              ],
            ),
            if (rows(r['review_images']).isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 120,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final image in rows(r['review_images']))
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: SizedBox(
                          width: 140,
                          child: PrivatePhoto(
                            '${image['image_url']}',
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            for (final video in rows(r['review_videos']))
              TextButton.icon(
                onPressed: () => openPage(
                  context,
                  VideoScreen('${video['video_url']}', private: true),
                ),
                icon: const Icon(Icons.play_circle_outline),
                label: const Text('Xem video đánh giá'),
              ),
            if (r['owner_reply'] != null && '${r['owner_reply']}'.isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Phản hồi của chủ quán',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('${r['owner_reply']}'),
                  ],
                ),
              ),
            if (widget.showStatus) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  StatusBadge(
                    label: statusLabel(status),
                    color: switch (status) {
                      'approved' => const Color(0xFF15803D),
                      'rejected' => scheme.error,
                      _ => const Color(0xFFB45309),
                    },
                    compact: true,
                  ),
                ],
              ),
              if (r['reject_reason'] != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Lý do từ chối: ${r['reject_reason']}',
                  style: TextStyle(color: scheme.error),
                ),
              ],
            ],
            const SizedBox(height: 6),
            Row(
              children: [
                if (r['status'] == 'approved')
                  TextButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            if (!context.read<SessionController>().signedIn) {
                              openPage(context, const AuthScreen());
                              return;
                            }
                            setState(() => busy = true);
                            await perform(
                              context,
                              () => context.read<Repository>().helpful(
                                '${r['id']}',
                              ),
                              success: 'Đã cập nhật lượt hữu ích.',
                            );
                            if (mounted) {
                              setState(() => busy = false);
                              widget.reload();
                            }
                          },
                    icon: const Icon(Icons.thumb_up_outlined, size: 18),
                    label: Text('Hữu ích (${r['helpful_count'] ?? 0})'),
                  ),
                const Spacer(),
                if (widget.allowManage) ...[
                  TextButton.icon(
                    onPressed: busy ? null : _edit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Sửa'),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : _delete,
                    icon: Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: scheme.error,
                    ),
                    label: Text('Xóa', style: TextStyle(color: scheme.error)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ReviewEditor extends StatefulWidget {
  const ReviewEditor(this.restaurant, {super.key, this.existingReview});
  final Restaurant restaurant;
  final Json? existingReview;

  @override
  State<ReviewEditor> createState() => _ReviewEditorState();
}

class _ReviewEditorState extends State<ReviewEditor> {
  final key = GlobalKey<FormState>();
  late final TextEditingController content;
  late final Map<String, int> ratings;
  final images = <String>[];
  String? video, dishId;
  bool busy = false;

  bool get _isEdit => widget.existingReview != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingReview;
    content = TextEditingController(text: '${existing?['content'] ?? ''}');
    ratings = <String, int>{
      'overall_rating': (existing?['overall_rating'] as num?)?.toInt() ?? 5,
      'taste_rating': (existing?['taste_rating'] as num?)?.toInt() ?? 5,
      'service_rating': (existing?['service_rating'] as num?)?.toInt() ?? 5,
      'ambience_rating': (existing?['ambience_rating'] as num?)?.toInt() ?? 5,
      'value_rating': (existing?['value_rating'] as num?)?.toInt() ?? 5,
    };
  }

  @override
  void dispose() {
    content.dispose();
    super.dispose();
  }

  Future<void> attach(bool isVideo) async {
    setState(() => busy = true);
    try {
      final value = await pickUpload(
        context,
        video: isVideo,
        bucket: 'review-media',
      );
      if (value != null && mounted) {
        setState(() {
          if (isVideo) {
            video = value;
          } else {
            images.add(value);
          }
        });
      }
    } catch (error) {
      if (mounted) message(context, readableError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (!key.currentState!.validate()) return;
    setState(() => busy = true);
    final repo = context.read<Repository>();
    try {
      if (_isEdit) {
        await repo.updateReview('${widget.existingReview!['id']}', {
          ...ratings,
          'content': content.text.trim(),
        });
        if (!mounted) return;
        try {
          unawaited(context.read<CatalogController>().refresh());
        } catch (_) {}
        message(context, 'Đã cập nhật đánh giá, chờ quản trị viên duyệt lại.');
        Navigator.pop(context, true);
      } else {
        // Publish content and already-uploaded media metadata in one transaction.
        await repo.submitReview(
          {
            'restaurant_id': widget.restaurant.id,
            ...ratings,
            'content': content.text.trim(),
            if (dishId != null) 'dish_id': dishId,
          },
          images,
          video,
        );
        if (!mounted) return;
        message(context, 'Đã gửi đánh giá, chờ quản trị viên duyệt.');
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        message(context, readableError(error));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_isEdit ? 'Sửa đánh giá' : 'Viết đánh giá'),
    ),
    body: Form(
      key: key,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.restaurant.name,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(
                children: [
                  for (final entry in {
                    'overall_rating': 'Tổng thể',
                    'taste_rating': 'Hương vị',
                    'service_rating': 'Phục vụ',
                    'ambience_rating': 'Không gian',
                    'value_rating': 'Giá trị',
                  }.entries)
                    StarRatingInput(
                      label: entry.value,
                      value: ratings[entry.key]!,
                      enabled: !busy,
                      onChanged: (v) =>
                          setState(() => ratings[entry.key] = v),
                    ),
                ],
              ),
            ),
          ),
          if (!_isEdit && widget.restaurant.dishes.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(
                labelText: 'Món đã thử (tùy chọn)',
              ),
              items: [
                for (final dish in widget.restaurant.dishes)
                  DropdownMenuItem(
                    value: '${dish['id']}',
                    child: Text('${dish['name']}'),
                  ),
              ],
              onChanged: busy ? null : (v) => dishId = v,
            ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            controller: content,
            enabled: !busy,
            validator: reviewError,
            minLines: 4,
            maxLines: 8,
            maxLength: 5000,
            decoration: const InputDecoration(
              labelText: 'Chia sẻ trải nghiệm (tối thiểu 20 ký tự)',
              hintText: 'Hương vị, phục vụ và điều bạn muốn giới thiệu…',
            ),
          ),
          if (!_isEdit) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: busy || images.length >= 5
                      ? null
                      : () => attach(false),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text('Ảnh (${images.length}/5)'),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : () => attach(true),
                  icon: const Icon(Icons.videocam_outlined),
                  label: Text(video == null ? 'Thêm video' : 'Thay video'),
                ),
              ],
            ),
            if (images.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final path in images)
                    SizedBox(
                      width: 96,
                      child: Column(
                        children: [
                          PrivatePhoto(
                            path,
                            height: 80,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          IconButton(
                            tooltip: 'Bỏ ảnh',
                            onPressed: busy
                                ? null
                                : () => setState(() => images.remove(path)),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
            if (video != null)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Đã chọn video. Tệp tối đa 50 MB.'),
              ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(
              busy
                  ? 'Đang lưu…'
                  : _isEdit
                  ? 'Lưu thay đổi'
                  : 'Gửi đánh giá',
            ),
          ),
        ],
      ),
    ),
  );
}
