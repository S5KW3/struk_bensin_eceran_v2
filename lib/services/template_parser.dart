import '../models/receipt_line.dart';
import '../models/receipt_template.dart';

class UnsupportedElementException implements Exception {
  const UnsupportedElementException(this.type);

  final String type;

  @override
  String toString() => 'UnsupportedElementException: tipe "$type" belum didukung oleh parser ini.';
}

sealed class ReceiptOp {
  const ReceiptOp();
}

class TextOp extends ReceiptOp {
  const TextOp(this.line, this.size);

  final ReceiptLine line;
  final TextSize size;
}

class QrOp extends ReceiptOp {
  const QrOp(this.payload);

  final String payload;
}

class SpacerOp extends ReceiptOp {
  const SpacerOp(this.lines);

  final int lines;
}

class TemplateParser {
  const TemplateParser();

  List<ReceiptOp> parse(ReceiptTemplate template, Map<String, String> data) {
    if (template.paperWidth <= 0) {
      throw const FormatException('paperWidth harus positif.');
    }

    final ops = <ReceiptOp>[];
    for (final element in template.elements) {
      switch (element) {
        case TextElement():
          ops.addAll(_parseText(element, data, template.paperWidth));
        case DividerElement():
          ops.add(_parseDivider(element, template.paperWidth));
        case SpacerElement():
          ops.add(_parseSpacer(element));
        case QrCodeElement():
          if (element.content.trim().isEmpty) {
            throw const FormatException('QR code tidak boleh kosong.');
          }
          ops.add(QrOp(element.content));
        case ImageElement():
        case BarcodeElement():
          throw UnsupportedElementException(element.type);
      }
    }
    return ops;
  }

  List<TextOp> _parseText(
    TextElement element,
    Map<String, String> data,
    int paperWidth,
  ) {
    final resolved = _resolvePlaceholders(element.content, data);
    final lines = resolved.split('\n');
    final ops = <TextOp>[];

    for (final raw in lines) {
      final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
      if (line.trim().isEmpty) continue;

      final aligned = _align(line, element.align, paperWidth);
      ops.add(
        TextOp(
          ReceiptLine(
            aligned,
            center: element.align == ReceiptAlign.center,
            bold: element.bold,
          ),
          element.size,
        ),
      );
    }
    return ops;
  }

  TextOp _parseDivider(
    DividerElement element,
    int paperWidth,
  ) {
    final content = element.content.isEmpty ? '-' * paperWidth : element.content;
    final aligned = _align(content, element.align, paperWidth);
    return TextOp(
      ReceiptLine(
        aligned,
        center: element.align == ReceiptAlign.center,
        bold: element.bold,
      ),
      element.size,
    );
  }

  SpacerOp _parseSpacer(SpacerElement element) {
    final parsed = int.tryParse(element.content.trim());
    if (parsed == null || parsed < 0) {
      throw const FormatException('Elemen spacer harus berisi angka baris >= 0.');
    }
    return SpacerOp(parsed);
  }

  String _align(String text, ReceiptAlign align, int width) {
    if (align == ReceiptAlign.left || text.length >= width) return text;
    if (align == ReceiptAlign.center) return text;
    return ' ' * (width - text.length) + text;
  }

  String _resolvePlaceholders(
    String template,
    Map<String, String> data,
  ) {
    return template.replaceAllMapped(
      RegExp(r'\{\{([^{}]+)\}\}'),
      (match) {
        final key = match.group(1)?.trim() ?? '';
        final value = data[key];
        return value ?? match.group(0)!;
      },
    );
  }
}