import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/screens/history_screen.dart';
import 'package:struk_bensin_eceran/utils/history_summary.dart';

Receipt _receipt({
  required String receiptNo,
  required String grade,
  required double volume,
  required int amount,
  String vehicleNo = '',
  String operator = '',
}) {
  return Receipt(
    id: int.parse(receiptNo),
    receiptNo: receiptNo,
    storeName: 'SPBU MINI 47-42100',
    storeAddress: 'Jl. Ahmad Yani km 3\nBalaraja',
    storePhone: '081300005000',
    createdAt: DateTime(2026, 12, 10, 9, 30),
    pumpNo: '01',
    grade: grade,
    volume: volume,
    unitPrice: 0,
    amount: amount,
    vehicleNo: vehicleNo,
    operator: operator,
  );
}

ReceiptItem _item({
  required int id,
  required int receiptId,
  required String productName,
  required String unit,
  required double quantity,
  required int unitPrice,
  required int subtotal,
}) {
  return ReceiptItem(
    id: id,
    receiptId: receiptId,
    productName: productName,
    unit: unit,
    quantity: quantity,
    unitPrice: unitPrice,
    subtotal: subtotal,
  );
}

void main() {
  test('ringkasan memakai operator dan unit dari item pertama', () {
    final receipts = [
      _receipt(
        receiptNo: '000029',
        grade: 'PERTALITE',
        volume: 1.54,
        amount: 42000,
        vehicleNo: 'BB 1111 YY',
        operator: 'AMRAN',
      ),
      _receipt(
        receiptNo: '000026',
        grade: 'GAS LPG 3KG',
        volume: 1,
        amount: 507000,
        vehicleNo: 'Barry',
      ),
    ];
    final items = [
      _item(
        id: 27,
        receiptId: 26,
        productName: 'PERTAMAX',
        unit: 'L',
        quantity: 3,
        unitPrice: 8000,
        subtotal: 24000,
      ),
      _item(
        id: 26,
        receiptId: 26,
        productName: 'GAS LPG 3KG',
        unit: 'tabung',
        quantity: 1,
        unitPrice: 507000,
        subtotal: 507000,
      ),
      _item(
        id: 29,
        receiptId: 29,
        productName: 'PERTALITE',
        unit: 'L',
        quantity: 1.54,
        unitPrice: 27143,
        subtotal: 42000,
      ),
    ];

    final summaries = buildHistorySummaries(receipts, items);

    expect(summaries, hasLength(2));
    expect(
      summaries[0].line,
      'PERTALITE · 1,54 L · Rp 42.000 · BB 1111 YY · AMRAN',
    );
    expect(
      summaries[1].line,
      'GAS LPG 3KG · 1,00 tabung · Rp 507.000 · Barry',
    );
  });

  test('ringkasan memakai L bila receipt_items kosong', () {
    final receipts = [
      _receipt(
        receiptNo: '000026',
        grade: 'GAS LPG 3KG',
        volume: 1,
        amount: 507000,
        vehicleNo: 'Barry',
      ),
    ];

    final summaries = buildHistorySummaries(receipts, const []);

    expect(summaries.single.line, 'GAS LPG 3KG · 1,00 L · Rp 507.000 · Barry');
  });

  testWidgets('Riwayat menampilkan operator dan unit item pertama',
      (tester) async {
    final receipts = [
      _receipt(
        receiptNo: '000029',
        grade: 'PERTALITE',
        volume: 1.54,
        amount: 42000,
        vehicleNo: 'BB 1111 YY',
        operator: 'AMRAN',
      ),
      _receipt(
        receiptNo: '000026',
        grade: 'GAS LPG 3KG',
        volume: 1,
        amount: 507000,
        vehicleNo: 'Barry',
      ),
    ];
    final items = [
      _item(
        id: 26,
        receiptId: 26,
        productName: 'GAS LPG 3KG',
        unit: 'tabung',
        quantity: 1,
        unitPrice: 507000,
        subtotal: 507000,
      ),
      _item(
        id: 29,
        receiptId: 29,
        productName: 'PERTALITE',
        unit: 'L',
        quantity: 1.54,
        unitPrice: 27143,
        subtotal: 42000,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: HistoryScreen(
          historyLoader: () async => buildHistorySummaries(receipts, items),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('PERTALITE · 1,54 L · Rp 42.000 · BB 1111 YY · AMRAN'),
      findsOneWidget,
    );
    expect(
      find.textContaining('GAS LPG 3KG · 1,00 tabung · Rp 507.000 · Barry'),
      findsOneWidget,
    );
  });
}