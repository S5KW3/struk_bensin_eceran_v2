import 'package:sqflite/sqflite.dart';

import '../models/receipt.dart';
import '../models/receipt_item.dart';
import '../models/receipt_line.dart';
import '../models/receipt_template.dart';
import '../utils/format.dart';
import 'default_receipt_template.dart';
import 'receipt_item_repository.dart';
import 'receipt_renderer.dart';
import 'template_parser.dart';

export '../models/receipt_line.dart';

class ReceiptBuilder {
  const ReceiptBuilder._();

    static Future<List<int>> build(
              Receipt receipt, {
              DateTime? printedAt,
              ReceiptTemplate? template,
              Database? db,
              List<ReceiptItem>? items,
              String? storeLogoPath,
            }) async {
          // Jalur cetak baru: template dari DB (opsional) -> parser -> renderer.
          // Jika template tidak diberikan, tetap memakai default in-memory agar
          // pemanggil lama dan oracle test PR #1/#4 tetap kompatibel.
          final effectiveItems = items ??
              (db != null && receipt.id != null
                  ? await ReceiptItemRepository(db).getItemsByReceiptId(receipt.id!)
                  : null);
          final data = receiptData(receipt, printedAt: printedAt);
          final resolvedTemplate = template ?? defaultReceiptTemplate(data);
          final ops = const TemplateParser().parse(
                      resolvedTemplate,
                      data,
                      items: effectiveItems,
                      storeLogoPath: storeLogoPath,
                    );
          return const ReceiptRenderer().render(
            ops,
            paperWidth: resolvedTemplate.paperWidth,
          );
        }

  /// Baris struk versi legacy/orakel.
  ///
  /// [build] tidak memanggil metode ini lagi; jalur cetak memakai template,
  /// parser, dan renderer. Method ini tetap dipakai oleh helper teks
  /// `buildReceiptText` dan test oracle/golden bytes.
  static List<ReceiptLine> buildReceiptLines(
    Receipt receipt, {
    DateTime? printedAt,
  }) {
    final now = printedAt ?? receipt.createdAt;
    final lines = <ReceiptLine>[
      ReceiptLine(receipt.storeName, bold: true, center: false),
      ..._addressLines(receipt.storeAddress),
      if (receipt.storePhone.trim().isNotEmpty)
        ReceiptLine('Tlp ${receipt.storePhone}', center: false),
      const ReceiptLine('', center: false),
      ReceiptLine(
        leftRight(
          '${_two(now.day)}/${_two(now.month)}/${now.year}',
          '${_two(now.hour)}:${_two(now.minute)}',
          receiptWidth,
        ),
        center: false,
      ),
      ReceiptLine('Receipt No. :${receipt.receiptNo}', center: false),
      const ReceiptLine('', center: false),
      ReceiptLine(
        leftRight('Pump No.', receipt.pumpNo, receiptWidth),
        center: false,
      ),
      ReceiptLine(
        leftRight('Grade', receipt.grade, receiptWidth),
        center: false,
      ),
      ReceiptLine(
        leftRight('Volume', formatVolume(receipt.volume), receiptWidth),
        center: false,
      ),
      ReceiptLine(
        leftRight('Unit Price', '${receipt.unitPrice}', receiptWidth),
        center: false,
      ),
      ReceiptLine(
        leftRight('Amount', '${receipt.amount}', receiptWidth),
        bold: true,
        center: false,
      ),
      const ReceiptLine('', center: false),
      ReceiptLine(
        leftRight('Vehicle No.', receipt.vehicleDisplay, receiptWidth),
        center: false,
      ),
      const ReceiptLine('', center: false),
      const ReceiptLine(
        'Terima kasih dan selamat jalan',
        center: true,
      ),
    ];
    return lines;
  }

  static List<ReceiptLine> _addressLines(String address) {
    final lines = <ReceiptLine>[];
    for (final raw in address.split('\n')) {
      final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
      if (line.trim().isEmpty) continue;
      lines.add(ReceiptLine(line, center: false));
    }
    return lines;
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}
