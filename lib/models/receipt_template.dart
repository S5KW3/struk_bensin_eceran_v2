import 'multi_column.dart';

enum ReceiptAlign { left, center, right }

enum TextSize { normal, wide, big }

abstract class ReceiptElement {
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
        throw const FormatException('Elemen harus punya field type string.');
      }

      final align = _parseAlign(json['align']);
      final bold = _parseBool(json['bold'], false);
      final size = _parseSize(json['size']);

      switch (type) {
        case 'text':
          return TextElement(
            _requireContent(json, type),
            align: align,
            bold: bold,
            size: size,
          );
        case 'divider':
          return DividerElement(
            _requireContent(json, type),
            align: align,
            bold: bold,
            size: size,
          );
        case 'spacer':
          final content = _requireContent(json, type);
          final parsedLines =
              content.trim().isEmpty ? 1 : int.tryParse(content.trim());
          if (parsedLines == null) {
            throw const FormatException('Elemen spacer harus berisi angka baris >= 0.');
          }
          if (parsedLines < 0) {
            throw const FormatException('Elemen spacer harus berisi angka baris >= 0.');
          }
          return SpacerElement(content, align: align, bold: bold, size: size);
        case 'qrcode':
          final content = _requireContent(json, type);
          if (content.trim().isEmpty) {
            throw const FormatException('Elemen qrcode memerlukan content (payload).');
          }
          return QrCodeElement(content, align: align, bold: bold, size: size);
        case 'image':
                        return ImageElement.fromJson(json);
                      case 'store_logo':
                        return StoreLogoElement.fromJson(json);
                      case 'row':
                            case 'multiColumn':
                              return MultiColumnElement.fromJson(json);
                            case 'items_table':
                                              return ItemsTableElement.fromJson(json);
                                            case 'signature_line':
                                              return SignatureLineElement.fromJson(json);
                                            case 'barcode':
          final content = _requireContent(json, type);
          if (content.trim().isEmpty) {
            throw const FormatException('Elemen barcode memerlukan content (payload).');
          }
          return BarcodeElement(content, align: align, bold: bold, size: size);
        default:
          throw FormatException('Tipe elemen tidak dikenal: $type');
      }
    }

    static String _requireContent(Map<String, dynamic> json, String type) {
      final content = json['content'];
      if (content is! String) {
        throw FormatException('Elemen $type harus punya field content string.');
      }
      return content;
    }
  }

class TextElement extends ReceiptElement {
  const TextElement(
    String content, {
    super.align,
    super.bold,
    super.size,
  }) : super(content: content);

  @override
  String get type => 'text';
}

class DividerElement extends ReceiptElement {
  const DividerElement(
    String content, {
    super.align,
    super.bold,
    super.size,
  }) : super(content: content);

  @override
  String get type => 'divider';
}

class SpacerElement extends ReceiptElement {
  const SpacerElement(
    String content, {
    super.align,
    super.bold,
    super.size,
  }) : super(content: content);

  @override
  String get type => 'spacer';
}

class QrCodeElement extends ReceiptElement {
  const QrCodeElement(
    String content, {
    super.align,
    super.bold,
    super.size,
  }) : super(content: content);

  @override
  String get type => 'qrcode';
}

class ImageElement extends ReceiptElement {
  const ImageElement(
      String path, {
      this.width,
      super.align,
      super.bold,
      super.size,
    }) : super(content: path);

  /// Lebar target dalam piksel. Bila null, lebar sumber dipakai (dibatasi
  /// maksimum 384 px oleh renderer).
  final int? width;

  String get path => content;

  @override
  Map<String, dynamic> toJson() => {
        'type': type,
        'path': path,
        if (width != null) 'width': width,
        'align': align.name,
        'bold': bold,
        'size': size.name,
      };

  factory ImageElement.fromJson(Map<String, dynamic> json) {
    final rawPath = json['path'] ?? json['content'];
    if (rawPath is! String || rawPath.trim().isEmpty) {
      throw const FormatException(
        'Elemen image memerlukan path (lokasi file gambar).',
      );
    }

    final rawWidth = json['width'];
    if (rawWidth != null && (rawWidth is! int || rawWidth <= 0)) {
      throw const FormatException('Field width harus angka positif.');
    }

    return ImageElement(
      rawPath,
      width: rawWidth,
      align: _parseAlign(json['align']),
      bold: _parseBool(json['bold'], false),
      size: _parseSize(json['size']),
    );
  }

