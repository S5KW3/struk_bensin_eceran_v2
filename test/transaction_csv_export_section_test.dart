import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/widgets/transaction_csv_export_section.dart';

Receipt _receipt() => Receipt(
      id: 1,
      receiptNo: '000001',
      storeName: 'SPBU MINI',
      storeAddress: 'Jl. Test',
      storePhone: '0800000000',
      createdAt: DateTime(2026, 1, 2, 9, 0),
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 10,
      unitPrice: 10000,
      amount: 100000,
      vehicleNo: 'B 123 XY',
    );

void main() {
  testWidgets('tombol Ekspor Transaksi (CSV) mengekspor data', (tester) async {
    final receipts = [_receipt()];
    var exportCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionCsvExportSection(
            fetchReceipts: () async => receipts,
            export: (data) async {
              exportCalls++;
              expect(data, receipts);
              return File('test-transaksi.csv');
            },
          ),
        ),
      ),
    );

    expect(
      find.text('Ekspor Transaksi (CSV)'),
      findsOneWidget,
    );

    await tester.tap(find.text('Ekspor Transaksi (CSV)'));
    await tester.pumpAndSettle();

    expect(exportCalls, 1);
    expect(find.textContaining('test-transaksi.csv'), findsOneWidget);
  });

  testWidgets('data kosong menampilkan pesan tanpa membuat file', (tester) async {
    var exportCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionCsvExportSection(
            fetchReceipts: () async => const <Receipt>[],
            export: (data) async {
              exportCalls++;
              return File('unused.csv');
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ekspor Transaksi (CSV)'));
    await tester.pumpAndSettle();

    expect(exportCalls, 0);
    expect(
      find.textContaining('Belum ada data untuk diekspor'),
      findsOneWidget,
    );
  });
}