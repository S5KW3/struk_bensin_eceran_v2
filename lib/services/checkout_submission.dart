import 'package:sqflite/sqflite.dart';

import '../models/cart.dart';
import '../models/receipt.dart';
import 'receipt_writer.dart';

/// Data form layar utama pada saat Simpan/Cetak. Memisahkan form dari
/// [HomeScreen] membuat jalur simpan bisa diuji tanpa widget harness.
class CheckoutForm {
  const CheckoutForm({
    required this.receiptNo,
    required this.storeName,
    required this.storeAddress,
    required this.storePhone,
    required this.pumpNo,
    required this.createdAt,
    required this.vehicleNo,
    required this.operator,
  });

  final String receiptNo;
  final String storeName;
  final String storeAddress;
  final String storePhone;
  final String pumpNo;
  final DateTime createdAt;
  final String vehicleNo;
  final String operator;
}

Receipt receiptFromCheckoutForm({
  required CheckoutForm form,
  required ReceiptCart cart,
}) {
  final first = cart.items.first;
  return Receipt(
    receiptNo: form.receiptNo,
    storeName: form.storeName,
    storeAddress: form.storeAddress,
    storePhone: form.storePhone,
    createdAt: form.createdAt,
    pumpNo: form.pumpNo,
    grade: first.productName,
    volume: first.quantity,
    unitPrice: first.unitPrice,
    amount: cart.total,
    vehicleNo: form.vehicleNo,
    operator: form.operator,
  );
}

/// Menyimpan seluruh keranjang sebagai satu receipt + itemnya.
/// Dipakai oleh [HomeScreen] dan test jalur simpan.
Future<int> saveCheckout({
  required Database db,
  required CheckoutForm form,
  required ReceiptCart cart,
}) async {
  final receipt = receiptFromCheckoutForm(form: form, cart: cart);
  final items = cart.toReceiptItems(receiptId: 0);
  return insertReceiptWithItems(db, receipt, items);
}