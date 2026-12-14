import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'models.dart';
import 'repository.dart';
import 'theme.dart';

void openPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
void message(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
String readableError(Object error) {
  if (error is StateError && error.message.isNotEmpty) {
    return error.message;
  }
  final text = error.toString();
  if (text.contains('23505')) {
    if (text.toLowerCase().contains('slug')) {
      return 'Đường dẫn (slug) này đã tồn tại. Vui lòng đổi tên hoặc chỉnh đường dẫn khác.';
    }
    if (text.toLowerCase().contains('review')) {
      return 'Mỗi tài khoản chỉ đánh giá một lần cho mỗi quán.';
    }
    return 'Thông tin đã tồn tại.';
  }
  if (text.contains('Self lockout forbidden') ||
      text.contains('Last active admin protected')) {
    return 'Không thể tự khóa hoặc hạ quyền quản trị viên cuối cùng.';
  }
  if (text.contains('Pending request not found')) {
    return 'Yêu cầu này đã được xử lý trước đó.';
  }
  if (text.contains('Account unavailable')) {
    return 'Tài khoản hiện không hoạt động.';
  }
  if (text.contains('permission') || text.contains('42501')) {
    return 'Bạn không có quyền thực hiện thao tác này.';
  }
  if (text.contains('rate_limited') || text.contains('429')) {
    return 'Bạn thao tác quá nhanh. Vui lòng đợi một lát rồi thử lại.';
  }
  if (text.contains('chat_busy') || text.contains('409')) {
    return 'Trợ lý đang xử lý yêu cầu trước đó, vui lòng chờ giây lát.';
  }
  if (text.contains('Invalid login')) return 'Email hoặc mật khẩu không đúng.';
  if (text.contains('Email not confirmed')) {
    return 'Vui lòng xác thực email trước khi đăng nhập.';
  }
  if (text.contains('otp_expired') ||
      text.contains('Token has expired') ||
      (text.toLowerCase().contains('invalid') &&
          (text.toLowerCase().contains('otp') ||
              text.toLowerCase().contains('token')))) {
    return 'Mã xác nhận không đúng hoặc đã hết hạn. Vui lòng thử lại hoặc gửi mã mới.';
  }
  if (text.contains('same_password') ||
      text.contains('different from the old password')) {
    return 'Mật khẩu mới phải khác mật khẩu hiện tại.';
  }
  if (text.contains('weak_password') ||
      text.contains('Password should be')) {
    return 'Mật khẩu chưa đủ mạnh. Vui lòng chọn mật khẩu dài hơn (ít nhất 8 ký tự).';
  }
  if (text.contains('over_email_send_rate_limit') ||
      text.contains('only request this after')) {
    return 'Vui lòng đợi khoảng 60 giây trước khi gửi lại mã.';
  }
  if (text.contains('user_already_exists') ||
      text.contains('User already registered')) {
    return 'Email này đã được đăng ký tài khoản.';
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
  int? maxLength,
  String? Function(String?)? validator,
  TextInputType? keyboardType,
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
          maxLength: maxLength,
          keyboardType: keyboardType,
          validator: validator ?? (required ? requiredText : null),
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
    this.borderRadius,
    this.fallbackCategory,
    this.fallbackLabel,
    this.fallbackIcon,
  });
  final String url;
  final double height;
  final double? width;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final String? fallbackCategory;
  final String? fallbackLabel;
  final IconData? fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final visual = HolaTheme.categoryVisual(fallbackCategory ?? fallbackLabel);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget fallback({bool isLoading = false}) => Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  visual.iconColor.withValues(alpha: 0.25),
                  visual.iconColor.withValues(alpha: 0.10),
                ]
              : [visual.start, visual.end],
        ),
      ),
      child: Center(
        child: isLoading
            ? SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: visual.iconColor.withValues(alpha: 0.6),
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    fallbackIcon ?? visual.icon,
                    size: height >= 120 ? 38 : 26,
                    color: visual.iconColor.withValues(alpha: 0.85),
                  ),
                  if (fallbackLabel != null &&
                      fallbackLabel!.isNotEmpty &&
                      height >= 120) ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        fallbackLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: visual.iconColor.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );

    final content = url.isEmpty
        ? fallback()
        : Image.network(
            url,
            height: height,
            width: width,
            fit: fit,
            errorBuilder: (_, _, _) => fallback(),
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : fallback(isLoading: true),
            frameBuilder: (_, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                child: child,
              );
            },
          );

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: content);
    }
    return content;
  }
}

class PrivatePhoto extends StatefulWidget {
  const PrivatePhoto(
    this.path, {
    super.key,
    this.height = 120,
    this.borderRadius,
  });
  final String path;
  final double height;
  final BorderRadius? borderRadius;

  @override
  State<PrivatePhoto> createState() => _PrivatePhotoState();
}

class _PrivatePhotoState extends State<PrivatePhoto> {
  late Future<String> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<Repository>().mediaUrl(widget.path);
  }

  @override
  void didUpdateWidget(covariant PrivatePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _future = context.read<Repository>().mediaUrl(widget.path);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _future,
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
      child: Photo(
        snap.data ?? '',
        height: widget.height,
        borderRadius: widget.borderRadius,
      ),
    ),
  );
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
    this.icon,
    this.compact = false,
  });

  final String label;
  final Color color;
  final Color? backgroundColor;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: compact ? 8 : 10,
      vertical: compact ? 4 : 5,
    ),
    decoration: BoxDecoration(
      color: backgroundColor ?? color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: compact ? 12 : 14, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: compact ? 11 : 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class StarRatingInput extends StatelessWidget {
  const StarRatingInput({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 1; i <= 5; i++)
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: enabled ? () => onChanged(i) : null,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 28,
                      color: i <= value
                          ? const Color(0xFFF59E0B)
                          : scheme.outlineVariant,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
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
