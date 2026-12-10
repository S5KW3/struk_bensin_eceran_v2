enum ReceiptAlign { left, center, right }

enum TextSize { normal, wide, big }

sealed class ReceiptElement {
  const ReceiptElement({
    required this.content,
    this.align = ReceiptAlign.left,
    this.bold = false,
    this.size = TextSize.normal,
  });

  final String content;
  final ReceiptAlign align;
  final bool bold;
  final TextSize size;

  String get type;

  Map<String, dynamic> toJson() => {
        'type': type,
        'content': content,
        'align': align.name,
        'bold': bold,
        'size': size.name,
      };

  factory ReceiptElement.fromJson(Map<String, dynamic> json) {
    final type = json['type'];
    if (type is! String) {
      throw FormatException('Elemen harus punya field type string.');
    }

    final content = json['content'];
    if (content is! String) {
      throw FormatException('Elemen $type harus punya field content string.');
    }

    final align = _parseAlign(json['align']);
    final bold = _parseBool(json['bold'], false);
    final size = _parseSize(json['size']);

    switch (type) {
      case 'text':
        return TextElement(content, align: align, bold: bold, size: size);
      case 'divider':
        return DividerElement(content, align: align, bold: bold, size: size);
      case 'spacer':
        final parsedLines =
            content.trim().isEmpty ? 1 : int.tryParse(content.trim());
        if (parsedLines == null) {
          throw FormatException('Elemen spacer harus berisi angka baris >= 0.');
        }
        if (parsedLines < 0) {
          throw FormatException('Elemen spacer harus berisi angka baris >= 0.');
        }
        return SpacerElement(content, align: align, bold: bold, size: size);
      case 'qrcode':
        if (content.trim().isEmpty) {
          throw FormatException('Elemen qrcode memerlukan content (payload).');
        }
        return QrCodeElement(content, align: align, bold: bold, size: size);
      case 'image':
        if (content.trim().isEmpty) {
          throw FormatException('Elemen image memerlukan content (path/asset).');
        }
        return ImageElement(content, align: align, bold: bold, size: size);
      case 'barcode':
        if (content.trim().isEmpty) {
          throw FormatException('Elemen barcode memerlukan content (payload).');
        }
        return BarcodeElement(content, align: align, bold: bold, size: size);
      default:
        throw FormatException('Tipe elemen tidak dikenal: $type');
    }
  }
}

class TextElement extends ReceiptElement {
  const TextElement(
    String content, {
    ReceiptAlign align = ReceiptAlign.left,
    bool bold = false,
    TextSize size = TextSize.normal,
  }) : super(content: content, align: align, bold: bold, size: size);

  @override
  String get type => 'text';
}

class DividerElement extends ReceiptElement {
  const DividerElement(
    String content, {
    ReceiptAlign align = ReceiptAlign.left,
    bool bold = false,
    TextSize size = TextSize.normal,
  }) : super(content: content, align: align, bold: bold, size: size);

  @override
  String get type => 'divider';
}

class SpacerElement extends ReceiptElement {
  const SpacerElement(
    String content, {
    ReceiptAlign align = ReceiptAlign.left,
    bool bold = false,
    TextSize size = TextSize.normal,
  }) : super(content: content, align: align, bold: bold, size: size);

  @override
  String get type => 'spacer';
}

class QrCodeElement extends ReceiptElement {
  const QrCodeElement(
    String content, {
    ReceiptAlign align = ReceiptAlign.left,
    bool bold = false,
    TextSize size = TextSize.normal,
  }) : super(content: content, align: align, bold: bold, size: size);

  @override
  String get type => 'qrcode';
}

class ImageElement extends ReceiptElement {
  const ImageElement(
    String content, {
    ReceiptAlign align = ReceiptAlign.left,
    bool bold = false,
    TextSize size = TextSize.normal,
  }) : super(content: content, align: align, bold: bold, size: size);

  @override
  String get type => 'image';
}

class BarcodeElement extends ReceiptElement {
  const BarcodeElement(
    String content, {
    ReceiptAlign align = ReceiptAlign.left,
    bool bold = false,
    TextSize size = TextSize.normal,
  }) : super(content: content, align: align, bold: bold, size: size);

  @override
  String get type => 'barcode';
}

class ReceiptTemplate {
  const ReceiptTemplate({
    required this.elements,
    this.paperWidth = 32,
  });

  final List<ReceiptElement> elements;
  final int paperWidth;

  factory ReceiptTemplate.fromJson(Map<String, dynamic> json) {
    final rawWidth = json['paperWidth'];
    final paperWidth = rawWidth is int ? rawWidth : 32;
    if (paperWidth <= 0 || paperWidth > 128) {
      throw FormatException('paperWidth harus berada pada rentang 1..128.');
    }

    final rawElements = json['elements'];
    if (rawElements is! List) {
      throw FormatException('Field elements harus berupa list.');
    }

    final elements = rawElements.map((raw) {
      if (raw is! Map<String, dynamic>) {
        throw FormatException('Setiap elemen harus berupa object JSON.');
      }
      return ReceiptElement.fromJson(raw);
    }).toList();

    return ReceiptTemplate(elements: elements, paperWidth: paperWidth);
  }

  Map<String, dynamic> toJson() => {
        'paperWidth': paperWidth,
        'elements': elements.map((element) => element.toJson()).toList(),
      };
}

ReceiptAlign _parseAlign(Object? value) {
  if (value == null) return ReceiptAlign.left;
  if (value is! String) {
    throw FormatException('Field align harus string: left/center/right.');
  }
  for (final align in ReceiptAlign.values) {
    if (align.name == value) return align;
  }
  throw FormatException('Nilai align tidak valid: $value');
}

bool _parseBool(Object? value, bool fallback) {
  if (value == null) return fallback;
  if (value is bool) return value;
  throw FormatException('Field harus berupa bool.');
}

TextSize _parseSize(Object? value) {
  if (value == null) return TextSize.normal;
  if (value is! String) {
    throw FormatException('Field size harus string: normal/wide/big.');
  }
  for (final size in TextSize.values) {
    if (size.name == value) return size;
  }
  throw FormatException('Nilai size tidak valid: $value');
}