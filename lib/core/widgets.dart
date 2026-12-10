import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'models.dart';
import 'repository.dart';

void openPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
void message(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
String readableError(Object error) {
  final text = error.toString();
  if (text.contains('23505')) {
    return 'Thông tin đã tồn tại. Mỗi tài khoản chỉ đánh giá một lần cho mỗi quán.';
  }
  if (text.contains('permission') || text.contains('42501')) {
    return 'Bạn không có quyền thực hiện thao tác này.';
  }
  if (text.contains('Invalid login')) return 'Email hoặc mật khẩu không đúng.';
  if (text.contains('Email not confirmed')) {
    return 'Vui lòng xác thực email trước khi đăng nhập.';
  }
  if (text.contains('SocketException') || text.contains('ClientException')) {
    return 'Không có kết nối mạng. Vui lòng thử lại.';
  }
  return 'Không thể hoàn tất. Kiểm tra dữ liệu, kết nối và cấu hình dịch vụ rồi thử lại.';
}

Future<bool> perform(
  BuildContext context,
  Future<void> Function() action, {
  String success = 'Đã lưu thay đổi.',
}) async {
  try {
    await action();
    if (context.mounted) message(context, success);
    return true;
  } catch (error) {
    if (context.mounted) message(context, readableError(error));
    return false;
  }
}

Future<bool> confirm(BuildContext context, String text) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xác nhận'),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    ) ??
    false;
Future<String?> askText(
  BuildContext context,
  String title, {
  String initial = '',
  bool required = true,
}) async {
  final controller = TextEditingController(text: initial);
  final key = GlobalKey<FormState>();
  final result = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Form(
        key: key,
        child: TextFormField(
          controller: controller,
          minLines: 1,
          maxLines: 5,
          validator: required ? requiredText : null,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Hủy')),
        FilledButton(
          onPressed: () {
            if (key.currentState!.validate()) {
              Navigator.pop(c, controller.text.trim());
            }
          },
          child: const Text('Lưu'),
        ),
      ],
    ),
  );
  // Dialog exit animation can still access its controller.
  Future<void>.delayed(const Duration(seconds: 1), controller.dispose);
  return result;
}

Future<void> openExternal(BuildContext context, Uri uri) async {
  if (!['https', 'tel'].contains(uri.scheme)) {
    message(context, 'Liên kết không hợp lệ.');
    return;
  }
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      message(context, 'Không mở được ứng dụng.');
    }
  } catch (_) {
    if (context.mounted) message(context, 'Không mở được liên kết.');
  }
}

class AsyncPanel<T> extends StatelessWidget {
  const AsyncPanel({
    super.key,
    required this.future,
    required this.builder,
    required this.retry,
  });
  final Future<T> future;
  final Widget Function(T) builder;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (c, state) {
      if (state.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (state.hasError) {
        return EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Chưa tải được dữ liệu',
          detail: readableError(state.error!),
          action: FilledButton.tonal(
            onPressed: retry,
            child: const Text('Thử lại'),
          ),
        );
      }
      return builder(state.data as T);
    },
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.detail,
    this.icon = Icons.restaurant_outlined,
    this.action,
  });
  final String title;
  final String? detail;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          if (detail != null) ...[
            const SizedBox(height: 8),
            Text(detail!, textAlign: TextAlign.center),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}

class Photo extends StatelessWidget {
  const Photo(
    this.url, {
    super.key,
    this.height = 150,
    this.width,
    this.fit = BoxFit.cover,
  });
  final String url;
  final double height;
  final double? width;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) {
    Widget fallback() => Container(
      height: height,
      width: width,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.restaurant_outlined, size: 36),
    );
    if (url.isEmpty) return fallback();
    return Image.network(
      url,
      height: height,
      width: width,
      fit: fit,
      errorBuilder: (_, _, _) => fallback(),
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : fallback(),
    );
  }
}

class PrivatePhoto extends StatelessWidget {
  const PrivatePhoto(this.path, {super.key, this.height = 120});
  final String path;
  final double height;
  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: context.read<Repository>().mediaUrl(path),
    builder: (c, snap) => GestureDetector(
      onTap: snap.hasData
          ? () => openPage(
              context,
              Scaffold(
                appBar: AppBar(title: const Text('Ảnh đánh giá')),
                body: InteractiveViewer(
                  child: Center(
                    child: Photo(
                      snap.data!,
                      height: MediaQuery.sizeOf(context).height * .7,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            )
          : null,
      child: Photo(snap.data ?? '', height: height),
    ),
  );
}

class VideoScreen extends StatefulWidget {
  const VideoScreen(this.path, {super.key, this.private = false});
  final String path;
  final bool private;
  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen> {
  VideoPlayerController? controller;
  String? error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final url = widget.private
          ? await context.read<Repository>().mediaUrl(widget.path)
          : widget.path;
      if (Uri.tryParse(url)?.scheme != 'https') throw StateError('Invalid URL');
      final player = VideoPlayerController.networkUrl(Uri.parse(url));
      controller = player;
      await player.initialize();
      if (!mounted) return;
      setState(() {});
    } catch (_) {
      if (mounted) setState(() => error = 'Không thể phát video.');
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Video')),
    body: Center(
      child: error != null
          ? Text(error!)
          : controller?.value.isInitialized != true
          ? const CircularProgressIndicator()
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AspectRatio(
                  aspectRatio: controller!.value.aspectRatio,
                  child: VideoPlayer(controller!),
                ),
                IconButton(
                  iconSize: 48,
                  tooltip: controller!.value.isPlaying ? 'Tạm dừng' : 'Phát',
                  onPressed: () => setState(() {
                    controller!.value.isPlaying
                        ? controller!.pause()
                        : controller!.play();
                  }),
                  icon: Icon(
                    controller!.value.isPlaying
                        ? Icons.pause_circle
                        : Icons.play_circle,
                  ),
                ),
              ],
            ),
    ),
  );
}

Future<String?> pickUpload(
  BuildContext context, {
  bool video = false,
  String bucket = 'restaurant-media',
  bool introVideo = false,
}) async {
  final repository = context.read<Repository>();
  final picker = ImagePicker();
  final file = video
      ? await picker.pickVideo(
          source: ImageSource.gallery,
          maxDuration: const Duration(seconds: 60),
        )
      : await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1600,
          imageQuality: 85,
        );
  if (file == null) return null;
  final length = await file.length();
  if (length > (video ? 50 : 5) * 1024 * 1024) {
    throw StateError('Tệp quá lớn. Ảnh tối đa 5 MB, video tối đa 50 MB.');
  }
  final extension = file.name.split('.').last.toLowerCase();
  final contentType = switch (extension) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'mp4' => 'video/mp4',
    'webm' => 'video/webm',
    'mov' => 'video/quicktime',
    _ => '',
  };
  if (contentType.isEmpty || (video != contentType.startsWith('video/'))) {
    throw StateError('Định dạng tệp không được hỗ trợ.');
  }
  // Validate intro video dimensions/duration before publishing.
  if (introVideo) {
    final probe = VideoPlayerController.file(File(file.path));
    try {
      await probe.initialize();
      if (probe.value.duration > const Duration(seconds: 60) ||
          probe.value.aspectRatio < 1.2) {
        throw StateError('Video giới thiệu phải ngang và không quá 60 giây.');
      }
    } finally {
      await probe.dispose();
    }
  }
  return repository.upload(
    bucket: bucket,
    bytes: await file.readAsBytes(),
    extension: extension,
    contentType: contentType,
  );
}
