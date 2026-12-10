import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';
import 'restaurant_media.dart';

/// Validates persisted restaurant fields before any mutation or request RPC.
String? restaurantFieldError(
  String key,
  String? value, {
  double? minimumPrice,
}) {
  final text = value?.trim() ?? '';
  if (key == 'google_maps_url') {
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    return uri != null &&
            uri.scheme == 'https' &&
            uri.userInfo.isEmpty &&
            (uri.host == 'maps.app.goo.gl' ||
                uri.host == 'goo.gl' ||
                uri.host == 'google.com' ||
                uri.host.endsWith('.google.com'))
        ? null
        : 'Nhập liên kết Google Maps HTTPS hợp lệ.';
  }
  if (requiredText(text) != null) return requiredText(text);
  if (key == 'slug' && !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(text)) {
    return 'Chỉ dùng chữ thường không dấu, số và dấu gạch nối.';
  }
  if (key == 'phone' && !RegExp(r'^\+?[0-9][0-9 .()-]{7,18}$').hasMatch(text)) {
    return 'Số điện thoại không hợp lệ.';
  }
  if (key.endsWith('_time') &&
      !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(text)) {
    return 'Giờ hợp lệ từ 00:00 đến 23:59.';
  }
  if (['latitude', 'longitude', 'price_min', 'price_max'].contains(key)) {
    final n = double.tryParse(text);
    if (n == null || !n.isFinite) return 'Nhập số hợp lệ.';
    if (key == 'latitude' && (n < -90 || n > 90)) return 'Vĩ độ từ -90 đến 90.';
    if (key == 'longitude' && (n < -180 || n > 180)) {
      return 'Kinh độ từ -180 đến 180.';
    }
    if (key.startsWith('price_') && n < 0) return 'Giá không được âm.';
    if (key == 'price_max' && minimumPrice != null && n < minimumPrice) {
      return 'Giá cao nhất phải từ giá thấp nhất trở lên.';
    }
  }
  return null;
}

class RestaurantEditor extends StatefulWidget {
  const RestaurantEditor({
    super.key,
    this.restaurant,
    this.requestMode = false,
  });
  final Restaurant? restaurant;
  final bool requestMode;
  @override
  State<RestaurantEditor> createState() => _RestaurantEditorState();
}

