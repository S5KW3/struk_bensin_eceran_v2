import '../models/receipt.dart';
import '../services/receipt_builder.dart';

/// Membangun teks struk dengan jalur legacy.
///
/// Helper ini dipakai test teks dan kini tidak dipakai oleh
/// [ReceiptBuilder.build] yang memakai template/renderer bytes.
String buildReceiptText(Receipt receipt, {DateTime? printedAt}) {
  final buffer = StringBuffer();
  for (final line in ReceiptBuilder.buildReceiptLines(
    receipt,
    printedAt: printedAt,
  )) {
    buffer.writeln(line.text);
  }
  return buffer.toString();
}
