import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../models/receipt.dart';
import '../models/receipt_template.dart';
import 'default_receipt_template.dart';
import 'receipt_template_repository.dart';

/// Mengambil template aktif dari database, dengan fallback ke default
/// in-memory bila kosong atau gagal dibaca.
Future<ReceiptTemplate> resolveReceiptTemplate(
  Database db,
  Receipt receipt, {
  DateTime? printedAt,
}) async {
  final data = receiptData(receipt, printedAt: printedAt);
  final repository = ReceiptTemplateRepository(db);

  try {
    final active = await repository.getActiveTemplate();
    if (active == null) {
      debugPrint('[receipt] fallback: no active template');
      return defaultReceiptTemplate(data);
    }
    return active;
  } catch (e) {
    debugPrint('[receipt] fallback: $e');
    return defaultReceiptTemplate(data);
  }
}