  @override
    String get type => 'image';
  }

  /// Logo toko yang dibaca dari preferensi (`storeLogoPath`), bukan dari path
  /// yang disimpan di template. Elemen ini dilewati bila logo belum ada.
  class StoreLogoElement extends ReceiptElement {
    const StoreLogoElement({
      this.width,
      super.align = ReceiptAlign.center,
      super.bold = false,
      super.size = TextSize.normal,
    }) : super(content: '');

    /// Lebar target dalam piksel. Bila null, renderer memakai lebar default.
    final int? width;

    @override
    Map<String, dynamic> toJson() => {
          'type': type,
          'content': content,
          if (width != null) 'width': width,
          'align': align.name,
          'bold': bold,
          'size': size.name,
        };

    factory StoreLogoElement.fromJson(Map<String, dynamic> json) {
      final rawWidth = json['width'];
      int? width;
      if (rawWidth != null) {
        if (rawWidth is int) {
          width = rawWidth;
        } else if (rawWidth is num &&
            rawWidth > 0 &&
            rawWidth == rawWidth.roundToDouble()) {
          width = rawWidth.toInt();
        } else {
          width = int.tryParse('$rawWidth');
        }
        if (width == null || width <= 0) {
          throw const FormatException('Field width harus angka positif.');
        }
      }

      return StoreLogoElement(
        width: width,
        align: _parseAlign(json['align']),
        bold: _parseBool(json['bold'], false),
        size: _parseSize(json['size']),
      );
    }

    @override
    String get type => 'store_logo';
  }

  class BarcodeElement extends ReceiptElement {
  const BarcodeElement(
    String content, {
    super.align,
    super.bold,
    super.size,
  }) : super(content: content);

  @override
  String get type => 'barcode';
}

/// Satu kolom pada elemen [ItemsTableElement].
///
/// [key] memilih field [ReceiptItem] yang ditampilkan; [label] adalah header
/// tampil (bila null/kosong, [key] dipakai). [weight] proporsi lebar kolom
/// normalisasi ke 12 unit lebar kertas.
class ItemsTableColumn {
  ItemsTableColumn({
    required this.key,
    this.label,
    this.align = ReceiptAlign.left,
    this.weight = 1,
    this.showUnit = false,
    this.format = 'raw',
  }) {
    if (key.trim().isEmpty) {
      throw const FormatException(
        'Kolom items_table memerlukan field key string tidak kosong.',
      );
    }
    if (weight <= 0) {
      throw const FormatException('Field weight harus angka lebih dari 0.');
    }
    if (format != 'raw' && format != 'currency') {
      throw const FormatException(
        'Field format harus "raw" atau "currency".',
      );
    }
  }

  final String key;
  final String? label;
  final ReceiptAlign align;
  final double weight;
  final bool showUnit;
  final String format;

  String get headerLabel =>
      (label == null || label!.trim().isEmpty) ? key : label!;

  Map<String, dynamic> toJson() => {
        'key': key,
        if (label != null) 'label': label,
        'align': align.name,
        'weight': weight,
        if (showUnit) 'showUnit': true,
        if (format != 'raw') 'format': format,
      };

  factory ItemsTableColumn.fromJson(Map<String, dynamic> json) {
    final rawKey = json['key'] ?? json['field'];
    if (rawKey is! String || rawKey.trim().isEmpty) {
      throw const FormatException(
        'Kolom items_table memerlukan field key string tidak kosong.',
      );
    }

    final rawLabel = json['label'];
    String? label;
    if (rawLabel != null) {
      if (rawLabel is! String) {
        throw const FormatException('Field label harus string.');
      }
      label = rawLabel;
    }

    final rawWeight = json['weight'] ?? 1;
    final weight = rawWeight is num
        ? rawWeight.toDouble()
        : double.tryParse('$rawWeight');
    if (weight == null || weight <= 0) {
      throw const FormatException('Field weight harus angka lebih dari 0.');
    }

    final rawFormat = json['format'] ?? 'raw';
    if (rawFormat is! String || (rawFormat != 'raw' && rawFormat != 'currency')) {
      throw const FormatException('Field format harus "raw" atau "currency".');
    }

    return ItemsTableColumn(
      key: rawKey.trim(),
      label: label,
      align: _parseAlign(json['align']),
      weight: weight,
      showUnit: _parseBool(json['showUnit'], false),
      format: rawFormat,
    );
  }
}

/// Elemen tabel item untuk struk.
///
/// Di-render menjadi satu baris per [ReceiptItem] (urut sesuai data yang
/// diberikan). Bila tidak ada item, parser memakai satu baris sintetis dari
/// field receipt lama agar transaksi versi lama tetap tercetak.
class ItemsTableElement extends ReceiptElement {
  ItemsTableElement({
    required this.columns,
    this.showHeader = true,
    this.dividerBefore = false,
    this.dividerAfter = false,
    this.showUnitPrice = false,
    super.align = ReceiptAlign.left,
    super.bold = false,
    super.size = TextSize.normal,
  }) : super(content: '') {
    if (columns.length < 2 || columns.length > 12) {
      throw const FormatException(
        'Elemen items_table mendukung 2 sampai 12 kolom.',
      );
    }
  }

  final List<ItemsTableColumn> columns;
  final bool showHeader;
  final bool dividerBefore;
  final bool dividerAfter;
  final bool showUnitPrice;

  @override
  String get type => 'items_table';

  @override
  Map<String, dynamic> toJson() => {
        'type': type,
        'content': content,
        'columns': columns.map((column) => column.toJson()).toList(),
        'showHeader': showHeader,
                'dividerBefore': dividerBefore,
                'dividerAfter': dividerAfter,
                if (showUnitPrice) 'showUnitPrice': true,
                'align': align.name,
        'bold': bold,
        'size': size.name,
      };

