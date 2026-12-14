import 'package:flutter/services.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/catalog_controller.dart';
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
  Map<String, String> _ownerNames = {};
  String _search = '', _filter = 'all';
  bool _busy = false;
  int _dropdownVersion = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final repo = context.read<Repository>();
    setState(() {
      _future = widget.section == 'restaurants'
          ? () async {
              final results = await Future.wait([
                repo.restaurants(includeInactive: true),
                repo.list('profiles', order: 'full_name', ascending: true),
              ]);
              final profiles = results[1] as List<Json>;
              _ownerNames = {
                for (final p in profiles)
                  '${p['id']}':
                      '${p['full_name'] ?? ''}'.trim().isNotEmpty
                      ? '${p['full_name']}'
                      : '${p['email'] ?? p['id']}',
              };
              return (results[0] as List<Restaurant>)
                  .map((e) => e.data)
                  .toList();
            }()
          : widget.section == 'categories'
          ? repo.categories()
          : repo.list('profiles');
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await perform(context, action);
    if (mounted) {
      setState(() {
        _busy = false;
        if (!ok) _dropdownVersion++;
      });
      if (ok) {
        _reload();
        if (widget.section != 'profiles') {
          unawaited(context.read<CatalogController>().refresh());
        }
      }
    }
  }

  Future<void> _restaurant(Json? data) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => RestaurantEditor(
          restaurant: data == null ? null : Restaurant(data),
        ),
      ),
    );
    if (mounted) {
      _reload();
      if (saved == true) {
        unawaited(context.read<CatalogController>().refresh());
      }
    }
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
      if (mounted) setState(() => _dropdownVersion++);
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
    if (saved == true && mounted) {
      _reload();
      unawaited(context.read<CatalogController>().refresh());
    }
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
    final scheme = Theme.of(context).colorScheme;
    final title =
        {
          'restaurants': 'Quản lý quán ăn',
          'categories': 'Quản lý danh mục',
          'profiles': 'Quản lý người dùng',
        }[widget.section] ??
        '';
    final filterOptions = widget.section == 'restaurants'
        ? const {
            'all': 'Tất cả',
            'active': 'Hoạt động',
            'inactive': 'Tạm ẩn',
            'unverified': 'Chưa xác minh',
          }
        : const {
            'all': 'Tất cả',
            'active': 'Hoạt động',
            'inactive': 'Bị khóa',
            'admin': 'Quản trị viên',
            'shop_owner': 'Chủ quán',
            'customer': 'Khách hàng',
          };

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (session.isAdmin && widget.section != 'profiles')
            IconButton(
              onPressed: _busy
                  ? null
                  : () => widget.section == 'categories'
                        ? _category(null)
                        : _restaurant(null),
              tooltip: widget.section == 'categories'
                  ? 'Thêm danh mục'
                  : 'Thêm quán ăn',
              icon: const Icon(Icons.add_circle_outline_rounded),
            ),
          IconButton(
            onPressed: _reload,
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: !session.isAdmin
          ? const EmptyState(title: 'Chỉ quản trị viên được truy cập.')
          : Column(
              children: [
                if (_busy) const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Tìm theo tên, email, địa chỉ hoặc slug…',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                        onChanged: (v) =>
                            setState(() => _search = normalizeSearch(v.trim())),
                      ),
                      if (widget.section != 'categories') ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final e in filterOptions.entries)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(e.value),
                                    selected: _filter == e.key,
                                    onSelected: (_) =>
                                        setState(() => _filter = e.key),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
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
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: filtered.length,
                        itemBuilder: (c, i) {
                          final d = filtered[i];
                          if (widget.section == 'categories') {
                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: scheme.surfaceContainer,
                                  child: Text(
                                    '${d['icon'] ?? ''}'.trim().isNotEmpty
                                        ? '${d['icon']}'
                                        : '🍽️',
                                    style: const TextStyle(fontSize: 20),
                                  ),
                                ),
                                title: Text(
                                  '${d['name'] ?? ''}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${d['slug']} · Thứ tự ${d['sort_order']}',
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Sửa danh mục',
                                      onPressed:
                                          _busy ? null : () => _category(d),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                    IconButton(
                                      tooltip: 'Xóa danh mục',
                                      onPressed: _busy
                                          ? null
                                          : () => _deleteCategory(d),
                                      icon: Icon(
                                        Icons.delete_outline,
                                        color: scheme.error,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }

                          if (widget.section == 'restaurants') {
                            final isActive = d['is_active'] != false;
                            final isVerified = d['is_verified'] == true;
                            final ownerLabel =
                                _ownerNames['${d['owner_id']}'] ??
                                (d['owner_id'] == null
                                    ? 'Chưa gán chủ quán'
                                    : '${d['owner_id']}');
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Photo(
                                          '${d['avatar_url'] ?? ''}',
                                          height: 60,
                                          width: 60,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          fallbackCategory: '${d['name']}',
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${d['name'] ?? ''}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                '${d['address'] ?? ''}',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                              const SizedBox(height: 6),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: [
                                                  StatusBadge(
                                                    label: isActive
                                                        ? 'Hoạt động'
                                                        : 'Tạm ẩn',
                                                    color: isActive
                                                        ? const Color(
                                                            0xFF15803D,
                                                          )
                                                        : scheme.error,
                                                    compact: true,
                                                  ),
                                                  StatusBadge(
                                                    label: isVerified
                                                        ? 'Đã xác minh'
                                                        : 'Chưa xác minh',
                                                    color: isVerified
                                                        ? scheme.primary
                                                        : scheme
                                                              .onSurfaceVariant,
                                                    compact: true,
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Chủ quán: $ownerLabel',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: _busy
                                              ? null
                                              : () => _restaurant(d),
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 16,
                                          ),
                                          label: const Text('Sửa / gán chủ'),
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 38),
                                          ),
                                        ),
                                        FilledButton.tonal(
                                          onPressed: _busy
                                              ? null
                                              : () => _flag(d, 'is_verified'),
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 38),
                                          ),
                                          child: Text(
                                            isVerified
                                                ? 'Gỡ xác minh'
                                                : 'Xác minh',
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _flag(d, 'is_active'),
                                          child: Text(
                                            isActive ? 'Tạm ẩn' : 'Khôi phục',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }

                          final isUserActive = d['is_active'] != false;
                          final role = [
                            'customer',
                            'shop_owner',
                            'admin',
                          ].contains(d['role'])
                              ? d['role'] as String
                              : 'customer';
                          final displayName =
                              '${d['full_name'] ?? 'Thành viên'}';
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: scheme.primaryContainer,
                                        child: Text(
                                          displayName.trim().isNotEmpty
                                              ? displayName
                                                    .trim()[0]
                                                    .toUpperCase()
                                              : 'U',
                                          style: TextStyle(
                                            color: scheme.onPrimaryContainer,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              displayName,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                            Text(
                                              '${d['email'] ?? ''}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      StatusBadge(
                                        label: isUserActive
                                            ? 'Hoạt động'
                                            : 'Bị khóa',
                                        color: isUserActive
                                            ? const Color(0xFF15803D)
                                            : scheme.error,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          key: ValueKey(
                                            '${d['id']}-$role-$_dropdownVersion',
                                          ),
                                          initialValue: role,
                                          isExpanded: true,
                                          decoration: const InputDecoration(
                                            labelText: 'Vai trò',
                                            isDense: true,
                                          ),
                                          items: [
                                            for (final r in [
                                              'customer',
                                              'shop_owner',
                                              'admin',
                                            ])
                                              DropdownMenuItem(
                                                value: r,
                                                child: Text(roleLabel(r)),
                                              ),
                                          ],
                                          onChanged: _busy
                                              ? null
                                              : (v) {
                                                  if (v != null &&
                                                      v != d['role']) {
                                                    _user(d, role: v);
                                                  }
                                                },
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      OutlinedButton(
                                        onPressed: _busy
                                            ? null
                                            : () => _user(
                                                d,
                                                active: !isUserActive,
                                              ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: isUserActive
                                              ? scheme.error
                                              : const Color(0xFF15803D),
                                        ),
                                        child: Text(
                                          isUserActive ? 'Khóa' : 'Mở khóa',
                                        ),
                                      ),
                                    ],
                                  ),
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
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Tên danh mục',
                counterText: '',
              ),
              validator: (v) =>
                  maxLengthError(v, 100, 'Tên danh mục', required: true),
              onChanged: widget.category == null
                  ? (v) => _slug.text = slugify(v)
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _slug,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Đường dẫn (slug)',
                counterText: '',
              ),
              validator: (v) => slugError(v, max: 100),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _icon,
              maxLength: 16,
              decoration: const InputDecoration(
                labelText: 'Biểu tượng emoji (tùy chọn)',
                counterText: '',
              ),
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
            const SizedBox(height: 20),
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
