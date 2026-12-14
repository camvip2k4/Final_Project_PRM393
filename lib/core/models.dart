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
String? emailError(String? value) {
  final text = value?.trim() ?? '';
  if (text.length > 254) return 'Email tối đa 254 ký tự.';
  return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)
      ? null
      : 'Email không hợp lệ.';
}

String? passwordError(String? value) {
  final text = value ?? '';
  if (text.length < 8) return 'Mật khẩu cần ít nhất 8 ký tự.';
  if (text.trim().isEmpty) return 'Mật khẩu không được chỉ gồm khoảng trắng.';
  if (text.length > 72) return 'Mật khẩu tối đa 72 ký tự.';
  return null;
}

String? fullNameError(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Vui lòng nhập thông tin.';
  if (text.length < 2) return 'Họ và tên cần ít nhất 2 ký tự.';
  if (text.length > 120) return 'Họ và tên tối đa 120 ký tự.';
  return null;
}

String? maxLengthError(
  String? value,
  int max,
  String label, {
  bool required = false,
}) {
  final text = value?.trim() ?? '';
  if (required && text.isEmpty) return 'Vui lòng nhập thông tin.';
  if (text.length > max) return '$label tối đa $max ký tự.';
  return null;
}

String? priceError(String? value, {double? minimumPrice}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Vui lòng nhập thông tin.';
  final n = double.tryParse(text);
  if (n == null || !n.isFinite) return 'Nhập số hợp lệ.';
  if (n < 0) return 'Giá không được âm.';
  if (n > 9999999999.99) return 'Giá quá lớn (tối đa 9.999.999.999 đ).';
  if (minimumPrice != null && n < minimumPrice) {
    return 'Giá cao nhất phải từ giá thấp nhất trở lên.';
  }
  return null;
}

String? sortOrderError(String? value) {
  final n = int.tryParse(value?.trim() ?? '');
  return n == null || n < 0 || n > 999999
      ? 'Nhập số nguyên từ 0 đến 999.999.'
      : null;
}

String? slugError(String? value, {int max = 160}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Vui lòng nhập thông tin.';
  if (text.length > max) return 'Đường dẫn tối đa $max ký tự.';
  return RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(text)
      ? null
      : 'Chỉ dùng chữ thường không dấu, số và dấu gạch nối.';
}

String? phoneError(String? value, {bool required = false}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return required ? 'Vui lòng nhập số điện thoại.' : null;
  return RegExp(r'^0\d{9}$').hasMatch(text)
      ? null
      : 'Số điện thoại phải gồm đúng 10 chữ số (bắt đầu bằng 0).';
}
String? reviewError(String? value) =>
    (value?.trim().length ?? 0) >= 20 && (value?.trim().length ?? 0) <= 5000
    ? null
    : 'Đánh giá cần từ 20 đến 5.000 ký tự.';
String slugify(String text) =>
    normalizeSearch(text)
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');

String formatTimeShort(dynamic time) {
  final raw = '$time'.trim();
  final match = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)').firstMatch(raw);
  if (match == null) return '';
  final h = match.group(1)!.padLeft(2, '0');
  final m = match.group(2)!;
  return '$h:$m';
}

String formatDate(dynamic iso) {
  final raw = '$iso'.trim();
  if (raw.isEmpty || raw == 'null') return '';
  final dt = DateTime.tryParse(raw)?.toLocal();
  if (dt == null) return '';
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  return '$d/$m/${dt.year}';
}

String formatDistance(double km) {
  if (!km.isFinite || km < 0) return '';
  if (km < 1) return '${(km * 1000).round()} m';
  return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
}

String openDaysLabel(dynamic days) {
  final list = (days as List? ?? const []).whereType<int>().toSet().toList()
    ..sort();
  if (list.isEmpty) return 'Chưa có lịch mở cửa';
  if (list.length == 7) return 'Mở cả tuần';
  if (list.length == 6 && !list.contains(7)) return 'Thứ 2 – Thứ 7';
  const names = {
    1: 'T2',
    2: 'T3',
    3: 'T4',
    4: 'T5',
    5: 'T6',
    6: 'T7',
    7: 'CN',
  };
  return list.map((d) => names[d] ?? '$d').join(', ');
}
