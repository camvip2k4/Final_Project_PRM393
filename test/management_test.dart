import 'package:flutter_test/flutter_test.dart';
import 'package:holafood_mobile/features/management/restaurant_editor.dart';

void main() {
  group('Restaurant form validation', () {
    test('accepts real restaurant values, boundary coordinates and overnight hours', () {
      for (final entry in {
        'name': 'Quán cơm Việt',
        'slug': 'quan-com-viet',
        'description': 'Cơm gia đình',
        'address': 'Hà Nội',
        'phone': '0912345678',
        'latitude': '-90',
        'longitude': '180',
        'open_time': '22:00',
        'close_time': '02:00',
        'price_min': '0',
        'price_max': '25000',
        'google_maps_url': 'https://maps.google.com/?q=21,105',
      }.entries) {
        expect(
          restaurantFieldError(entry.key, entry.value, minimumPrice: 0),
          isNull,
          reason: entry.key,
        );
      }
      expect(restaurantFieldError('google_maps_url', ''), isNull);
    });
    test('rejects missing text, malformed identifiers, phone and hours', () {
      for (final entry in {
        'name': ' ',
        'slug': 'Quán_cơm',
        'phone': 'abc123',
        'open_time': '24:00',
        'close_time': '09:60',
      }.entries) {
        expect(
          restaurantFieldError(entry.key, entry.value),
          isNotNull,
          reason: entry.key,
        );
      }
      for (final badPhone in ['091234567', '09123456789', '1912345678']) {
        expect(
          restaurantFieldError('phone', badPhone),
          isNotNull,
          reason: badPhone,
        );
      }
    });
    test(
      'rejects out-of-range and non-finite coordinates and negative prices',
      () {
        for (final entry in {
          'latitude': '90.001',
          'longitude': '-180.001',
          'price_min': '-1',
          'price_max': 'NaN',
        }.entries) {
          expect(
            restaurantFieldError(entry.key, entry.value),
            isNotNull,
            reason: entry.key,
          );
        }
        expect(restaurantFieldError('latitude', 'Infinity'), isNotNull);
        expect(restaurantFieldError('longitude', 'not-a-number'), isNotNull);
        expect(
          restaurantFieldError('price_max', '19999', minimumPrice: 20000),
          isNotNull,
        );
        expect(
          restaurantFieldError('price_max', '20000', minimumPrice: 20000),
          isNull,
        );
        expect(restaurantFieldError('price_max', '10000000000'), isNotNull);
        expect(
          restaurantFieldError('name', List.filled(161, 'a').join()),
          isNotNull,
        );
        expect(
          restaurantFieldError('address', List.filled(501, 'a').join()),
          isNotNull,
        );
      },
    );
    test('rejects unsafe and unrelated map links', () {
      for (final url in [
        'http://maps.google.com/',
        'javascript:alert(1)',
        'https://google.com.evil.example/',
        'https://evil.example/google.com',
        'https://user:password@maps.google.com/',
      ]) {
        expect(
          restaurantFieldError('google_maps_url', url),
          isNotNull,
          reason: url,
        );
      }
      expect(
        restaurantFieldError(
          'google_maps_url',
          'https://maps.app.goo.gl/abcdef',
        ),
        isNull,
      );
    });
  });
}
