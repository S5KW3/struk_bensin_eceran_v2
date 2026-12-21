import 'dart:io';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;

import '../models/multi_column.dart';
import '../models/receipt_line.dart';
import '../models/receipt_template.dart';
import '../utils/print_sanitizer.dart';
import 'template_parser.dart';

class ReceiptRenderer {
  const ReceiptRenderer();

  Future<List<int>> render(
    List<ReceiptOp> ops, {
    int paperWidth = receiptWidth,
  }) async {
    final profile = await CapabilityProfile.load(name: 'default');
    final generator = Generator(PaperSize.mm58, profile);
    final bytes = <int>[];

    for (final op in ops) {
      switch (op) {
        case TextOp(:final line, :final size):
          bytes.addAll(_renderText(generator, line, size, paperWidth));
        case QrOp(:final payload):
                  bytes.addAll(generator.qrcode(payload));
                case ImageOp(:final path, :final width, :final align):
                          bytes.addAll(await _renderImage(generator, path, width, align));
                        case RowOp(:final columns):
                          bytes.addAll(_renderRow(generator, columns));
                        case SpacerOp(:final lines):
          for (var i = 0; i < lines; i++) {
            bytes.addAll(generator.text(''));
          }
      }
    }

    bytes.addAll(generator.cut());
    return bytes;
  }

  static int targetImageWidth(int? requested, int sourceWidth) =>
      (requested ?? sourceWidth).clamp(1, 384);

  static List<int> _renderRow(
    Generator generator,
    List<RowColumn> columns, {
    bool bold = false,
    TextSize size = TextSize.normal,
  }) {
    final widths = MultiColumnLayout.widthsFor(columns);
    final base = PosStyles(
      align: PosAlign.left,
      bold: bold,
    );
    final styles = size == TextSize.normal
        ? base
        : base.copyWith(height: _height(size), width: _width(size));
    final posColumns = [
      for (var index = 0; index < columns.length; index++)
        PosColumn(
                          text: sanitizePrintText(columns[index].text),
                          width: widths[index],
                          styles: styles.copyWith(
                            align: _posAlign(columns[index].align),
                            bold: columns[index].bold || bold,
                          ),
                        ),
    ];
    return generator.row(posColumns);
  }

  static Future<List<int>> _renderImage(
    Generator generator,
    String path,
    int? width,
    ReceiptAlign align,
  ) async {
    final file = File(path);
    if (!await file.exists()) {
      throw FormatException('File gambar tidak ditemukan: $path');
    }

    final decoded = img.decodeImage(await file.readAsBytes());
    if (decoded == null) {
      throw FormatException('Gambar tidak valid: $path');
    }

    final target = targetImageWidth(width, decoded.width);
    final resized = target == decoded.width
        ? decoded
        : img.copyResize(decoded, width: target);
    final monochrome = img.grayscale(resized);

    return generator.image(monochrome, align: _posAlign(align));
  }

  static PosAlign _posAlign(ReceiptAlign align) => switch (align) {
        ReceiptAlign.left => PosAlign.left,
        ReceiptAlign.center => PosAlign.center,
        ReceiptAlign.right => PosAlign.right,
      };

  static List<int> _renderText(
    Generator generator,
    ReceiptLine line,
    TextSize size,
    int paperWidth,
  ) {
    final base = PosStyles(
      align: line.center ? PosAlign.center : PosAlign.left,
      bold: line.bold,
    );
    final styles = size == TextSize.normal
        ? base
        : base.copyWith(height: _height(size), width: _width(size));

    final text = sanitizePrintText(line.text);
        final parts = text.length <= paperWidth
            ? <String>[text]
            : wrapReceiptLine(text, maxChars: paperWidth);

    final bytes = <int>[];
    for (final part in parts) {
      bytes.addAll(generator.text(part, styles: styles));
    }
    return bytes;
  }

  static PosTextSize _height(TextSize size) =>
      size == TextSize.big ? PosTextSize.size2 : PosTextSize.size1;

  static PosTextSize _width(TextSize size) => switch (size) {
        TextSize.normal => PosTextSize.size1,
        TextSize.wide => PosTextSize.size2,
        TextSize.big => PosTextSize.size2,
      };
}