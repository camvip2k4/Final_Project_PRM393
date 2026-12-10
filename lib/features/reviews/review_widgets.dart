import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
  });
  final Json review;
  final VoidCallback reload;
  final bool showStatus;
  @override
  State<ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<ReviewCard> {
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final r = widget.review;
    final author = r['profiles'] as Map?;
    final restaurant = r['restaurants'] as Map?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(child: Icon(Icons.person_outline)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        author?['full_name'] as String? ??
                            'Thành viên HolaFood',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if (restaurant != null) Text('${restaurant['name']}'),
                    ],
                  ),
                ),
                Text('★ ${number(r['overall_rating']).toStringAsFixed(0)}/5'),
              ],
            ),
            const SizedBox(height: 12),
            Text('${r['content']}'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final entry in {
                  'Hương vị': 'taste_rating',
                  'Phục vụ': 'service_rating',
                  'Không gian': 'ambience_rating',
                  'Giá trị': 'value_rating',
                }.entries)
                  if (r[entry.value] != null)
                    Text(
                      '${entry.key}: ${r[entry.value]}/5',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
              ],
            ),
            if (rows(r['review_images']).isNotEmpty)
              SizedBox(
                height: 130,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final image in rows(r['review_images']))
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: SizedBox(
                          width: 150,
                          child: PrivatePhoto('${image['image_url']}'),
                        ),
                      ),
                  ],
                ),
              ),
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
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('Chủ quán phản hồi\n${r['owner_reply']}'),
              ),
            if (widget.showStatus) ...[
              const SizedBox(height: 8),
              Text('Trạng thái: ${statusLabel(r['status'])}'),
              if (r['reject_reason'] != null)
                Text('Lý do: ${r['reject_reason']}'),
            ],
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
                          () =>
                              context.read<Repository>().helpful('${r['id']}'),
                          success: 'Đã cập nhật lượt hữu ích.',
                        );
                        if (mounted) {
                          setState(() => busy = false);
                          widget.reload();
                        }
                      },
                icon: const Icon(Icons.thumb_up_outlined),
                label: Text('Hữu ích (${r['helpful_count'] ?? 0})'),
              ),
          ],
        ),
      ),
    );
  }
}

class ReviewEditor extends StatefulWidget {
  const ReviewEditor(this.restaurant, {super.key});
  final Restaurant restaurant;
  @override
  State<ReviewEditor> createState() => _ReviewEditorState();
}

class _ReviewEditorState extends State<ReviewEditor> {
  final key = GlobalKey<FormState>();
  final content = TextEditingController();
  final ratings = <String, int>{
    'overall_rating': 5,
    'taste_rating': 5,
    'service_rating': 5,
    'ambience_rating': 5,
    'value_rating': 5,
  };
  final images = <String>[];
  String? video, dishId;
  bool busy = false;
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
    appBar: AppBar(title: const Text('Viết đánh giá')),
    body: Form(
      key: key,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.restaurant.name,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          for (final entry in {
            'overall_rating': 'Tổng thể',
            'taste_rating': 'Hương vị',
            'service_rating': 'Phục vụ',
            'ambience_rating': 'Không gian',
            'value_rating': 'Giá trị',
          }.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<int>(
                initialValue: ratings[entry.key],
                decoration: InputDecoration(labelText: entry.value),
                items: [
                  for (var i = 1; i <= 5; i++)
                    DropdownMenuItem(value: i, child: Text('$i sao')),
                ],
                onChanged: busy
                    ? null
                    : (v) => setState(() => ratings[entry.key] = v!),
              ),
            ),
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
          const SizedBox(height: 16),
          TextFormField(
            controller: content,
            enabled: !busy,
            validator: reviewError,
            minLines: 4,
            maxLines: 8,
            maxLength: 5000,
            decoration: const InputDecoration(
              labelText: 'Chia sẻ trải nghiệm',
              hintText: 'Hương vị, phục vụ và điều bạn muốn giới thiệu…',
            ),
          ),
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
          if (images.isNotEmpty)
            Wrap(
              spacing: 8,
              children: [
                for (final path in images)
                  SizedBox(
                    width: 96,
                    child: Column(
                      children: [
                        PrivatePhoto(path, height: 80),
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
          if (video != null) const Text('Đã chọn video. Tệp tối đa 50 MB.'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy ? 'Đang gửi…' : 'Gửi đánh giá'),
          ),
        ],
      ),
    ),
  );
}
