import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/screens/preview_screen.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';

void main() {
  testWidgets('Preview dua baris sinkron dengan cetak dan tanpa ellipsis',
      (tester) async {
    final receipt = Receipt(
      id: 1,
      receiptNo: '020123',
      storeName: 'SPBU MINI 47-42100',
      storeAddress: 'Jl. Ahmad Yani km 3\nBalaraja',
      storePhone: '081300005000',
      createdAt: DateTime(2026, 12, 10, 9, 30),
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 1,
      unitPrice: 22000,
      amount: 42000,
      vehicleNo: 'B 1234 XY',
      operator: 'ARYA',
    );
    final items = [
      ReceiptItem(
        receiptId: 1,
        productName: 'GAS LPG 3KG',
        unit: 'Tb',
        quantity: 1,
        unitPrice: 22000,
        subtotal: 22000,
      ),
      ReceiptItem(
        receiptId: 1,
        productName: 'PERTAMAX',
        unit: 'L',
        quantity: 1.14,
        unitPrice: 17500,
        subtotal: 20000,
      ),
    ];

    final template = defaultReceiptTemplate(
      receiptData(receipt),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PreviewScreen(
          template: template,
          receipt: receipt,
          items: items,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('1,00 Tb × Rp 22.000'), findsOneWidget);
    expect(find.textContaining('1,14 L × Rp 17.500'), findsOneWidget);
    expect(find.textContaining('Rp 22.000'), findsWidgets);
    expect(find.textContaining('Rp 20.000'), findsWidgets);
    expect(find.textContaining('...'), findsNothing);
  });
}