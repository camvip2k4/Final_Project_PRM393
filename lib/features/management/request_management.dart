import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
  late Future<List<Json>> _future;
  String _filter = 'pending';
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _reload();
  }

void _reload() {
    setState(() {
      _future = context.read<Repository>().list('restaurant_requests');
    });
  }
  Future<void> _moderate(Json request, bool approve) async {
    final reason = approve
        ? null
        : await askText(context, 'Lý do từ chối đăng ký');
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
      if (ok) _reload();
    }
  }

  Future<void> _detail(Json request) async {
    final raw = request['request_data'];
    final data = raw is Map ? Json.from(raw) : <String, dynamic>{};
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
                Text('Người gửi: ${request['user_id'] ?? ''}'),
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
                  Text('Lý do từ chối: ${request['reject_reason']}'),
                const SizedBox(height: 16),
                Text('Ảnh đính kèm: ${(data['images'] as List? ?? []).length}'),
                for (final image in rows(data['images']))
                  Photo('${image['image_url'] ?? ''}'),
                const SizedBox(height: 8),
                const Text('Món ăn đề xuất'),
                for (final dish in rows(data['dishes']))
                  ListTile(
                    title: Text('${dish['name']}'),
                    subtitle: Text(money(dish['price'])),
                  ),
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Yêu cầu đăng ký quán'),
      actions: [
        IconButton(
          onPressed: _reload,
          tooltip: 'Tải lại',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: !context.watch<SessionController>().isAdmin
        ? const EmptyState(title: 'Chỉ quản trị viên được truy cập.')
        : Column(
            children: [
              if (_busy) const LinearProgressIndicator(),
              Padding(
                padding: const EdgeInsets.all(16),
                child: DropdownButtonFormField<String>(
                  initialValue: _filter,
                  decoration: const InputDecoration(
                    labelText: 'Trạng thái yêu cầu',
                  ),
                  items: [
                    const DropdownMenuItem(value: 'all', child: Text('Tất cả')),
                    for (final s in ['pending', 'approved', 'rejected'])
                      DropdownMenuItem(value: s, child: Text(statusLabel(s))),
                  ],
                  onChanged: (v) => setState(() => _filter = v ?? 'all'),
                ),
              ),
              Expanded(
                child: AsyncPanel(
                  future: _future,
                  retry: _reload,
                  builder: (data) {
                    final filtered = data
                        .where(
                          (d) => _filter == 'all' || d['status'] == _filter,
                        )
                        .toList();
                    if (filtered.isEmpty) {
                      return const EmptyState(
                        title: 'Không có yêu cầu phù hợp.',
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: filtered.length,
                      itemBuilder: (c, i) {
                        final request = filtered[i];
                        final raw = request['request_data'];
                        final payload = raw is Map
                            ? Json.from(raw)
                            : <String, dynamic>{};
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${payload['name'] ?? 'Yêu cầu đăng ký'}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text('${payload['address'] ?? ''}'),
                                Text(
                                  '${statusLabel(request['status'])} · ${request['created_at'] ?? ''}',
                                ),
                                if ((request['reject_reason'] as String? ?? '')
                                    .isNotEmpty)
                                  Text('Lý do: ${request['reject_reason']}'),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton(
                                      onPressed: () => _detail(request),
                                      child: const Text('Xem chi tiết'),
                                    ),
                                    if (request['status'] == 'pending') ...[
                                      FilledButton.tonal(
                                        onPressed: _busy
                                            ? null
                                            : () => _moderate(request, true),
                                        child: const Text('Duyệt'),
                                      ),
                                      TextButton(
                                        onPressed: _busy
                                            ? null
                                            : () => _moderate(request, false),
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
                    );
                  },
                ),
              ),
            ],
          ),
  );
}
