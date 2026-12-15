import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/services/transaction_csv.dart';
import 'package:struk_bensin_eceran/services/transaction_csv_exporter.dart';

Receipt _receipt({
  int? id,
  String receiptNo = '000001',
  String storeName = 'SPBU MINI',
  String storeAddress = 'Jl. Test',
  String storePhone = '0800000000',
  DateTime? createdAt,
  String pumpNo = '01',
  String grade = 'PERTALITE',
  double volume = 10,
  int unitPrice = 10000,
  int amount = 100000,
  String vehicleNo = '',
  String operator = '',
}) {
  return Receipt(
    id: id,
    receiptNo: receiptNo,
    storeName: storeName,
    storeAddress: storeAddress,
    storePhone: storePhone,
    createdAt: createdAt ?? DateTime(2026, 1, 2, 9, 0),
    pumpNo: pumpNo,
    grade: grade,
    volume: volume,
    unitPrice: unitPrice,
    amount: amount,
    vehicleNo: vehicleNo,
    operator: operator,
  );
}

void main() {
  test('header dan urutan kolom sesuai kebutuhan', () {
    final csv = TransactionCsv.build([_receipt()]);
    final lines = csv.split('\n').where((line) => line.isNotEmpty).toList();

    expect(lines.first, TransactionCsv.headers.join(','));
    expect(lines.first.split(','), TransactionCsv.headers);
    expect(lines, hasLength(2));
  });

  test('CSV diawali UTF-8 BOM', () {
    final withBom = TransactionCsv.withBom([_receipt()]);
    expect(withBom.startsWith('\uFEFF'), isTrue);

    final bytes = utf8.encode(withBom);
    expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
  });

  test('escaping koma, kutip, dan newline', () {
    final csv = TransactionCsv.build([
      _receipt(
        receiptNo: 'ABC,12',
        grade: 'Gula "Sakar"\nBaris',
        vehicleNo: 'B 123 XY',
      ),
    ]);

    expect(csv, contains('"ABC,12"'));
    expect(csv, contains('"Gula ""Sakar""\nBaris"'));
    expect(csv, contains('B 123 XY'));
  });

  test('angka memakai titik desimal dan tanpa pemisah ribuan', () {
    final csv = TransactionCsv.build([
      _receipt(volume: 1.5, unitPrice: 12345, amount: 67890),
    ]);

    expect(csv, contains('1.50'));
    expect(csv, contains('12345'));
    expect(csv, contains('67890'));
  });

  test('data diurutkan berdasarkan tanggal/waktu', () {
    final later = _receipt(
      receiptNo: '000002',
      createdAt: DateTime(2026, 1, 2, 10, 0),
    );
    final earlier = _receipt(
      receiptNo: '000001',
      createdAt: DateTime(2026, 1, 2, 9, 0),
    );

    final rows = TransactionCsv.build([later, earlier])
        .split('\n')
        .skip(1)
        .where((line) => line.isNotEmpty)
        .toList();

    expect(rows.first, contains('000001'));
    expect(rows.last, contains('000002'));
    expect(rows.first, contains('02/01/2026,09:00'));
  });

  test('data kosong tidak menulis file', () async {
    var called = 0;
    final exporter = TransactionCsvExporter(
      writeFile: (contents) async {
        called++;
        return File('unused.csv');
      },
    );

    expect(await exporter.export(const <Receipt>[]), isNull);
    expect(called, 0);
  });

  test('data berisi menulis CSV dengan BOM', () async {
    String? contents;
    final exporter = TransactionCsvExporter(
      writeFile: (value) async {
        contents = value;
        return File('out.csv');
      },
    );

    final file = await exporter.export([_receipt()]);

    expect(file, isNotNull);
    expect(contents, isNotNull);
    expect(contents!.startsWith('\uFEFF'), isTrue);
  });
}