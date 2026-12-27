import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/utils/placeholder_formatter.dart';

void main() {
  group('PlaceholderFormatter alias label', () {
    test('{{table}} menunjuk ke {{pump}}', () {
      final value = PlaceholderFormatter.resolve(
        key: 'table',
        data: {'pump': 'Meja 1'},
      );
      expect(value, 'Meja 1');
    });

    test('{{cashier}} menunjuk ke {{operator}}', () {
      final value = PlaceholderFormatter.resolve(
        key: 'cashier',
        data: {'operator': 'AMRAN'},
      );
      expect(value, 'AMRAN');
    });

    test('{{customer}} memakai vehicle meski customerName ada', () {
      final value = PlaceholderFormatter.resolve(
        key: 'customer',
        data: {'customerName': 'Budi', 'vehicle': 'BB 1111 YY'},
      );
      expect(value, 'BB 1111 YY');
    });

    test('{{customer}} menunjuk ke {{vehicle}}', () {
      final value = PlaceholderFormatter.resolve(
        key: 'customer',
        data: {'vehicle': 'BB 1111 YY'},
      );
      expect(value, 'BB 1111 YY');
    });

    test('placeholder lama tetap berfungsi', () {
      const data = <String, String>{
        'pump': 'Pompa A',
        'operator': 'Kasir',
        'vehicle': 'B 1234 XY',
      };
      expect(PlaceholderFormatter.resolve(key: 'pump', data: data), 'Pompa A');
      expect(
        PlaceholderFormatter.resolve(key: 'operator', data: data),
        'Kasir',
      );
      expect(
        PlaceholderFormatter.resolve(key: 'vehicle', data: data),
        'B 1234 XY',
      );
    });

    test('alias tanpa data fallback ke null seperti placeholder biasa', () {
      expect(
        PlaceholderFormatter.resolve(key: 'table', data: const {}),
        isNull,
      );
      expect(
        PlaceholderFormatter.resolve(key: 'cashier', data: const {}),
        isNull,
      );
      expect(
        PlaceholderFormatter.resolve(key: 'customer', data: const {}),
        isNull,
      );
    });
  });
}