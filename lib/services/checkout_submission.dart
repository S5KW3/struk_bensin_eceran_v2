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
        this.customerName,
        this.paymentStatus = 'paid',
                this.amountPaid,
                this.cashReceived,
              });

              final String receiptNo;
              final String storeName;
              final String storeAddress;
              final String storePhone;
              final String pumpNo;
              final DateTime createdAt;
              final String vehicleNo;
              final String operator;
              final String? customerName;
              final String paymentStatus;
              final int? amountPaid;
              final int? cashReceived;
    }

/// Menyusun receipt dari form, termasuk status pembayaran.
///
/// [validatePayment] dipakai dulu oleh UI agar bisa menampilkan error;
/// fungsi ini juga menolak payload partial/unpaid yang tidak valid sehingga
/// jalur simpan tidak bisa melewati validasi lewat call lain.
Receipt receiptFromCheckoutForm({
  required CheckoutForm form,
  required ReceiptCart cart,
}) {
  final validation = validatePayment(form: form, total: cart.total);
  if (validation != null) throw FormatException(validation);

  final total = cart.total;
  final paid = form.paymentStatus == 'paid'
      ? total
      : form.paymentStatus == 'unpaid'
          ? 0
          : form.amountPaid ?? 0;
  final due = total - paid;
    final cashReceived = form.paymentStatus == 'paid'
        ? form.cashReceived ?? 0
        : 0;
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
      amount: total,
      vehicleNo: form.vehicleNo,
      operator: form.operator,
      customerName: form.customerName,
      paymentStatus: form.paymentStatus,
      amountPaid: paid,
      amountDue: due,
      cashReceived: cashReceived,
    );
  }

/// Validasi pembayaran sebelum simpan/cetak.
///
/// Lunas selalu menulis amountPaid = total dan amountDue = 0. Jika uang
/// diterima diisi, harus >= total; kosong dianggap tepat total. Partial
/// harus 0 < amountPaid < total dan nama pelanggan wajib. Unpaid wajib
/// nama pelanggan dan sisa seluruh total.
String? validatePayment({
  required CheckoutForm form,
  required int total,
}) {
  return validatePaymentValues(
    status: form.paymentStatus,
    customerName: form.customerName,
    amountPaid: form.amountPaid,
    cashReceived: form.cashReceived,
    total: total,
  );
}

/// Validasi nilai pembayaran tanpa membangun [CheckoutForm].
String? validatePaymentValues({
  required String status,
  required String? customerName,
  required int? amountPaid,
  required int? cashReceived,
  required int total,
}) {
  if (total <= 0) return 'Total transaksi tidak valid';

  final customer = customerName?.trim() ?? '';
  switch (status) {
    case 'paid':
      if (cashReceived != null && cashReceived < total) {
        return 'Uang diterima kurang dari total';
      }
      return null;
    case 'partial':
      if (amountPaid == null || amountPaid <= 0) {
        return 'Jumlah dibayar harus lebih dari 0';
      }
      if (amountPaid >= total) {
        return 'Jumlah dibayar harus kurang dari total';
      }
      if (customer.isEmpty) return 'Nama pelanggan wajib diisi';
      return null;
    case 'unpaid':
      if (customer.isEmpty) return 'Nama pelanggan wajib diisi';
      return null;
    default:
      return 'Status pembayaran tidak valid';
  }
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