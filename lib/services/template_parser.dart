import '../models/multi_column.dart';
import '../models/receipt_line.dart';
import '../utils/placeholder_formatter.dart';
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

class ImageOp extends ReceiptOp {
  const ImageOp(
    this.path, {
    this.width,
    this.align = ReceiptAlign.left,
  });

  final String path;
  final int? width;
  final ReceiptAlign align;
}

class RowOp extends ReceiptOp {
  const RowOp(
    this.columns, {
    this.bold = false,
    this.size = TextSize.normal,
  });

  final List<RowColumn> columns;
  final bool bold;
  final TextSize size;
}

class TemplateParser {
  const TemplateParser();

  static final RegExp _placeholderPattern =
      RegExp(r'\{\{([^{}]+?)(?:\|([^{}]+))?\}\}');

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
                  ops.add(ImageOp(
                    element.path,
                    width: element.width,
                    align: element.align,
                  ));
                case MultiColumnElement():
                  final columns = [
                    for (final column in element.columns)
                      RowColumn(
                        _resolvePlaceholders(column.text, data),
                        align: column.align,
                        weight: column.weight,
                      ),
                  ];
                  if (columns.every((column) => column.text.trim().isEmpty)) {
                    continue;
                  }
                  ops.add(RowOp(
                    columns,
                    bold: element.bold,
                    size: element.size,
                  ));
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
    final ops = <TextOp>[];

    for (final raw in element.content.split('\n')) {
      final rawLine = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
      if (rawLine.trim().isEmpty) continue;

      final placeholders = _placeholderPattern.allMatches(rawLine).toList();
      if (placeholders.isEmpty) {
        final line = _resolvePlaceholders(rawLine, data);
        if (line.trim().isEmpty) continue;
        _addTextOp(ops, line, element, paperWidth);
        continue;
      }

      final allPlaceholdersEmpty = placeholders.every((match) {
        final key = match.group(1)?.trim() ?? '';
        if (key.isEmpty) return false;
        final value = data[key];
        return value != null && value.trim().isEmpty;
      });
      if (allPlaceholdersEmpty) continue;

      final resolved = _resolvePlaceholders(rawLine, data);
      for (final expanded in resolved.split('\n')) {
        final line = expanded.endsWith('\r')
            ? expanded.substring(0, expanded.length - 1)
            : expanded;
        if (line.trim().isEmpty) continue;
        _addTextOp(ops, line, element, paperWidth);
      }
    }
    return ops;
  }

  void _addTextOp(
    List<TextOp> ops,
    String line,
    TextElement element,
    int paperWidth,
  ) {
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
      _placeholderPattern,
      (match) {
        final key = match.group(1)?.trim() ?? '';
        if (key.isEmpty) return match.group(0)!;
        final value = PlaceholderFormatter.resolve(
          key: key,
          format: match.group(2),
          data: data,
        );
        return value ?? match.group(0)!;
      },
    );
  }
}