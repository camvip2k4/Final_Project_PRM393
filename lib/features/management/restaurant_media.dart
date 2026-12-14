import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/catalog_controller.dart';
import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';

class RestaurantMediaScreen extends StatefulWidget {
  const RestaurantMediaScreen({super.key, required this.restaurant});
  final Restaurant restaurant;
  @override
  State<RestaurantMediaScreen> createState() => _RestaurantMediaScreenState();
}

class _RestaurantMediaScreenState extends State<RestaurantMediaScreen> {
  late Future<(Restaurant, List<Json>)> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<(Restaurant, List<Json>)> _load() async {
    final repo = context.read<Repository>();
    return (
      await repo.restaurant(widget.restaurant.id),
      await repo.list(
        'restaurant_videos',
        field: 'restaurant_id',
        equal: widget.restaurant.id,
      ),
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        message(context, 'Đã lưu thay đổi.');
        _reload();
        unawaited(context.read<CatalogController>().refresh());
      }
    } catch (e) {
      if (mounted) {
        message(context, e is StateError ? e.message : readableError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(String table, String id, String label) async {
    if (!await confirm(context, 'Xóa $label?') || !mounted) return;
    await _run(() => context.read<Repository>().delete(table, id));
  }

  Future<void> _image() async {
    final type = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Loại ảnh'),
        children: [
          for (final e in {
            'exterior': 'Bên ngoài',
            'interior': 'Bên trong',
            'menu': 'Thực đơn',
            'food': 'Món ăn',
          }.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, e.key),
              child: Text(e.value),
            ),
        ],
      ),
    );
    if (type == null || !mounted) return;
    await _run(() async {
      final repo = context.read<Repository>();
      final url = await pickUpload(context);
      if (url == null) return;
      await repo.insert('restaurant_images', {
        'restaurant_id': widget.restaurant.id,
        'image_url': url,
        'image_type': type,
      });
    });
  }

  Future<void> _video(Json? current) async {
    final title = await askText(
      context,
      'Tiêu đề video giới thiệu',
      initial: current?['title'] as String? ?? widget.restaurant.name,
      maxLength: 200,
      validator: (v) => maxLengthError(v, 200, 'Tiêu đề video', required: true),
    );
    if (title == null || !mounted) return;
    await _run(() async {
      final repo = context.read<Repository>();
      final url = await pickUpload(context, video: true, introVideo: true);
      if (url == null) return;
      final data = {
        if (current == null) 'restaurant_id': widget.restaurant.id,
        'video_url': url,
        'title': title,
      };
      if (current == null) {
        await repo.insert('restaurant_videos', data);
      } else {
        await repo.update('restaurant_videos', '${current['id']}', data);
      }
    });
  }

