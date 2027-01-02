import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/utils/product_initials.dart';

void main() {
  test('inisial dua huruf mengikuti kategori kata', () {
    expect(productInitials('PERTALITE'), 'PE');
    expect(productInitials('MINYAK TANAH'), 'MT');
    expect(productInitials('GAS LPG 3KG'), 'GL');
    expect(productInitials('BIOSOLAR'), 'BI');
    expect(productInitials('  pertalite   turbo  '), 'PT');
  });
}