  factory ItemsTableElement.fromJson(Map<String, dynamic> json) {
    final rawColumns = json['columns'];
    if (rawColumns is! List) {
      throw const FormatException(
        'Elemen items_table memerlukan field columns array.',
      );
    }

    final columns = <ItemsTableColumn>[];
    for (final raw in rawColumns) {
      if (raw is! Map) {
        throw const FormatException('Setiap kolom items_table harus object.');
      }
      columns.add(
        ItemsTableColumn.fromJson(Map<String, dynamic>.from(raw)),
      );
    }
    if (columns.length < 2 || columns.length > 12) {
      throw const FormatException(
        'Elemen items_table mendukung 2 sampai 12 kolom.',
      );
    }

    return ItemsTableElement(
      columns: columns,
      showHeader: _parseBool(json['showHeader'], true),
      dividerBefore: _parseBool(
        json['dividerBefore'] ?? json['showDividerBefore'],
        false,
      ),
      dividerAfter: _parseBool(
              json['dividerAfter'] ?? json['showDividerAfter'],
              false,
            ),
            showUnitPrice: _parseBool(json['showUnitPrice'], false),
            align: _parseAlign(json['align']),
      bold: _parseBool(json['bold'], false),
      size: _parseSize(json['size']),
    );
  }
}

/// Elemen tanda tangan untuk struk utang/piutang.
///
/// Digambar sebagai baris kosong, garis underline, lalu label. Bila
/// [showOnlyWhenUnpaid] true dan transaksi berstatus `paid`, elemen ini
/// dilewati seluruhnya.
class SignatureLineElement extends ReceiptElement {
  SignatureLineElement(
      String label, {
      this.subtitle,
      this.showOnlyWhenUnpaid = false,
      this.width = 24,
      super.align = ReceiptAlign.left,
      super.bold = false,
      super.size = TextSize.normal,
    }) : super(content: label) {
    if (label.trim().isEmpty) {
      throw const FormatException(
        'Elemen signature_line memerlukan label tidak kosong.',
      );
    }
    if (width <= 0) {
      throw const FormatException('Field width harus angka lebih dari 0.');
    }
  }

  /// Tambahan informasi di bawah garis, mis. `Pelanggan`.
  final String? subtitle;

  /// Hanya tampil bila status pembayaran bukan `paid`.
  final bool showOnlyWhenUnpaid;

  /// Panjang garis tanda tangan dalam karakter.
  final int width;

  String get label => content;

  @override
  Map<String, dynamic> toJson() => {
        'type': type,
        'content': content,
        if (subtitle != null) 'subtitle': subtitle,
        'showOnlyWhenUnpaid': showOnlyWhenUnpaid,
        'width': width,
        'align': align.name,
        'bold': bold,
        'size': size.name,
      };

  factory SignatureLineElement.fromJson(Map<String, dynamic> json) {
    final label = ReceiptElement._requireContent(json, 'signature_line');
    if (label.trim().isEmpty) {
      throw const FormatException(
        'Elemen signature_line memerlukan label tidak kosong.',
      );
    }

    final rawSubtitle = json['subtitle'];
    String? subtitle;
    if (rawSubtitle != null) {
      if (rawSubtitle is! String) {
        throw const FormatException('Field subtitle harus string.');
      }
      subtitle = rawSubtitle;
    }

    final rawWidth = json['width'] ?? 24;
    final int? width;
    if (rawWidth is int) {
      width = rawWidth;
    } else if (rawWidth is num &&
        rawWidth > 0 &&
        rawWidth == rawWidth.roundToDouble()) {
      width = rawWidth.toInt();
    } else {
      width = int.tryParse('$rawWidth');
    }
    if (width == null || width <= 0) {
      throw const FormatException('Field width harus angka lebih dari 0.');
    }

    return SignatureLineElement(
      label,
      subtitle: subtitle,
      showOnlyWhenUnpaid: _parseBool(json['showOnlyWhenUnpaid'], false),
      width: width,
      align: _parseAlign(json['align']),
      bold: _parseBool(json['bold'], false),
      size: _parseSize(json['size']),
    );
  }

  @override
  String get type => 'signature_line';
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
      throw const FormatException('paperWidth harus berada pada rentang 1..128.');
    }

    final rawElements = json['elements'];
    if (rawElements is! List) {
      throw const FormatException('Field elements harus berupa list.');
    }

    final elements = rawElements.map((raw) {
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Setiap elemen harus berupa object JSON.');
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
    throw const FormatException('Field align harus string: left/center/right.');
  }
  for (final align in ReceiptAlign.values) {
    if (align.name == value) return align;
  }
  throw FormatException('Nilai align tidak valid: $value');
}

bool _parseBool(Object? value, bool fallback) {
  if (value == null) return fallback;
  if (value is bool) return value;
  throw const FormatException('Field harus berupa bool.');
}

TextSize _parseSize(Object? value) {
  if (value == null) return TextSize.normal;
  if (value is! String) {
    throw const FormatException('Field size harus string: normal/wide/big.');
  }
  for (final size in TextSize.values) {
    if (size.name == value) return size;
  }
  throw FormatException('Nilai size tidak valid: $value');
}