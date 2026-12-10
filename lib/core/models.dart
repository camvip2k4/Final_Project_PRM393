typedef Json = Map<String, dynamic>;

List<Json> rows(dynamic value) => (value as List? ?? [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();
double number(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
String money(dynamic value) {
  final digits = number(value).round().toString();
  return '${digits.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
}

String roleLabel(String role) => switch (role) {
  'admin' => 'Quản trị viên',
  'shop_owner' => 'Chủ quán',
  _ => 'Khách hàng',
};
String statusLabel(dynamic status) => switch (status) {
  'approved' => 'Đã duyệt',
  'rejected' => 'Từ chối',
  _ => 'Chờ duyệt',
};

class Restaurant {
  Restaurant(this.data);
  final Json data;
  String get id => data['id'] as String;
  String get name => data['name'] as String? ?? '';
  String get address => data['address'] as String? ?? '';
  String get avatar => data['avatar_url'] as String? ?? '';
  double get rating => number(data['avg_rating']);
  double get latitude => number(data['latitude']);
  double get longitude => number(data['longitude']);
  double get minPrice => number(data['price_min']);
  double get maxPrice => number(data['price_max']);
  List<Json> get dishes => rows(data['dishes']);
  List<Json> get images => rows(data['restaurant_images']);
  List<Json> get categories =>
      rows(data['restaurant_categories'])
          .map((e) => e['categories'])
          .whereType<Map>()
          .map((e) => Json.from(e))
          .toList();
  bool isOpenAt(DateTime now) {
    final days = (data['open_days'] as List? ?? [1, 2, 3, 4, 5, 6, 7]);
    final start = _minutes(data['open_time']);
    final end = _minutes(data['close_time']);
    if (start == null || end == null) return false;
    final minute = now.hour * 60 + now.minute;
    if (start == end) return days.contains(now.weekday);
    if (start < end) {
      return days.contains(now.weekday) && minute >= start && minute < end;
    }
    final previousDay = now.weekday == 1 ? 7 : now.weekday - 1;
    return (days.contains(now.weekday) && minute >= start) ||
        (days.contains(previousDay) && minute < end);
  }

  static int? _minutes(dynamic time) {
    final parts = '$time'.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }
    return hour * 60 + minute;
  }
}

class RestaurantFilter {
  const RestaurantFilter({
    this.query = '',
    this.categoryId,
    this.budget,
    this.minRating = 0,
    this.openOnly = false,
  });
  final String query;
  final int? categoryId;
  final double? budget;
  final double minRating;
  final bool openOnly;
  List<Restaurant> apply(List<Restaurant> input, DateTime now) {
    final text = normalizeSearch(query.trim());
    return input.where((r) {
      final haystack = normalizeSearch(
        '${r.name} ${r.address} ${r.categories.map((e) => e['name']).join(' ')} ${r.dishes.map((e) => e['name']).join(' ')}',
      );
      return (text.isEmpty || haystack.contains(text)) &&
          (categoryId == null ||
              r.categories.any((c) => c['id'] == categoryId)) &&
          (budget == null || r.minPrice <= budget!) &&
          r.rating >= minRating &&
          (!openOnly || r.isOpenAt(now));
    }).toList();
  }
}

String normalizeSearch(String text) {
  var value = text.toLowerCase();
  const groups = {
    'a': 'àáạảãâầấậẩẫăằắặẳẵ',
    'e': 'èéẹẻẽêềếệểễ',
    'i': 'ìíịỉĩ',
    'o': 'òóọỏõôồốộổỗơờớợởỡ',
    'u': 'ùúụủũưừứựửữ',
    'y': 'ỳýỵỷỹ',
    'd': 'đ',
  };
  groups.forEach((base, accents) {
    for (final rune in accents.runes) {
      value = value.replaceAll(String.fromCharCode(rune), base);
    }
  });
  return value;
}

String? requiredText(String? value) =>
    value == null || value.trim().isEmpty ? 'Vui lòng nhập thông tin.' : null;
String? emailError(String? value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
    ? null
    : 'Email không hợp lệ.';
String? passwordError(String? value) =>
    (value?.length ?? 0) >= 8 ? null : 'Mật khẩu cần ít nhất 8 ký tự.';
String? reviewError(String? value) =>
    (value?.trim().length ?? 0) >= 20 && (value?.trim().length ?? 0) <= 5000
    ? null
    : 'Đánh giá cần từ 20 đến 5.000 ký tự.';
String slugify(String text) =>
    normalizeSearch(text)
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
