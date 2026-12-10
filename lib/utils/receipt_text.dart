import '../models/receipt.dart';
import '../services/receipt_builder.dart';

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
