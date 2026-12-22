import 'package:intl/intl.dart';

import '../utils/format.dart';

class Receipt {
  const Receipt({
    this.id,
    required this.receiptNo,
    required this.storeName,
    required this.storeAddress,
    required this.storePhone,
    required this.createdAt,
    required this.pumpNo,
    required this.grade,
    required this.volume,
    required this.unitPrice,
    required this.amount,
    required this.vehicleNo,
        this.operator = '',
            this.customerName,
            this.paymentStatus = 'paid',
            this.amountPaid = 0,
            this.amountDue = 0,
            this.cashReceived = 0,
          });

          final int? id;
          final String receiptNo;
          final String storeName;
          final String storeAddress;
          final String storePhone;
          final DateTime createdAt;
          final String pumpNo;
          final String grade;
          final double volume;
          final int unitPrice;
          final int amount;
          final String vehicleNo;
          final String operator;
          final String? customerName;
          final String paymentStatus;
          final int amountPaid;
          final int amountDue;

          /// Uang yang diterima dari pembeli pada transaksi Lunas.
          ///
          /// Nilai ini hanya untuk preview/print transaksi aktif. Tidak dimasukkan
          /// ke [toMap] karena Opsi 1 tidak menambah kolom DB dan reprint dari
          /// riwayat memang tidak menampilkan kembalian.
          final int cashReceived;

          String get vehicleDisplay {
            final trimmed = vehicleNo.trim();
            return trimmed.isEmpty ? 'Not Entered' : trimmed;
          }

          String get formattedVolume => formatVolume(volume);

          String get formattedCreatedAt =>
              DateFormat('dd/MM/yyyy HH:mm').format(createdAt);

          /// Kembalian untuk struk Lunas; bukan data yang disimpan ke DB.
          int get change =>
              paymentStatus == 'paid' && cashReceived > amount
                  ? cashReceived - amount
                  : 0;

  Map<String, Object?> toMap() {
      // cashReceived sengaja tidak disertakan: tidak ada kolom DB dan tidak
      // ikut backup. Rebuild dari riwayat memakai 0 sesuai Opsi 1.
      final map = <String, Object?>{
        'receipt_no': receiptNo,
        'store_name': storeName,
        'store_address': storeAddress,
        'store_phone': storePhone,
        'created_at': createdAt.toIso8601String(),
        'pump_no': pumpNo,
        'grade': grade,
        'volume': volume,
        'unit_price': unitPrice,
        'amount': amount,
        'vehicle_no': vehicleNo,
        'customerName': customerName,
              'paymentStatus': paymentStatus,
              'amountPaid': amountPaid,
              'amountDue': amountDue,
              'operator': operator,
            };
            return map;
    }

  factory Receipt.fromMap(Map<String, Object?> map) {
    return Receipt(
      id: map['id'] as int?,
      receiptNo: map['receipt_no'] as String? ?? '',
      storeName: map['store_name'] as String? ?? '',
      storeAddress: map['store_address'] as String? ?? '',
      storePhone: map['store_phone'] as String? ?? '',
      createdAt: DateTime.parse(map['created_at'] as String),
      pumpNo: map['pump_no'] as String? ?? '',
      grade: map['grade'] as String? ?? '',
      volume: (map['volume'] as num?)?.toDouble() ?? 0,
      unitPrice: map['unit_price'] as int? ?? 0,
      amount: map['amount'] as int? ?? 0,
            vehicleNo: map['vehicle_no'] as String? ?? '',
            operator: map['operator'] as String? ?? '',
            customerName: map['customerName'] as String?,
            paymentStatus: map['paymentStatus'] as String? ?? 'paid',
            amountPaid: map['amountPaid'] as int? ?? (map['amount'] as int? ?? 0),
            amountDue: map['amountDue'] as int? ?? 0,
          );
  }
}
