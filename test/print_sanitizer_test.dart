import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/utils/print_sanitizer.dart';

void main() {
  test('menerjemahkan simbol tipografi ke ASCII untuk printer', () {
    expect(sanitizePrintText('\u00D7'), 'x');
    expect(sanitizePrintText('\u00F7'), '/');
    expect(sanitizePrintText('\u2013'), '-');
    expect(sanitizePrintText('\u2014'), '-');
    expect(sanitizePrintText('\u2018'), "'");
    expect(sanitizePrintText('\u2019'), "'");
    expect(sanitizePrintText('\u201C'), '"');
    expect(sanitizePrintText('\u201D'), '"');
    expect(sanitizePrintText('\u2026'), '...');
  });

  test('menerjemahkan kalimat dengan semua simbol', () {
    expect(
      sanitizePrintText('1,00 × Rp 22.000 ÷ 2 – “sepuluh” ’lima’ …'),
      '1,00 x Rp 22.000 / 2 - "sepuluh" \'lima\' ...',
    );
  });

  test('tidak mengubah teks ASCII dan string kosong', () {
    expect(sanitizePrintText('Rp 20.000  1,00 L'), 'Rp 20.000  1,00 L');
    expect(sanitizePrintText(''), '');
  });
}