  Future<void> _dish(Json? existing) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            _DishEditor(restaurantId: widget.restaurant.id, dish: existing),
      ),
    );
    if (saved == true && mounted) {
      _reload();
      unawaited(context.read<CatalogController>().refresh());
    }
  }

  String _imageTypeLabel(dynamic raw) => switch (raw) {
    'exterior' => 'Bên ngoài',
    'interior' => 'Bên trong',
    'menu' => 'Thực đơn',
    'food' => 'Món ăn',
    _ => 'Ảnh quán',
  };

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final scheme = Theme.of(context).colorScheme;
    final allowed =
        session.isOwner &&
        (session.isAdmin ||
            widget.restaurant.data['owner_id'] ==
                context.read<Repository>().userId);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Nội dung · ${widget.restaurant.name}'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Món ăn'),
              Tab(text: 'Thư viện ảnh'),
              Tab(text: 'Video'),
            ],
          ),
        ),
        body: !allowed
            ? const EmptyState(title: 'Bạn không có quyền quản lý quán này.')
            : AsyncPanel(
                future: _future,
                retry: _reload,
                builder: (data) {
                  final restaurant = data.$1;
                  final videos = data.$2;
                  return AbsorbPointer(
                    absorbing: _busy,
                    child: Column(
                      children: [
                        if (_busy) const LinearProgressIndicator(),
                        Expanded(
                          child: TabBarView(
                            children: [
                              ListView(
                                padding: const EdgeInsets.all(16),
                                children: [
                                  FilledButton.icon(
                                    onPressed: () => _dish(null),
                                    icon: const Icon(Icons.add_rounded),
                                    label: Text(
                                      'Thêm món ăn (${restaurant.dishes.length})',
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  if (restaurant.dishes.isEmpty)
                                    const EmptyState(
                                      title: 'Chưa có món ăn',
                                      detail: 'Thêm món để thực đơn hiển thị cho khách.',
                                    ),
                                  for (final dish in restaurant.dishes)
                                    Card(
                                      clipBehavior: Clip.antiAlias,
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Row(
                                          children: [
                                            Photo(
                                              '${dish['thumbnail_url'] ?? ''}',
                                              height: 68,
                                              width: 68,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              fallbackCategory:
                                                  '${dish['name']}',
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          '${dish['name']}',
                                                          style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                      if (dish['is_signature'] ==
                                                          true)
                                                        const StatusBadge(
                                                          label: 'Đặc trưng',
                                                          color: Color(
                                                            0xFFB45309,
                                                          ),
                                                          backgroundColor: Color(
                                                            0xFFFEF3C7,
                                                          ),
                                                          compact: true,
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    money(dish['price']),
                                                    style: TextStyle(
                                                      color: scheme.primary,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Sửa món',
                                              onPressed: () => _dish(dish),
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Xóa món',
                                              onPressed: () => _delete(
                                                'dishes',
                                                '${dish['id']}',
                                                'món ${dish['name']}',
                                              ),
                                              icon: Icon(
                                                Icons.delete_outline,
                                                color: scheme.error,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              ListView(
                                padding: const EdgeInsets.all(16),
                                children: [
                                  FilledButton.icon(
                                    onPressed: _image,
                                    icon: const Icon(
                                      Icons.add_photo_alternate_outlined,
                                    ),
                                    label: Text(
                                      'Thêm ảnh (${restaurant.images.length})',
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  if (restaurant.images.isEmpty)
                                    const EmptyState(
                                      icon: Icons.photo_library_outlined,
                                      title: 'Chưa có ảnh trong thư viện',
                                    ),
                                  for (final image in restaurant.images)
                                    Card(
                                      clipBehavior: Clip.antiAlias,
                                      child: Column(
                                        children: [
                                          Photo(
                                            '${image['image_url'] ?? ''}',
                                            height: 180,
                                            width: double.infinity,
                                          ),
                                          ListTile(
                                            title: Text(
                                              _imageTypeLabel(
                                                image['image_type'],
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            subtitle:
                                                (image['caption'] as String? ??
                                                        '')
                                                    .isNotEmpty
                                                ? Text('${image['caption']}')
                                                : null,
                                            trailing: IconButton(
                                              tooltip: 'Xóa ảnh',
                                              onPressed: () => _delete(
                                                'restaurant_images',
                                                '${image['id']}',
                                                'ảnh này',
                                              ),
                                              icon: Icon(
                                                Icons.delete_outline,
                                                color: scheme.error,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              ListView(
                                padding: const EdgeInsets.all(16),
                                children: [
                                  Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Text(
                                        'Video giới thiệu phải quay ngang, tối đa 60 giây, dung lượng tối đa 50 MB (MP4, WebM, MOV).',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  if (videos.isEmpty)
                                    FilledButton.icon(
                                      onPressed: () => _video(null),
                                      icon: const Icon(Icons.videocam_outlined),
                                      label: const Text('Thêm video giới thiệu'),
                                    ),
                                  for (final video in videos)
                                    Card(
                                      child: Column(
                                        children: [
                                          ListTile(
                                            leading: Icon(
                                              Icons.play_circle_fill_rounded,
                                              color: scheme.primary,
                                              size: 34,
                                            ),
                                            title: Text(
                                              '${video['title'] ?? 'Video giới thiệu'}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            subtitle: const Text(
                                              'Chạm để phát video',
                                            ),
                                            onTap: () => openPage(
                                              context,
                                              VideoScreen(
                                                '${video['video_url']}',
                                              ),
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              12,
                                              0,
                                              12,
                                              10,
                                            ),
                                            child: Row(
                                              children: [
                                                OutlinedButton(
                                                  onPressed: () =>
                                                      _video(video),
                                                  style: OutlinedButton.styleFrom(
                                                    minimumSize: const Size(
                                                      0,
                                                      38,
                                                    ),
                                                  ),
                                                  child: const Text(
                                                    'Thay video',
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                TextButton(
                                                  onPressed: () => _delete(
                                                    'restaurant_videos',
                                                    '${video['id']}',
                                                    'video giới thiệu',
                                                  ),
                                                  style: TextButton.styleFrom(
                                                    foregroundColor:
                                                        scheme.error,
                                                  ),
                                                  child: const Text(
                                                    'Xóa video',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _DishEditor extends StatefulWidget {
  const _DishEditor({required this.restaurantId, this.dish});
  final String restaurantId;
  final Json? dish;
  @override
  State<_DishEditor> createState() => _DishEditorState();
}

class _DishEditorState extends State<_DishEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _price, _description, _sort;
  String _thumbnail = '';
  bool _signature = false, _busy = false;
  @override
  void initState() {
    super.initState();
    final d = widget.dish;
    _name = TextEditingController(text: d?['name'] as String? ?? '');
    _price = TextEditingController(text: '${d?['price'] ?? ''}');
    _description = TextEditingController(
      text: d?['description'] as String? ?? '',
    );
    _sort = TextEditingController(text: '${d?['sort_order'] ?? 0}');
    _thumbnail = d?['thumbnail_url'] as String? ?? '';
    _signature = d?['is_signature'] == true;
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _description.dispose();
    _sort.dispose();
    super.dispose();
  }

  Future<void> _upload() async {
    setState(() => _busy = true);
    try {
      final url = await pickUpload(context);
      if (url != null && mounted) setState(() => _thumbnail = url);
    } catch (e) {
      if (mounted) {
        message(context, e is StateError ? e.message : readableError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (!context.read<SessionController>().isOwner) {
      message(context, 'Bạn không có quyền lưu món.');
      return;
    }
    setState(() => _busy = true);
    final repo = context.read<Repository>();
    final data = <String, dynamic>{
      if (widget.dish == null) 'restaurant_id': widget.restaurantId,
      'name': _name.text.trim(),
      'description': _description.text.trim(),
      'price': double.parse(_price.text.trim()),
      'sort_order': int.parse(_sort.text.trim()),
      'is_signature': _signature,
      'thumbnail_url': _thumbnail.isEmpty ? null : _thumbnail,
    };
    final ok = await perform(
      context,
      () => widget.dish == null
          ? repo.insert('dishes', data)
          : repo.update('dishes', '${widget.dish!['id']}', data),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.dish == null ? 'Thêm món ăn' : 'Sửa món ăn'),
    ),
    body: AbsorbPointer(
      absorbing: _busy,
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              maxLength: 160,
              decoration: const InputDecoration(
                labelText: 'Tên món',
                counterText: '',
              ),
              validator: (v) =>
                  maxLengthError(v, 160, 'Tên món', required: true),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _description,
              maxLength: 5000,
              decoration: const InputDecoration(labelText: 'Mô tả'),
              maxLines: 3,
              validator: (v) => maxLengthError(v, 5000, 'Mô tả'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _price,
              maxLength: 13,
              decoration: const InputDecoration(
                labelText: 'Giá (đ)',
                counterText: '',
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (v) => priceError(v),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _sort,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'Thứ tự hiển thị',
                counterText: '',
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: sortOrderError,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Món đặc trưng'),
              value: _signature,
              onChanged: (v) => setState(() => _signature = v),
            ),
            const SizedBox(height: 8),
            Photo(
              _thumbnail,
              height: 160,
              borderRadius: BorderRadius.circular(14),
              fallbackCategory: _name.text,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _upload,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Chọn ảnh món ăn'),
                  ),
                ),
                if (_thumbnail.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => setState(() => _thumbnail = ''),
                    child: const Text('Gỡ ảnh'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Đang lưu…' : 'Lưu món ăn'),
            ),
          ],
        ),
      ),
    ),
  );
}
