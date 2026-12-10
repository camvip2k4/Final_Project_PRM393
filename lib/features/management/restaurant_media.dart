import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
    if (saved == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final allowed =
        session.isOwner &&
        (session.isAdmin ||
            widget.restaurant.data['owner_id'] ==
                context.read<Repository>().userId);
    return Scaffold(
      appBar: AppBar(title: Text('Nội dung · ${widget.restaurant.name}')),
      body: !allowed
          ? const EmptyState(title: 'Bạn không có quyền quản lý quán này.')
          : AsyncPanel(
              future: _future,
              retry: _reload,
              builder: (data) {
                final restaurant = data.$1;
                return AbsorbPointer(
                  absorbing: _busy,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_busy) const LinearProgressIndicator(),
                      Text(
                        'Món ăn (${restaurant.dishes.length})',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      FilledButton.tonal(
                        onPressed: () => _dish(null),
                        child: const Text('Thêm món ăn'),
                      ),
                      if (restaurant.dishes.isEmpty)
                        const Text('Chưa có món ăn.'),
                      for (final dish in restaurant.dishes)
                        Card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if ((dish['thumbnail_url'] as String? ?? '')
                                  .isNotEmpty)
                                Photo(
                                  '${dish['thumbnail_url']}',
                                  height: 130,
                                  width: double.infinity,
                                ),
                              ListTile(
                                title: Text(
                                  '${dish['name']}${dish['is_signature'] == true ? ' · Món đặc trưng' : ''}',
                                ),
                                subtitle: Text(money(dish['price'])),
                                trailing: Wrap(
                                  children: [
                                    IconButton(
                                      tooltip: 'Sửa món',
                                      onPressed: () => _dish(dish),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                    IconButton(
                                      tooltip: 'Xóa món',
                                      onPressed: () => _delete(
                                        'dishes',
                                        '${dish['id']}',
                                        'món ${dish['name']}',
                                      ),
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 24),
                      Text(
                        'Thư viện ảnh',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      FilledButton.tonal(
                        onPressed: _image,
                        child: const Text('Thêm ảnh'),
                      ),
                      if (restaurant.images.isEmpty)
                        const Text('Chưa có ảnh trong thư viện.'),
                      for (final image in restaurant.images)
                        Card(
                          child: Column(
                            children: [
                              Photo(
                                '${image['image_url'] ?? ''}',
                                width: double.infinity,
                              ),
                              ListTile(
                                title: Text(
                                  '${image['image_type'] ?? 'Ảnh quán'}',
                                ),
                                trailing: IconButton(
                                  tooltip: 'Xóa ảnh',
                                  onPressed: () => _delete(
                                    'restaurant_images',
                                    '${image['id']}',
                                    'ảnh này',
                                  ),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 24),
                      Text(
                        'Video giới thiệu',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Text(
                        'Video ngang, thời lượng tối đa 60 giây, dung lượng tối đa 50 MB. Định dạng MP4, WebM hoặc MOV.',
                      ),
                      if (data.$2.isEmpty)
                        FilledButton.tonal(
                          onPressed: () => _video(null),
                          child: const Text('Thêm video giới thiệu'),
                        ),
                      for (final video in data.$2)
                        Card(
                          child: Column(
                            children: [
                              ListTile(
                                title: Text(
                                  '${video['title'] ?? 'Video giới thiệu'}',
                                ),
                                onTap: () => openPage(
                                  context,
                                  VideoScreen('${video['video_url']}'),
                                ),
                                leading: const Icon(Icons.play_circle_outline),
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  TextButton(
                                    onPressed: () => _video(video),
                                    child: const Text('Thay video'),
                                  ),
                                  TextButton(
                                    onPressed: () => _delete(
                                      'restaurant_videos',
                                      '${video['id']}',
                                      'video giới thiệu',
                                    ),
                                    child: const Text('Xóa video'),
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
              decoration: const InputDecoration(labelText: 'Tên món'),
              validator: requiredText,
            ),
            TextFormField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Mô tả'),
              maxLines: 3,
            ),
            TextFormField(
              controller: _price,
              decoration: const InputDecoration(labelText: 'Giá (đ)'),
              keyboardType: TextInputType.number,
              validator: (v) {
                final p = double.tryParse(v?.trim() ?? '');
                return p == null || !p.isFinite || p < 0
                    ? 'Nhập giá không âm hợp lệ.'
                    : null;
              },
            ),
            TextFormField(
              controller: _sort,
              decoration: const InputDecoration(labelText: 'Thứ tự hiển thị'),
              keyboardType: TextInputType.number,
              validator: (v) => (int.tryParse(v?.trim() ?? '') ?? -1) < 0
                  ? 'Nhập số nguyên không âm.'
                  : null,
            ),
            SwitchListTile(
              title: const Text('Món đặc trưng'),
              value: _signature,
              onChanged: (v) => setState(() => _signature = v),
            ),
            Photo(_thumbnail),
            OutlinedButton(
              onPressed: _upload,
              child: const Text('Chọn ảnh món ăn'),
            ),
            if (_thumbnail.isNotEmpty)
              TextButton(
                onPressed: () => setState(() => _thumbnail = ''),
                child: const Text('Gỡ ảnh món ăn'),
              ),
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
