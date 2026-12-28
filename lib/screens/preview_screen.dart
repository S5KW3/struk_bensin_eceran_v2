import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../models/multi_column.dart';
import '../models/receipt.dart';
import '../models/receipt_item.dart';
import '../models/receipt_line.dart';
import '../models/receipt_template.dart';
import '../services/default_receipt_template.dart';
import '../services/template_parser.dart';
import '../utils/format.dart';

/// Pratinjau template aktif dengan data receipt contoh.
///
/// QR tidak bisa dirender sebagai gambar di Column monospace, sehingga
/// menampilkan placeholder teks `[QR: <payload>]`.
class PreviewScreen extends StatelessWidget {
  const PreviewScreen({
        super.key,
        required this.template,
        this.receipt,
        this.items,
        this.storeLogoPath,
      });

      final ReceiptTemplate template;
      final Receipt? receipt;
      final List<ReceiptItem>? items;
      final String? storeLogoPath;

  static final Receipt _exampleReceipt = Receipt(
    receiptNo: '020123',
    storeName: 'SPBU CONTOH',
    storeAddress: 'Jl. Contoh No. 1\nBandung',
    storePhone: '081300005000',
    createdAt: DateTime(2026, 12, 10, 9, 30),
    pumpNo: '01',
    grade: 'PERTALITE',
    volume: 1.54,
    unitPrice: 13000,
    amount: 20000,
    vehicleNo: 'B 1234 XY',
  );

  @override
  Widget build(BuildContext context) {
      final effectiveReceipt = receipt ?? _exampleReceipt;
      final data = receiptData(effectiveReceipt);
      final ops = const TemplateParser().parse(
              template,
              data,
              items: items,
              storeLogoPath: storeLogoPath,
            );

      return Scaffold(
        appBar: AppBar(title: const Text('Preview Template')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              receipt == null
                  ? 'Preview dengan data contoh (telepon terisi). QR ditampilkan sebagai placeholder.'
                  : 'Pratinjau struk gabungan dari keranjang. QR ditampilkan sebagai placeholder.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (ops.isEmpty)
                      const Text('Template kosong')
                    else
                      ..._opsToWidgets(ops),
                    if (receipt != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Total keranjang: ${formatRupiah(receipt!.amount)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

  List<Widget> _opsToWidgets(List<ReceiptOp> ops) {
    final widgets = <Widget>[];
    for (final op in ops) {
      switch (op) {
        case TextOp(:final line, :final size):
          widgets.add(_PreviewLine(line, size));
        case RowOp(:final columns, :final bold, :final size):
          widgets.add(_PreviewRow(columns, bold: bold, size: size));
        case SpacerOp(:final lines):
          widgets.add(SizedBox(height: 20.0 * lines));
        case QrOp(:final payload):
                  widgets.add(
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        border: Border.all(),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '[QR: $payload]',
                        style: _monospace,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                case ImageOp(:final path, :final width, :final align):
                  const maxWidth = 32 * 8;
                  final imageWidth = (width?.toDouble() ?? maxWidth)
                      .clamp(0, maxWidth.toDouble())
                      .toDouble();
                  final alignment = switch (align) {
                    ReceiptAlign.left => Alignment.centerLeft,
                    ReceiptAlign.center => Alignment.center,
                    ReceiptAlign.right => Alignment.centerRight,
                  };
                  widgets.add(
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Align(
                        alignment: alignment,
                        child: SizedBox(
                          width: imageWidth,
                          child: Image.file(
                            File(path),
                            width: imageWidth,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                border: Border.all(),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '[Gambar tidak dapat dimuat: ${p.basename(path)}]',
                                style: _monospace,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
      }
    }
    return widgets;
  }

  static const TextStyle _monospace = TextStyle(
    fontFamily: 'monospace',
    fontSize: 12,
    height: 1.3,
  );

  static TextStyle _textStyle(ReceiptLine line, TextSize size) {
    final double fontSize = switch (size) {
      TextSize.normal => 12,
      TextSize.wide => 18,
      TextSize.big => 24,
    };
    return _monospace.copyWith(
      fontSize: fontSize,
      fontWeight: line.bold ? FontWeight.bold : FontWeight.normal,
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow(
    this.columns, {
    this.bold = false,
    this.size = TextSize.normal,
  });

  final List<RowColumn> columns;
  final bool bold;
  final TextSize size;

  @override
  Widget build(BuildContext context) {
    final widths = MultiColumnLayout.widthsFor(columns);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < columns.length; index++)
            Expanded(
              flex: widths[index],
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: index == 0 ? 0 : 4),
                child: Align(
                  alignment: switch (columns[index].align) {
                    ReceiptAlign.left => Alignment.centerLeft,
                    ReceiptAlign.center => Alignment.center,
                    ReceiptAlign.right => Alignment.centerRight,
                  },
                  child: Text(
                    columns[index].text,
                    style: PreviewScreen._textStyle(
                      ReceiptLine(
                                              columns[index].text,
                                              bold: columns[index].bold || bold,
                                              center: columns[index].align == ReceiptAlign.center,
                                            ),
                      size,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: switch (columns[index].align) {
                      ReceiptAlign.left => TextAlign.left,
                      ReceiptAlign.center => TextAlign.center,
                      ReceiptAlign.right => TextAlign.right,
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine(this.line, this.size);

  final ReceiptLine line;
  final TextSize size;

  @override
  Widget build(BuildContext context) {
    final padded = _pad(line.text, 32, line.center);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: SizedBox(
        width: 32 * 8,
        child: Text(
          padded,
          style: PreviewScreen._textStyle(line, size),
          textAlign: line.center ? TextAlign.center : TextAlign.left,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  static String _pad(String text, int width, bool center) {
    if (text.length >= width) return text;
    if (center) {
      final left = (width - text.length) ~/ 2;
      return text.padLeft(left).padRight(width - left);
    }
    return text.padRight(width);
  }
}