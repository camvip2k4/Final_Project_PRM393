import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/catalog_controller.dart';
import '../../core/models.dart';
import '../../core/repository.dart';
import '../../core/session_controller.dart';
import '../../core/widgets.dart';

class RequestManagementScreen extends StatefulWidget {
  const RequestManagementScreen({super.key});
  @override
  State<RequestManagementScreen> createState() =>
      _RequestManagementScreenState();
}

class _RequestManagementScreenState extends State<RequestManagementScreen> {
  late Future<(List<Json>, Map<String, String>)> _future;
  String _filter = 'pending';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final repo = context.read<Repository>();
    setState(() {
      _future = () async {
        final results = await Future.wait([
          repo.list('restaurant_requests'),
          repo.list('profiles'),
        ]);
        final profiles = results[1];
        final names = {
          for (final p in profiles)
            '${p['id']}': '${p['full_name'] ?? ''}'.trim().isNotEmpty
                ? '${p['full_name']} (${p['email'] ?? ''})'
                : '${p['email'] ?? p['id']}',
        };
        return (results[0], names);
      }();
    });
  }

  Future<void> _moderate(Json request, bool approve) async {
    final reason = approve
        ? null
        : await askText(
            context,
            'Lý do từ chối đăng ký',
            maxLength: 1000,
            validator: (v) =>
                maxLengthError(v, 1000, 'Lý do từ chối', required: true),
          );
    if ((!approve && reason == null) || !mounted) return;
    if (approve &&
        !await confirm(
          context,
          'Duyệt yêu cầu và tạo quán ăn cho người gửi?',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final ok = await perform(context, () async {
      await context.read<Repository>().rpc('moderate_restaurant_request', {
        'p_request_id': request['id'],
        'p_approve': approve,
        'p_reason': reason,
      });
    });
    if (mounted) {
      setState(() => _busy = false);
      if (ok) {
        _reload();
        if (approve) {
          unawaited(context.read<CatalogController>().refresh());
        }
      }
    }
  }

  Future<void> _detail(Json request, Map<String, String> names) async {
    final raw = request['request_data'];
    final data = raw is Map ? Json.from(raw) : <String, dynamic>{};
    final sender = names['${request['user_id']}'] ?? '${request['user_id'] ?? ''}';
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${data['name'] ?? 'Chi tiết yêu cầu'}'),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Người gửi: $sender'),
                const SizedBox(height: 4),
                Text('Trạng thái: ${statusLabel(request['status'])}'),
                for (final e in {
                  'name': 'Tên quán',
                  'slug': 'Đường dẫn',
                  'description': 'Mô tả',
                  'address': 'Địa chỉ',
                  'phone': 'Điện thoại',
                  'latitude': 'Vĩ độ',
                  'longitude': 'Kinh độ',
                  'open_time': 'Giờ mở cửa',
                  'close_time': 'Giờ đóng cửa',
                  'open_days': 'Ngày mở cửa',
                  'meal_periods': 'Khung bữa ăn',
                  'price_min': 'Giá thấp nhất',
                  'price_max': 'Giá cao nhất',
                  'google_maps_url': 'Google Maps',
                  'category_ids': 'Mã danh mục',
                }.entries)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SelectableText(
                      '${e.value}: ${data[e.key] ?? 'Chưa cung cấp'}',
                    ),
                  ),
                if ((request['reject_reason'] as String? ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Lý do từ chối: ${request['reject_reason']}'),
                  ),
                const SizedBox(height: 16),
                Text('Ảnh đính kèm: ${(data['images'] as List? ?? []).length}'),
                for (final image in rows(data['images']))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Photo(
                      '${image['image_url'] ?? ''}',
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                if (rows(data['dishes']).isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('Món ăn đề xuất'),
                  for (final dish in rows(data['dishes']))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${dish['name']}'),
                      subtitle: Text(money(dish['price'])),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yêu cầu đăng ký quán'),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: !context.watch<SessionController>().isAdmin
          ? const EmptyState(title: 'Chỉ quản trị viên được truy cập.')
          : AsyncPanel(
              future: _future,
              retry: _reload,
              builder: (loaded) {
                final data = loaded.$1;
                final names = loaded.$2;
                final filtered = data
                    .where((d) => _filter == 'all' || d['status'] == _filter)
                    .toList();
                return Column(
                  children: [
                    if (_busy) const LinearProgressIndicator(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                      child: SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final e in {
                              'pending': 'Chờ duyệt',
                              'approved': 'Đã duyệt',
                              'rejected': 'Từ chối',
                              'all': 'Tất cả',
                            }.entries)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    '${e.value} (${e.key == 'all' ? data.length : data.where((d) => d['status'] == e.key).length})',
                                  ),
                                  selected: _filter == e.key,
                                  onSelected: (_) =>
                                      setState(() => _filter = e.key),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? const EmptyState(
                              title: 'Không có yêu cầu phù hợp.',
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                6,
                                16,
                                24,
                              ),
                              itemCount: filtered.length,
                              itemBuilder: (c, i) {
                                final request = filtered[i];
                                final raw = request['request_data'];
                                final payload = raw is Map
                                    ? Json.from(raw)
                                    : <String, dynamic>{};
                                final status = '${request['status'] ?? 'pending'}';
                                final sender =
                                    names['${request['user_id']}'] ??
                                    'Người dùng';
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${payload['name'] ?? 'Yêu cầu đăng ký'}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                            ),
                                            StatusBadge(
                                              label: statusLabel(status),
                                              color: switch (status) {
                                                'approved' => const Color(
                                                  0xFF15803D,
                                                ),
                                                'rejected' => scheme.error,
                                                _ => const Color(0xFFB45309),
                                              },
                                              compact: true,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text('${payload['address'] ?? ''}'),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Người gửi: $sender · ${formatDate(request['created_at'])}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                        if ((request['reject_reason'] as String? ??
                                                '')
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            'Lý do: ${request['reject_reason']}',
                                            style: TextStyle(
                                              color: scheme.error,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 12),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            OutlinedButton(
                                              onPressed: () =>
                                                  _detail(request, names),
                                              style: OutlinedButton.styleFrom(
                                                minimumSize: const Size(0, 38),
                                              ),
                                              child: const Text('Xem chi tiết'),
                                            ),
                                            if (status == 'pending') ...[
                                              FilledButton(
                                                onPressed: _busy
                                                    ? null
                                                    : () => _moderate(
                                                        request,
                                                        true,
                                                      ),
                                                style: FilledButton.styleFrom(
                                                  minimumSize: const Size(
                                                    0,
                                                    38,
                                                  ),
                                                ),
                                                child: const Text('Duyệt'),
                                              ),
                                              TextButton(
                                                onPressed: _busy
                                                    ? null
                                                    : () => _moderate(
                                                        request,
                                                        false,
                                                      ),
                                                style: TextButton.styleFrom(
                                                  foregroundColor: scheme.error,
                                                ),
                                                child: const Text('Từ chối'),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
