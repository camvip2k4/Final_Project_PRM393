import 'package:material_ui/material_ui.dart';

import '../../core/catalog_controller.dart';
import '../../core/models.dart';

Future<void> showCatalogFilterSheet(
  BuildContext context,
  CatalogController catalog,
) async {
  var budget = catalog.budget;
  var minRating = catalog.minRating;
  var meal = catalog.meal;
  var sort = catalog.sort;
  var distanceKm = catalog.distanceKm;
  var openOnly = catalog.openOnly;
  var resetEpoch = 0;
  var clearCategory = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(
      builder: (c, update) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            8,
            24,
            24 + MediaQuery.viewInsetsOf(c).bottom,
          ),
          child: Column(
            key: ValueKey('filter-$resetEpoch'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tìm đúng quán bạn muốn',
                      style: Theme.of(c).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => update(() {
                      budget = null;
                      minRating = 0;
                      openOnly = false;
                      sort = 'rating';
                      meal = 'all';
                      distanceKm = null;
                      clearCategory = true;
                      resetEpoch++;
                    }),
                    child: const Text('Đặt lại'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<double>(
                initialValue: budget ?? 0,
                decoration: const InputDecoration(
                  labelText: 'Ngân sách tối thiểu của quán',
                ),
                items: [
                  const DropdownMenuItem(
                    value: 0,
                    child: Text('Mọi mức giá'),
                  ),
                  for (final value in [30000.0, 50000.0, 100000.0, 200000.0])
                    DropdownMenuItem(
                      value: value,
                      child: Text('Từ ${money(value)} trở xuống'),
                    ),
                ],
                onChanged: (v) => update(() => budget = v == 0 ? null : v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<double>(
                initialValue: minRating,
                decoration: const InputDecoration(
                  labelText: 'Đánh giá tối thiểu',
                ),
                items: [
                  for (final value in [0.0, 3.0, 4.0, 4.5])
                    DropdownMenuItem(
                      value: value,
                      child: Text(value == 0 ? 'Mọi đánh giá' : 'Từ $value sao'),
                    ),
                ],
                onChanged: (v) => update(() => minRating = v ?? 0),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: meal,
                decoration: const InputDecoration(labelText: 'Bữa ăn'),
                items: [
                  for (final e in {
                    'all': 'Mọi bữa',
                    'breakfast': 'Bữa sáng',
                    'lunch': 'Bữa trưa',
                    'dinner': 'Bữa tối',
                    'late_night': 'Ăn đêm',
                  }.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => update(() => meal = v ?? 'all'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: (sort == 'distance' && catalog.position == null)
                    ? 'rating'
                    : sort,
                decoration: const InputDecoration(labelText: 'Sắp xếp theo'),
                items: [
                  for (final e in {
                    'rating': 'Đánh giá cao nhất',
                    'price': 'Giá tăng dần',
                    'price_desc': 'Giá giảm dần',
                    'reviews': 'Nhiều đánh giá',
                    'views': 'Nhiều lượt xem',
                    'newest': 'Mới nhất',
                    'value': 'Ngon bổ rẻ',
                    if (catalog.position != null) 'distance': 'Gần nhất',
                  }.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => update(() => sort = v ?? 'rating'),
              ),
              if (catalog.position != null) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<double>(
                  initialValue: distanceKm ?? 0,
                  decoration: const InputDecoration(labelText: 'Khoảng cách'),
                  items: [
                    for (final value in [0.0, 1.0, 3.0, 5.0, 10.0])
                      DropdownMenuItem(
                        value: value,
                        child: Text(
                          value == 0 ? 'Không giới hạn' : 'Trong $value km',
                        ),
                      ),
                  ],
                  onChanged: (v) => update(() => distanceKm = v == 0 ? null : v),
                ),
              ],
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Chỉ hiển thị quán đang mở cửa'),
                value: openOnly,
                onChanged: (v) => update(() => openOnly = v),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  if (clearCategory) catalog.setCategory(null);
                  catalog.applyFilters(
                    budget: budget,
                    minRating: minRating,
                    meal: meal,
                    sort: sort,
                    distanceKm: distanceKm,
                    openOnly: openOnly,
                  );
                  Navigator.pop(c);
                },
                child: const Text('Áp dụng bộ lọc'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
