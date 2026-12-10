import 'package:flutter_test/flutter_test.dart';
import 'package:holafood_mobile/core/models.dart';

void main() {
  Restaurant restaurant({
    List<int>? days,
    String start = '08:00',
    String end = '22:00',
  }) => Restaurant({
    'id': 'test-id',
    'name': 'Bún bò Hòa Lạc',
    'address': 'Thạch Thất',
    'price_min': 35000,
    'price_max': 55000,
    'avg_rating': 4.5,
    'open_time': start,
    'close_time': end,
    'open_days': days ?? [1, 2, 3, 4, 5, 6, 7],
    'restaurant_categories': [
      {
        'categories': {'id': 1, 'name': 'Bún'},
      },
    ],
    'dishes': [
      {'name': 'Bún bò', 'price': 35000},
    ],
  });
  test(
    'Vietnamese search matches unaccented query and category/budget/rating',
    () {
      final input = [restaurant()];
      expect(
        const RestaurantFilter(
          query: 'bun bo',
          categoryId: 1,
          budget: 40000,
          minRating: 4,
        ).apply(input, DateTime(2026, 12, 7, 12)),
        hasLength(1),
      );
      expect(
        const RestaurantFilter(budget: 30000)
            .apply(input, DateTime(2026, 12, 7, 12)),
        isEmpty,
      );
      expect(
        const RestaurantFilter(categoryId: 2)
            .apply(input, DateTime(2026, 12, 7, 12)),
        isEmpty,
      );
    },
  );
  test('overnight opening belongs to previous opening day after midnight', () {
    final r = restaurant(days: [1], start: '20:00', end: '02:00');
    expect(r.isOpenAt(DateTime(2026, 12, 7, 21)), isTrue);
    expect(r.isOpenAt(DateTime(2026, 12, 8, 1)), isTrue);
    expect(r.isOpenAt(DateTime(2026, 12, 8, 2)), isFalse);
    expect(r.isOpenAt(DateTime(2026, 12, 7, 1)), isFalse);
  });
  test(
    'opening interval end excluded and missing schedule not claimed open',
    () {
      expect(restaurant().isOpenAt(DateTime(2026, 12, 7, 8)), isTrue);
      expect(restaurant().isOpenAt(DateTime(2026, 12, 7, 22)), isFalse);
      expect(
        restaurant(start: 'invalid').isOpenAt(DateTime(2026, 12, 7, 12)),
        isFalse,
      );
    },
  );
  test('boundary validation rejects invalid emails and short reviews', () {
    expect(emailError('name@example.com'), isNull);
    expect(emailError('name@'), isNotNull);
    expect(passwordError('1234567'), isNotNull);
    expect(reviewError('ngon'), isNotNull);
    expect(reviewError('Một trải nghiệm rất đáng để thử.'), isNull);
    expect(reviewError(List.filled(5001, 'a').join()), isNotNull);
    expect(requiredText('  '), isNotNull);
  });
  test('formatting and slug generation preserve intended text', () {
    expect(money(125000), '125.000 đ');
    expect(slugify('Bún bò Hòa Lạc!'), 'bun-bo-hoa-lac');
  });
}