class _RestaurantEditorState extends State<RestaurantEditor> {
  final _form = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  final Set<int> _categories = {};
  final Set<int> _days = {};
  final Set<String> _meals = {};
  List<Json> _options = [], _owners = [];
  bool _loading = true, _busy = false;
  String? _error, _owner;
  String _avatar = '';
  static const _labels = {
    'name': 'Tên quán',
    'slug': 'Đường dẫn (slug)',
    'description': 'Mô tả',
    'address': 'Địa chỉ',
    'phone': 'Số điện thoại',
    'latitude': 'Vĩ độ',
    'longitude': 'Kinh độ',
    'open_time': 'Giờ mở cửa (HH:mm)',
    'close_time': 'Giờ đóng cửa (HH:mm)',
    'price_min': 'Giá thấp nhất (đ)',
    'price_max': 'Giá cao nhất (đ)',
    'google_maps_url': 'Liên kết Google Maps (HTTPS)',
  };
  @override
  void initState() {
    super.initState();
    final data = widget.restaurant?.data ?? <String, dynamic>{};
    for (final key in _labels.keys) {
      var value = data[key]?.toString() ?? '';
      if (key.endsWith('_time') && value.length >= 5) {
        value = value.substring(0, 5);
      }
      _fields[key] = TextEditingController(text: value);
    }
    _days.addAll(
      (data['open_days'] as List? ?? [1, 2, 3, 4, 5, 6, 7]).whereType<int>(),
    );
    _meals.addAll(
      (data['meal_periods'] as List? ?? ['all_day']).whereType<String>(),
    );
    _categories.addAll(
      widget.restaurant?.categories.map((e) => e['id']).whereType<int>() ?? [],
    );
    _avatar = widget.restaurant?.avatar ?? '';
    _owner = data['owner_id'] as String?;
    _load();
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _text(String key) => _fields[key]!.text.trim();
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<Repository>();
      final admin = context.read<SessionController>().isAdmin;
      final options = await repo.categories();
      final owners = admin && !widget.requestMode
          ? await repo.list('profiles', order: 'full_name', ascending: true)
          : <Json>[];
      if (!mounted) return;
      setState(() {
        _options = options;
        _owners = owners
            .where(
              (p) =>
                  ['shop_owner', 'admin'].contains(p['role']) &&
                  p['is_active'] != false,
            )
            .toList();
      });
    } catch (e) {
      if (mounted) setState(() => _error = readableError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _validate(String key, String? value) => restaurantFieldError(
    key,
    value,
    minimumPrice: double.tryParse(_text('price_min')),
  );

  Future<void> _invite() async {
    final email = await askText(context, 'Email nhận lời mời chủ quán');
    if (email == null || !mounted) return;
    if (emailError(email) != null) {
      message(context, emailError(email)!);
      return;
    }
    final name = await askText(context, 'Họ tên chủ quán');
    if (name == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final response = await context.read<Repository>().client.functions.invoke(
        'admin-create-owner',
        body: {'email': email, 'full_name': name},
      );
      if (response.status < 200 || response.status >= 300) {
        throw StateError('Không gửi được lời mời.');
      }
      if (!mounted) return;
      message(
        context,
        'Đã gửi lời mời qua email. Chọn chủ quán trong danh sách sau khi tải lại.',
      );
      await _load();
    } catch (e) {
      if (mounted) message(context, readableError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _uploadAvatar() async {
    setState(() => _busy = true);
    try {
      final url = await pickUpload(context);
      if (url != null && mounted) setState(() => _avatar = url);
    } catch (e) {
      if (mounted) {
        message(context, e is StateError ? e.message : readableError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _map() async {
    final lat = double.tryParse(_text('latitude'));
    final lng = double.tryParse(_text('longitude'));
    LatLng? selected =
        lat != null &&
            lng != null &&
            lat.isFinite &&
            lng.isFinite &&
            lat.abs() <= 90 &&
            lng.abs() <= 180
        ? LatLng(lat, lng)
        : null;
    final result = await showDialog<LatLng>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, update) => AlertDialog(
          title: const Text('Chạm bản đồ để đặt vị trí'),
          content: SizedBox(
            width: 600,
            height: 420,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: selected ?? const LatLng(21.0285, 105.8542),
                initialZoom: 14,
                onTap: (_, point) => update(() => selected = point),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'vn.holafood.mobile',
                ),
                if (selected != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: selected!,
                        width: 48,
                        height: 48,
                        child: const Icon(
                          Icons.location_pin,
                          size: 48,
                          color: Colors.deepOrange,
                        ),
                      ),
                    ],
                  ),
                const Align(
                  alignment: Alignment.bottomRight,
                  child: ColoredBox(
                    color: Colors.white,
                    child: Padding(
                      padding: EdgeInsets.all(4),
                      child: Text('© OpenStreetMap contributors'),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: selected == null
                  ? null
                  : () => Navigator.pop(dialog, selected),
              child: const Text('Dùng vị trí'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _fields['latitude']!.text = result.latitude.toStringAsFixed(6);
        _fields['longitude']!.text = result.longitude.toStringAsFixed(6);
      });
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_categories.isEmpty || _days.isEmpty || _meals.isEmpty) {
      message(
        context,
        'Chọn ít nhất một danh mục, ngày mở cửa và khung bữa ăn.',
      );
      return;
    }
    final session = context.read<SessionController>();
    if (!session.active ||
        !session.signedIn ||
        (!widget.requestMode && !session.isOwner)) {
      message(context, 'Bạn không có quyền lưu thông tin.');
      return;
    }
    if (session.isAdmin && !widget.requestMode && _owner == null) {
      message(context, 'Chọn chủ quán đang hoạt động.');
      return;
    }
    setState(() => _busy = true);
    final repo = context.read<Repository>();
    final data = <String, dynamic>{
      for (final key in _labels.keys) key: _text(key),
      'latitude': double.parse(_text('latitude')),
      'longitude': double.parse(_text('longitude')),
      'price_min': double.parse(_text('price_min')),
      'price_max': double.parse(_text('price_max')),
      'open_days': _days.toList()..sort(),
      'meal_periods': _meals.toList(),
    };
    if (_text('google_maps_url').isEmpty) {
      data['google_maps_url'] =
          'https://maps.google.com/?q=${data['latitude']},${data['longitude']}';
    }
    try {
      if (widget.requestMode) {
        await repo.submitRequest({
          ...data,
          'category_ids': _categories.toList(),
          'images': <Json>[],
          'dishes': <Json>[],
        });
      } else {
        await repo.saveRestaurant({
          ...data,
          if (widget.restaurant != null) 'id': widget.restaurant!.id,
          if (session.isAdmin) 'owner_id': _owner,
          'avatar_url': _avatar.isEmpty ? null : _avatar,
        }, _categories.toList());
      }
      if (!mounted) return;
      message(
        context,
        widget.requestMode
            ? 'Đã gửi yêu cầu. Vui lòng chờ quản trị viên duyệt.'
            : 'Đã lưu thông tin quán.',
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) message(context, readableError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final permitted =
        session.signedIn &&
        session.active &&
        (widget.requestMode || session.isOwner);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.requestMode
              ? 'Đăng ký quán ăn'
              : widget.restaurant == null
              ? 'Thêm quán ăn'
              : 'Sửa thông tin quán',
        ),
      ),
      body: !permitted
          ? const EmptyState(title: 'Bạn không có quyền truy cập.')
          : _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? EmptyState(
              title: _error!,
              action: FilledButton(
                onPressed: _load,
                child: const Text('Thử lại'),
              ),
            )
          : AbsorbPointer(
              absorbing: _busy,
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (session.isAdmin && !widget.requestMode) ...[
                      DropdownButtonFormField<String>(
                        initialValue: _owners.any((p) => p['id'] == _owner)
                            ? _owner
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Chủ quán',
                        ),
                        items: _owners
                            .map(
                              (p) => DropdownMenuItem(
                                value: '${p['id']}',
                                child: Text(
                                  '${p['full_name']} · ${p['email'] ?? p['id']}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _owner = v),
                        validator: (v) =>
                            v == null ? 'Vui lòng chọn chủ quán.' : null,
                      ),
                      TextButton.icon(
                        onPressed: _invite,
                        icon: const Icon(Icons.mail_outline),
                        label: const Text('Mời chủ quán mới qua email'),
                      ),
                    ],
                    for (final key in _labels.keys)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: TextFormField(
                          controller: _fields[key],
                          decoration: InputDecoration(labelText: _labels[key]),
                          minLines: key == 'description' ? 3 : 1,
                          maxLines: key == 'description' ? 5 : 1,
                          keyboardType:
                              [
                                'latitude',
                                'longitude',
                                'price_min',
                                'price_max',
                              ].contains(key)
                              ? const TextInputType.numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                )
                              : key == 'phone'
                              ? TextInputType.phone
                              : TextInputType.text,
                          validator: (v) => _validate(key, v),
                          onChanged: key == 'name' && widget.restaurant == null
                              ? (v) {
                                  _fields['slug']!.text = slugify(v);
                                }
                              : null,
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: _map,
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Chọn tọa độ trên bản đồ'),
                    ),
                    const Text('Ngày mở cửa'),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (var day = 1; day <= 7; day++)
                          FilterChip(
                            label: Text(
                              day == 7 ? 'Chủ nhật' : 'Thứ ${day + 1}',
                            ),
                            selected: _days.contains(day),
                            onSelected: (v) => setState(() {
                              v ? _days.add(day) : _days.remove(day);
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text('Khung bữa ăn'),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final meal in {
                          'all_day': 'Cả ngày',
                          'breakfast': 'Bữa sáng',
                          'lunch': 'Bữa trưa',
                          'dinner': 'Bữa tối',
                          'late_night': 'Ăn khuya',
                        }.entries)
                          FilterChip(
                            label: Text(meal.value),
                            selected: _meals.contains(meal.key),
                            onSelected: (v) => setState(() {
                              if (v) {
                                if (meal.key == 'all_day') {
                                  _meals.clear();
                                } else {
                                  _meals.remove('all_day');
                                }
                                _meals.add(meal.key);
                              } else {
                                _meals.remove(meal.key);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text('Danh mục'),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final c in _options)
                          FilterChip(
                            label: Text('${c['name']}'),
                            selected: _categories.contains(c['id']),
                            onSelected: (v) => setState(() {
                              v
                                  ? _categories.add(c['id'] as int)
                                  : _categories.remove(c['id']);
                            }),
                          ),
                      ],
                    ),
                    if (!widget.requestMode) ...[
                      const SizedBox(height: 16),
                      Photo(_avatar),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: _uploadAvatar,
                            child: const Text('Chọn ảnh đại diện quán'),
                          ),
                          if (_avatar.isNotEmpty)
                            TextButton(
                              onPressed: () => setState(() => _avatar = ''),
                              child: const Text('Gỡ ảnh đại diện'),
                            ),
                        ],
                      ),
                      if (widget.restaurant != null)
                        OutlinedButton(
                          onPressed: () => openPage(
                            context,
                            RestaurantMediaScreen(
                              restaurant: widget.restaurant!,
                            ),
                          ),
                          child: const Text(
                            'Quản lý thư viện ảnh, món ăn và video',
                          ),
                        ),
                    ] else
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'Yêu cầu được gửi ở trạng thái chờ duyệt. Sau khi được cấp quyền chủ quán, bạn có thể tải ảnh, món ăn và video.',
                        ),
                      ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(
                        _busy
                            ? 'Đang lưu…'
                            : widget.requestMode
                            ? 'Gửi yêu cầu'
                            : 'Lưu thông tin',
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
