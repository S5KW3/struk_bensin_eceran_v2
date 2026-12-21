import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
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
    String customerName = '',
    String paymentStatus = 'paid',
    int amountPaid = 0,
    int amountDue = 0,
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
        customerName: customerName.isEmpty ? null : customerName,
        paymentStatus: paymentStatus,
        amountPaid: amountPaid,
        amountDue: amountDue,
      );
}

ReceiptItem _item({
  int? id,
  required int receiptId,
  required String product,
  String unit = 'L',
  double quantity = 1,
  int unitPrice = 10000,
  int? subtotal,
}) {
  return ReceiptItem(
    id: id,
    receiptId: receiptId,
    productId: 1,
    productName: product,
    unit: unit,
    quantity: quantity,
    unitPrice: unitPrice,
    subtotal: subtotal ?? (quantity * unitPrice).round(),
  );
}

List<String> _rows(String csv) =>
    csv.split('\n').where((line) => line.isNotEmpty).toList();

void main() {
  test('header dan urutan kolom sesuai kebutuhan', () {
    final csv = TransactionCsv.build([_receipt(id: 1)], []);
    final lines = _rows(csv);

    expect(lines.first, TransactionCsv.headers.join(','));
    expect(lines.first.split(','), TransactionCsv.headers);
    expect(lines, hasLength(2));
  });

  test('satu receipt single-item dan satu receipt 3 item menghasilkan 4 baris', () {
    final single = _receipt(
      id: 1,
      receiptNo: '000001',
      createdAt: DateTime(2026, 1, 2, 9, 0),
      grade: 'PERTALITE',
      volume: 2,
      unitPrice: 10000,
      amount: 20000,
    );
    final multi = _receipt(
      id: 2,
      receiptNo: '000002',
      createdAt: DateTime(2026, 1, 2, 10, 0),
      grade: 'PERTAMAX',
      volume: 3,
      unitPrice: 17500,
      amount: 130000,
    );

    final csv = TransactionCsv.build([multi, single], [
      _item(
        id: 1,
        receiptId: 1,
        product: 'PERTALITE',
        quantity: 2,
        unitPrice: 10000,
        subtotal: 20000,
      ),
      _item(
        id: 2,
        receiptId: 2,
        product: 'PERTAMAX',
        quantity: 3,
        unitPrice: 17500,
        subtotal: 52500,
      ),
      _item(
        id: 3,
        receiptId: 2,
        product: 'ARBON',
        unit: 'kg',
        quantity: 5,
        unitPrice: 12500,
        subtotal: 62500,
      ),
      _item(
        id: 4,
        receiptId: 2,
        product: 'LPG',
        unit: 'unit',
        quantity: 1,
        unitPrice: 15000,
        subtotal: 15000,
      ),
    ]);

    final lines = _rows(csv);
    expect(lines, hasLength(5)); // header + 4 item
    expect(lines.first, TransactionCsv.headers.join(','));
    expect(lines[1], contains('000001'));
    expect(lines[1], contains('PERTALITE'));
    expect(lines[1], contains('20000'));
    expect(lines[1], contains('20000')); // subtotal dan total transaksi
    expect(lines[2], contains('000002'));
    expect(lines[2], contains('PERTAMAX'));
    expect(lines[3], contains('ARBON'));
    expect(lines[3], contains('12500'));
    expect(lines[4], contains('LPG'));
    expect(lines[4], contains('15000'));
    expect(lines[4], contains('130000'));
  });

  test('CSV memuat kolom pembayaran di akhir', () {
    final partial = _receipt(
      id: 1,
      receiptNo: '000001',
      amount: 100000,
      customerName: 'Budi',
      paymentStatus: 'partial',
      amountPaid: 40000,
      amountDue: 60000,
      createdAt: DateTime(2026, 1, 2, 9, 0),
    );
    final unpaid = _receipt(
          id: 2,
          receiptNo: '000002',
          amount: 70000,
          customerName: 'Ani',
          paymentStatus: 'unpaid',
          amountPaid: 0,
          amountDue: 70000,
          createdAt: DateTime(2026, 1, 2, 10, 0),
        );
        final paid = _receipt(
          id: 3,
          receiptNo: '000003',
          amount: 150000,
          customerName: 'Citra',
          paymentStatus: 'paid',
          amountPaid: 150000,
          amountDue: 0,
          createdAt: DateTime(2026, 1, 2, 11, 0),
        );

        final csv = TransactionCsv.build([partial, unpaid, paid], [
          _item(id: 1, receiptId: 1, product: 'PERTALITE', subtotal: 100000),
          _item(id: 2, receiptId: 2, product: 'PERTAMAX', subtotal: 70000),
          _item(id: 3, receiptId: 3, product: 'DEX', subtotal: 150000),
        ]);
        final lines = _rows(csv);

        expect(
          lines.first.split(',').sublist(15),
          ['Pelanggan', 'Status Pembayaran', 'Dibayar', 'Sisa Utang'],
        );
        expect(lines[1], contains('Budi'));
        expect(lines[1], contains('Bayar Sebagian'));
        expect(lines[1], contains('40000'));
        expect(lines[1], contains('60000'));
        expect(lines[2], contains('Ani'));
        expect(lines[2], contains('Bayar Nanti'));
        expect(lines[2], contains('0'));
        expect(lines[2], contains('70000'));
        expect(lines[3], contains('Citra'));
        expect(lines[3], contains('Lunas'));
        expect(lines[3], contains('150000'));
        expect(lines[3], contains('0'));
      });

  test('CSV diawali UTF-8 BOM', () {
    final withBom = TransactionCsv.withBom([_receipt(id: 1)], []);
    expect(withBom.startsWith('\uFEFF'), isTrue);

    final bytes = utf8.encode(withBom);
    expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
  });

  test('escaping koma, kutip, dan newline', () {
    final csv = TransactionCsv.build([
      _receipt(
        id: 1,
        receiptNo: 'ABC,12',
        storeAddress: 'Jl. Test, Kel. "A"\nBaris',
      ),
    ], [
      _item(
        id: 1,
        receiptId: 1,
        product: 'Gula "Sakar"\nBaris',
      ),
    ]);

    expect(csv, contains('"ABC,12"'));
    expect(csv, contains('"Jl. Test, Kel. ""A""\nBaris"'));
    expect(csv, contains('"Gula ""Sakar""\nBaris"'));
  });

  test('angka memakai titik desimal dan tanpa pemisah ribuan', () {
    final csv = TransactionCsv.build([
      _receipt(id: 1, volume: 1.5, unitPrice: 12000, amount: 18000),
    ], [
      _item(
        id: 1,
        receiptId: 1,
        product: 'PERTALITE',
        quantity: 1.5,
        unitPrice: 12000,
        subtotal: 18000,
      ),
    ]);

    expect(csv, contains('1.50'));
    expect(csv, contains('12000'));
    expect(csv, contains('18000'));
  });

  test('data diurutkan berdasarkan tanggal/waktu', () {
    final later = _receipt(
      id: 2,
      receiptNo: '000002',
      createdAt: DateTime(2026, 1, 2, 10, 0),
    );
    final earlier = _receipt(
      id: 1,
      receiptNo: '000001',
      createdAt: DateTime(2026, 1, 2, 9, 0),
    );

    final rows = _rows(
      TransactionCsv.build([later, earlier], []),
    ).skip(1).toList();

    expect(rows.first, contains('000001'));
    expect(rows.last, contains('000002'));
    expect(rows.first, contains('02/01/2026,09:00'));
  });

  test('receipt tanpa item memakai baris sintetis dari field legacy', () {
    final csv = TransactionCsv.build([
      _receipt(
        id: 1,
        receiptNo: '000001',
        grade: 'PERTALITE',
        volume: 10,
        unitPrice: 12345,
        amount: 123450,
      ),
    ], []);

    final rows = _rows(csv);
    expect(rows, hasLength(2));
    expect(rows[1], contains('PERTALITE'));
    expect(rows[1], contains('10.00'));
    expect(rows[1], contains('12345'));
    expect(rows[1], contains('123450'));
  });

  test('item pada receipt yang sama diurutkan berdasarkan id', () {
    final csv = TransactionCsv.build([
      _receipt(id: 1, receiptNo: '000001'),
    ], [
      _item(id: 3, receiptId: 1, product: 'THIRD'),
      _item(id: 1, receiptId: 1, product: 'FIRST'),
      _item(id: 2, receiptId: 1, product: 'SECOND'),
    ]);

    final rows = _rows(csv).skip(1).toList();
    expect(rows, hasLength(3));
    expect(rows[0], contains('FIRST'));
    expect(rows[1], contains('SECOND'));
    expect(rows[2], contains('THIRD'));
  });

  test('banyak receipt tanpa item membuat satu baris sintetis per receipt', () {
    final csv = TransactionCsv.build([
      _receipt(id: 1, receiptNo: '000001', grade: 'PERTALITE', amount: 20000),
      _receipt(id: 2, receiptNo: '000002', grade: 'PERTAMAX', amount: 50000),
    ], []);

    final rows = _rows(csv);
    expect(rows, hasLength(3)); // header + 2 fallback
    expect(rows[1], contains('000001'));
    expect(rows[1], contains('20000'));
    expect(rows[2], contains('000002'));
    expect(rows[2], contains('50000'));
  });

  test('data kosong tidak menulis file', () async {
    var called = 0;
    final exporter = TransactionCsvExporter(
      writeFile: (contents) async {
        called++;
        return File('unused.csv');
      },
    );

    expect(await exporter.export(const <Receipt>[], const <ReceiptItem>[]), isNull);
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

    final file = await exporter.export(
      [_receipt(id: 1)],
      [_item(id: 1, receiptId: 1, product: 'PERTALITE')],
    );

    expect(file, isNotNull);
    expect(contents, isNotNull);
    expect(contents!.startsWith('\uFEFF'), isTrue);
    expect(utf8.encode(contents!).sublist(0, 3), [0xEF, 0xBB, 0xBF]);
  });
}