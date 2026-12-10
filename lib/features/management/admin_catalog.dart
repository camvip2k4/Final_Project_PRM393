import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';
import 'restaurant_editor.dart';

class AdminCatalogScreen extends StatefulWidget {
  const AdminCatalogScreen({super.key, required this.section});
  final String section;
  @override
  State<AdminCatalogScreen> createState() => _AdminCatalogScreenState();
}

class _AdminCatalogScreenState extends State<AdminCatalogScreen> {
  late Future<List<Json>> _future;
  String _search = '', _filter = 'all';
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = widget.section == 'restaurants'
          ? context
                .read<Repository>()
                .restaurants(includeInactive: true)
                .then((r) => r.map((e) => e.data).toList())
          : widget.section == 'categories'
          ? context.read<Repository>().categories()
          : context.read<Repository>().list('profiles');
    });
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

  Future<void> _restaurant(Json? data) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RestaurantEditor(
          restaurant: data == null ? null : Restaurant(data),
        ),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _flag(Json data, String key) async {
    final value = data[key] != true;
    if (!await confirm(
          context,
          key == 'is_active'
              ? value
                    ? 'Khôi phục hoạt động quán này?'
                    : 'Tạm ẩn quán này?'
              : value
              ? 'Xác minh quán này?'
              : 'Gỡ xác minh quán này?',
        ) ||
        !mounted) {
      return;
    }
    await _run(() async {
      const fields = [
        'id',
        'name',
        'slug',
        'description',
        'address',
        'latitude',
        'longitude',
        'phone',
        'open_time',
        'close_time',
        'open_days',
        'meal_periods',
        'price_min',
        'price_max',
        'google_maps_url',
        'avatar_url',
      ];
      final payload = <String, dynamic>{
        for (final field in fields)
          if (data.containsKey(field)) field: data[field],
        key: value,
      };
      await context.read<Repository>().saveRestaurant(
        payload,
        Restaurant(data).categories
            .map((category) => category['id'])
            .whereType<int>()
            .toList(),
      );
    });
  }

  Future<void> _user(Json user, {String? role, bool? active}) async {
    final nextRole = role ?? user['role'] as String? ?? 'customer';
    final nextActive = active ?? user['is_active'] != false;
    if (!await confirm(
          context,
          'Cập nhật ${user['full_name']} thành ${roleLabel(nextRole)}, ${nextActive ? 'hoạt động' : 'bị khóa'}?',
        ) ||
        !mounted) {
      return;
    }
    await _run(() async {
      await context.read<Repository>().rpc('admin_set_user', {
        'p_user_id': user['id'],
        'p_role': nextRole,
        'p_is_active': nextActive,
      });
      if (mounted && user['id'] == context.read<Repository>().userId) {
        await context.read<SessionController>().refresh();
      }
    });
  }

  Future<void> _category(Json? current) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _CategoryEditor(category: current)),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _deleteCategory(Json category) async {
    if (!await confirm(
          context,
          'Xóa danh mục ${category['name']}? Danh mục đang dùng không thể xóa.',
        ) ||
        !mounted) {
      return;
    }
    await _run(() async {
      final repo = context.read<Repository>();
      final count = await repo.client
          .from('restaurant_categories')
          .count()
          .eq('category_id', category['id']);
      if (count > 0) throw StateError('Danh mục đang được sử dụng.');
      await repo.client.from('categories').delete().eq('id', category['id']);
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final title =
        {
          'restaurants': 'Quán ăn',
          'categories': 'Danh mục',
          'profiles': 'Người dùng',
        }[widget.section] ??
        '';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: !session.isAdmin
          ? const EmptyState(title: 'Chỉ quản trị viên được truy cập.')
          : Column(
              children: [
                if (_busy) const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      TextField(
                        decoration: const InputDecoration(
                          labelText:
                              'Tìm theo tên, email, địa chỉ hoặc đường dẫn',
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (v) =>
                            setState(() => _search = normalizeSearch(v.trim())),
                      ),
                      if (widget.section != 'categories')
                        DropdownButtonFormField<String>(
                          initialValue: _filter,
                          decoration: const InputDecoration(
                            labelText: 'Lọc trạng thái',
                          ),
                          items: [
                            for (final e
                                in (widget.section == 'restaurants'
                                        ? {
                                            'all': 'Tất cả',
                                            'active': 'Hoạt động',
                                            'inactive': 'Tạm ẩn',
                                            'unverified': 'Chưa xác minh',
                                          }
                                        : {
                                            'all': 'Tất cả',
                                            'active': 'Hoạt động',
                                            'inactive': 'Bị khóa',
                                            'admin': 'Quản trị viên',
                                            'shop_owner': 'Chủ quán',
                                            'customer': 'Khách hàng',
                                          })
                                    .entries)
                              DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => _filter = v ?? 'all'),
                        ),
                      if (widget.section != 'profiles')
                        FilledButton.icon(
                          onPressed: _busy
                              ? null
                              : () => widget.section == 'categories'
                                    ? _category(null)
                                    : _restaurant(null),
                          icon: const Icon(Icons.add),
                          label: Text(
                            widget.section == 'categories'
                                ? 'Thêm danh mục'
                                : 'Thêm quán ăn',
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: AsyncPanel(
                    future: _future,
                    retry: _reload,
                    builder: (data) {
                      final filtered = data.where((d) {
                        if (!normalizeSearch(
                          '${d['name'] ?? ''} ${d['full_name'] ?? ''} ${d['email'] ?? ''} ${d['address'] ?? ''} ${d['slug'] ?? ''}',
                        ).contains(_search)) {
                          return false;
                        }
                        return switch (_filter) {
                          'active' => d['is_active'] != false,
                          'inactive' => d['is_active'] == false,
                          'unverified' => d['is_verified'] != true,
                          'all' => true,
                          _ => d['role'] == _filter,
                        };
                      }).toList();
                      if (filtered.isEmpty) {
                        return const EmptyState(
                          title: 'Không có dữ liệu phù hợp.',
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: filtered.length,
                        itemBuilder: (c, i) {
                          final d = filtered[i];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${d[widget.section == 'profiles' ? 'full_name' : 'name'] ?? ''}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  if (widget.section == 'restaurants') ...[
                                    Text('${d['address']}'),
                                    Text(
                                      '${d['is_verified'] == true ? 'Đã xác minh' : 'Chưa xác minh'} · ${d['is_active'] != false ? 'Hoạt động' : 'Tạm ẩn'}',
                                    ),
                                    Text(
                                      'Chủ quán: ${d['owner_id'] ?? 'Chưa gán'}',
                                    ),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _restaurant(d),
                                          child: const Text(
                                            'Sửa / gán chủ quán',
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _flag(d, 'is_verified'),
                                          child: Text(
                                            d['is_verified'] == true
                                                ? 'Gỡ xác minh'
                                                : 'Xác minh',
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _flag(d, 'is_active'),
                                          child: Text(
                                            d['is_active'] == false
                                                ? 'Khôi phục'
                                                : 'Tạm ẩn',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ] else if (widget.section ==
                                      'categories') ...[
                                    Text(
                                      '${d['slug']} · Thứ tự ${d['sort_order']}',
                                    ),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _category(d),
                                          child: const Text('Sửa'),
                                        ),
                                        TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _deleteCategory(d),
                                          child: const Text('Xóa'),
                                        ),
                                      ],
                                    ),
                                  ] else ...[
                                    Text('${d['email'] ?? ''}'),
                                    Text(
                                      '${roleLabel(d['role'] as String? ?? '')} · ${d['is_active'] != false ? 'Hoạt động' : 'Bị khóa'}',
                                    ),
                                    DropdownButton<String>(
                                      value:
                                          [
                                            'customer',
                                            'shop_owner',
                                            'admin',
                                          ].contains(d['role'])
                                          ? d['role'] as String
                                          : 'customer',
                                      isExpanded: true,
                                      items: [
                                        for (final role in [
                                          'customer',
                                          'shop_owner',
                                          'admin',
                                        ])
                                          DropdownMenuItem(
                                            value: role,
                                            child: Text(roleLabel(role)),
                                          ),
                                      ],
                                      onChanged: _busy
                                          ? null
                                          : (v) {
                                              if (v != null && v != d['role']) {
                                                _user(d, role: v);
                                              }
                                            },
                                    ),
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _user(
                                              d,
                                              active: d['is_active'] == false,
                                            ),
                                      child: Text(
                                        d['is_active'] == false
                                            ? 'Mở khóa tài khoản'
                                            : 'Khóa tài khoản',
                                      ),
                                    ),
                                  ],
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

class _CategoryEditor extends StatefulWidget {
  const _CategoryEditor({this.category});
  final Json? category;
  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _slug, _icon, _sort;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    final c = widget.category;
    _name = TextEditingController(text: c?['name'] as String? ?? '');
    _slug = TextEditingController(text: c?['slug'] as String? ?? '');
    _icon = TextEditingController(text: c?['icon'] as String? ?? '');
    _sort = TextEditingController(text: '${c?['sort_order'] ?? 0}');
  }

  @override
  void dispose() {
    _name.dispose();
    _slug.dispose();
    _icon.dispose();
    _sort.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (!context.read<SessionController>().isAdmin) return;
    setState(() => _busy = true);
    final repo = context.read<Repository>();
    final data = {
      'name': _name.text.trim(),
      'slug': _slug.text.trim(),
      'icon': _icon.text.trim(),
      'sort_order': int.parse(_sort.text.trim()),
    };
    final ok = await perform(context, () async {
      if (widget.category == null) {
        await repo.insert('categories', data);
      } else {
        await repo.client
            .from('categories')
            .update(data)
            .eq('id', widget.category!['id']);
      }
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.category == null ? 'Thêm danh mục' : 'Sửa danh mục'),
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
              decoration: const InputDecoration(labelText: 'Tên danh mục'),
              validator: requiredText,
              onChanged: widget.category == null
                  ? (v) => _slug.text = slugify(v)
                  : null,
            ),
            TextFormField(
              controller: _slug,
              decoration: const InputDecoration(labelText: 'Đường dẫn (slug)'),
              validator: (v) =>
                  RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$')
                      .hasMatch(v?.trim() ?? '')
                  ? null
                  : 'Dùng chữ thường không dấu, số và dấu gạch nối.',
            ),
            TextFormField(
              controller: _icon,
              decoration: const InputDecoration(
                labelText: 'Biểu tượng (tùy chọn)',
              ),
            ),
            TextFormField(
              controller: _sort,
              decoration: const InputDecoration(labelText: 'Thứ tự hiển thị'),
              keyboardType: TextInputType.number,
              validator: (v) => (int.tryParse(v?.trim() ?? '') ?? -1) < 0
                  ? 'Nhập số nguyên không âm.'
                  : null,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Đang lưu…' : 'Lưu danh mục'),
            ),
          ],
        ),
      ),
    ),
  );
}
