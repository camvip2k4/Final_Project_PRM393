import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/catalog_controller.dart';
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
    if (text.length > 1000) return 'Liên kết Google Maps tối đa 1.000 ký tự.';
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
  if (key == 'name') return maxLengthError(text, 160, 'Tên quán', required: true);
  if (key == 'slug') return slugError(text, max: 160);
  if (key == 'description') {
    return maxLengthError(text, 10000, 'Mô tả', required: true);
  }
  if (key == 'address') {
    return maxLengthError(text, 500, 'Địa chỉ', required: true);
  }
  if (requiredText(text) != null) return requiredText(text);
  if (key == 'phone') return phoneError(text, required: true);
  if (key.endsWith('_time') &&
      !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(text)) {
    return 'Giờ hợp lệ từ 00:00 đến 23:59.';
  }
  if (key == 'price_min' || key == 'price_max') {
    return priceError(
      text,
      minimumPrice: key == 'price_max' ? minimumPrice : null,
    );
  }
  if (key == 'latitude' || key == 'longitude') {
    final n = double.tryParse(text);
    if (n == null || !n.isFinite) return 'Nhập số hợp lệ.';
    if (key == 'latitude' && (n < -90 || n > 90)) return 'Vĩ độ từ -90 đến 90.';
    if (key == 'longitude' && (n < -180 || n > 180)) {
      return 'Kinh độ từ -180 đến 180.';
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
  static const _maxLengths = <String, int>{
    'name': 160,
    'slug': 160,
    'description': 10000,
    'address': 500,
    'phone': 10,
    'open_time': 5,
    'close_time': 5,
    'price_min': 13,
    'price_max': 13,
    'google_maps_url': 1000,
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
    final email = await askText(
      context,
      'Email nhận lời mời chủ quán',
      maxLength: 254,
      validator: emailError,
      keyboardType: TextInputType.emailAddress,
    );
    if (email == null || !mounted) return;
    final name = await askText(
      context,
      'Họ tên chủ quán',
      maxLength: 120,
      validator: fullNameError,
    );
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
                initialCenter: selected ?? const LatLng(21.013, 105.525),
                initialZoom: 14,
                onTap: (_, point) => update(() => selected = point),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.prm393.holafood_mobile',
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
                    color: Colors.black54,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      child: Text(
                        '© OpenStreetMap contributors',
                        style: TextStyle(color: Colors.white, fontSize: 11),
                      ),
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

  Future<void> _pickTime(String key) async {
    final parts = _text(key).split(':');
    final initial = parts.length == 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 8,
            minute: int.tryParse(parts[1]) ?? 0,
          )
        : TimeOfDay(hour: key == 'open_time' ? 8 : 22, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null && mounted) {
      final h = picked.hour.toString().padLeft(2, '0');
      final m = picked.minute.toString().padLeft(2, '0');
      setState(() => _fields[key]!.text = '$h:$m');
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
    final canSaveDirect =
        session.isAdmin || (session.isOwner && widget.restaurant != null);
    if (!session.active ||
        !session.signedIn ||
        (!widget.requestMode && !canSaveDirect)) {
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
        if (mounted) {
          unawaited(context.read<CatalogController>().refresh());
        }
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
    final canSaveDirect =
        session.isAdmin || (session.isOwner && widget.restaurant != null);
    final permitted =
        session.signedIn &&
        session.active &&
        (widget.requestMode || canSaveDirect);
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
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _invite,
                          icon: const Icon(Icons.mail_outline),
                          label: const Text('Mời chủ quán mới qua email'),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    for (final key in _labels.keys)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: TextFormField(
                          controller: _fields[key],
                          decoration: InputDecoration(
                            labelText: _labels[key],
                            counterText: key == 'description' ? null : '',
                            suffixIcon: key.endsWith('_time')
                                ? IconButton(
                                    tooltip: 'Chọn giờ',
                                    icon: const Icon(Icons.access_time_rounded),
                                    onPressed: () => _pickTime(key),
                                  )
                                : null,
                          ),
                          minLines: key == 'description' ? 3 : 1,
                          maxLines: key == 'description' ? 5 : 1,
                          maxLength: _maxLengths[key],
                          inputFormatters: key == 'phone'
                              ? [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(10),
                                ]
                              : null,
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
                    const SizedBox(height: 18),
                    Text(
                      'Ngày mở cửa',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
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
                    const SizedBox(height: 16),
                    Text(
                      'Khung bữa ăn',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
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
                    const SizedBox(height: 16),
                    Text(
                      'Danh mục',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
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
                      const SizedBox(height: 18),
                      Photo(
                        _avatar,
                        height: 170,
                        borderRadius: BorderRadius.circular(14),
                        fallbackCategory: _text('name'),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _uploadAvatar,
                            icon: const Icon(Icons.photo_camera_outlined),
                            label: const Text('Chọn ảnh đại diện quán'),
                          ),
                          if (_avatar.isNotEmpty)
                            TextButton(
                              onPressed: () => setState(() => _avatar = ''),
                              child: const Text('Gỡ ảnh đại diện'),
                            ),
                        ],
                      ),
                      if (widget.restaurant != null) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => openPage(
                            context,
                            RestaurantMediaScreen(
                              restaurant: widget.restaurant!,
                            ),
                          ),
                          icon: const Icon(Icons.restaurant_menu_rounded),
                          label: const Text(
                            'Quản lý thư viện ảnh, món ăn và video',
                          ),
                        ),
                      ],
                    ] else
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'Yêu cầu được gửi ở trạng thái chờ quản trị viên duyệt. Sau khi được duyệt, bạn có thể quản lý ảnh, món ăn và video của quán.',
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
