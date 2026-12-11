import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import '../models/receipt_line.dart';
import '../models/receipt_template.dart';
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
        case SpacerOp(:final lines):
          for (var i = 0; i < lines; i++) {
            bytes.addAll(generator.text(''));
          }
      }
    }

    bytes.addAll(generator.cut());
    return bytes;
  }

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

    final parts = line.text.length <= paperWidth
        ? <String>[line.text]
        : wrapReceiptLine(line.text, maxChars: paperWidth);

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