import 'dart:io';

import '../models/multi_column.dart';
import '../models/receipt_item.dart';
import '../models/receipt_line.dart';
import '../utils/format.dart';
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

  List<ReceiptOp> parse(
        ReceiptTemplate template,
        Map<String, String> data, {
        List<ReceiptItem>? items,
        String? storeLogoPath,
      }) {
      if (template.paperWidth <= 0) {
        throw const FormatException('paperWidth harus positif.');
      }

      final effectiveItems = _sortItemsById(items ?? const <ReceiptItem>[]);
          final effectiveData =
              effectiveItems.isEmpty ? data : _dataWithItems(data, effectiveItems);

      final ops = <ReceiptOp>[];
      for (final element in template.elements) {
        switch (element) {
          case TextElement():
            ops.addAll(_parseText(element, effectiveData, template.paperWidth));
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
                            case StoreLogoElement():
                              final logoPath = storeLogoPath?.trim();
                              if (logoPath == null || logoPath.isEmpty) continue;
                              if (!File(logoPath).existsSync()) continue;
                              ops.add(ImageOp(
                                logoPath,
                                width: element.width,
                                align: element.align,
                              ));
                            case MultiColumnElement():
                    final columns = [
                      for (final column in element.columns)
                        RowColumn(
                                                  _resolvePlaceholders(column.text, effectiveData),
                                                  align: column.align,
                                                  weight: column.weight,
                                                  bold: column.bold,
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
                  case ItemsTableElement():
                                      ops.addAll(_parseItemsTable(
                                        element,
                                        effectiveItems,
                                        effectiveData,
                                        template.paperWidth,
                                      ));
                                    case SignatureLineElement():
                                      final paymentStatus = effectiveData['paymentStatus'];
                                      if (element.showOnlyWhenUnpaid && paymentStatus == 'paid') {
                                        continue;
                                      }
                                      final width = element.width.clamp(1, template.paperWidth);
                                      final underline = '-' * width;
                                      final subtitle = element.subtitle?.trim() ?? '';
                                      final label = subtitle.isEmpty
                                          ? element.label
                                          : '(${element.label} $subtitle)';
                                      final alignedUnderline = _align(
                                        underline,
                                        element.align,
                                        template.paperWidth,
                                      );
                                      final alignedLabel = _align(
                                        label,
                                        element.align,
                                        template.paperWidth,
                                      );
                                      ops.add(const SpacerOp(1));
                                      ops.add(TextOp(
                                        ReceiptLine(
                                          alignedUnderline,
                                          center: element.align == ReceiptAlign.center,
                                          bold: element.bold,
                                        ),
                                        element.size,
                                      ));
                                      ops.add(TextOp(
                                        ReceiptLine(
                                          alignedLabel,
                                          center: element.align == ReceiptAlign.center,
                                          bold: element.bold,
                                        ),
                                        element.size,
                                      ));
                                    case BarcodeElement():
            throw UnsupportedElementException(element.type);
        }
      }
      return ops;
    }

    List<ReceiptOp> _parseItemsTable(
      ItemsTableElement element,
      List<ReceiptItem> items,
      Map<String, String> data,
      int paperWidth,
    ) {
      final rows = items.isEmpty ? [_syntheticReceiptItem(data)] : items;
      final ops = <ReceiptOp>[];

      if (element.dividerBefore) {
        ops.add(TextOp(
          ReceiptLine('-' * paperWidth, bold: element.bold),
          element.size,
        ));
      }

      if (element.showHeader) {
              if (element.showUnitPrice) {
                final productColumn = _columnByKey(
                  element.columns,
                  'productName',
                  fallback: element.columns.first,
                );
                final subtotalColumn = _columnByKey(
                  element.columns,
                  'subtotal',
                  fallback: element.columns.last,
                );
                ops.add(RowOp(
                  [
                    RowColumn(
                      productColumn.headerLabel,
                      align: productColumn.align,
                      weight: productColumn.weight,
                    ),
                    RowColumn(
                      subtotalColumn.headerLabel,
                      align: subtotalColumn.align,
                      weight: subtotalColumn.weight,
                    ),
                  ],
                  bold: true,
                  size: element.size,
                ));
              } else {
                ops.add(RowOp(
                  [
                    for (final column in element.columns)
                                          RowColumn(
                                            column.headerLabel,
                                            align: column.align,
                                            weight: column.weight,
                                          ),
                  ],
                  bold: true,
                  size: element.size,
                ));
              }
            }

            for (final item in rows) {
              if (element.showUnitPrice) {
                final productColumn = _columnByKey(
                  element.columns,
                  'productName',
                  fallback: element.columns.first,
                );
                final subtotalColumn = _columnByKey(
                  element.columns,
                  'subtotal',
                  fallback: element.columns.last,
                );
                ops.add(RowOp(
                  [
                    RowColumn(
                      _resolveCell(
                        productColumn.key,
                        item,
                        data,
                        column: productColumn,
                      ),
                      align: productColumn.align,
                      weight: productColumn.weight,
                    ),
                    RowColumn(
                      _resolveCell(
                        subtotalColumn.key,
                        item,
                        data,
                        column: subtotalColumn,
                      ),
                      align: subtotalColumn.align,
                      weight: subtotalColumn.weight,
                    ),
                  ],
                  bold: element.bold,
                  size: element.size,
                ));
                final detail = '  ${_formatQuantity(item.quantity)} '
                    '${item.unit} × ${formatRupiah(item.unitPrice)}';
                for (final line in _wrapTwoLineDetail(detail, paperWidth)) {
                  ops.add(TextOp(ReceiptLine(line), element.size));
                }
              } else {
                ops.add(RowOp(
                  [
                    for (final column in element.columns)
                      RowColumn(
                        _resolveCell(column.key, item, data, column: column),
                        align: column.align,
                        weight: column.weight,
                      ),
                  ],
                  bold: element.bold,
                  size: element.size,
                ));
              }
            }

      if (element.dividerAfter) {
        ops.add(TextOp(
          ReceiptLine('-' * paperWidth, bold: element.bold),
          element.size,
        ));
      }

      return ops;
          }

          ItemsTableColumn _columnByKey(
            List<ItemsTableColumn> columns,
            String key, {
            required ItemsTableColumn fallback,
          }) {
            for (final column in columns) {
              if (column.key == key) return column;
            }
            return fallback;
          }

          List<String> _wrapTwoLineDetail(String text, int paperWidth) {
            const indent = '  ';
            final maxChars = paperWidth - indent.length;
            if (maxChars <= 0) return [indent + text];

            final lines = <String>[];
            var current = '';
            for (final word in text.split(' ')) {
              if (word.isEmpty) continue;
              if (current.isEmpty) {
                current = word;
              } else if (current.length + 1 + word.length <= maxChars) {
                current = '$current $word';
              } else {
                lines.add('$indent$current');
                current = word;
              }

              while (current.length > maxChars) {
                lines.add('$indent${current.substring(0, maxChars)}');
                current = current.substring(maxChars);
              }
            }
            if (current.isNotEmpty) lines.add('$indent$current');
                  return lines;
                }

                Map<String, String> _dataWithItems(
        Map<String, String> data,
        List<ReceiptItem> items,
      ) {
        if (items.isEmpty) return data;

        final first = items.first;
        final total = items.fold<int>(0, (sum, item) => sum + item.subtotal);
        return <String, String>{
          ...data,
          'grade': first.productName,
          'volume': _formatQuantity(first.quantity),
          'unitPrice': '${first.unitPrice}',
          'amount': '${first.subtotal}',
          'total': '$total',
        };
      }

      List<ReceiptItem> _sortItemsById(List<ReceiptItem> items) {
        if (items.length < 2 || items.any((item) => item.id == null)) return items;
        final sorted = [...items]..sort((a, b) => a.id!.compareTo(b.id!));
        return List<ReceiptItem>.unmodifiable(sorted);
      }

    ReceiptItem _syntheticReceiptItem(Map<String, String> data) {
      return ReceiptItem(
        receiptId: 0,
        productName: data['grade'] ?? '',
        unit: 'L',
        quantity: _parseDecimal(data['volume']) ?? 0,
        unitPrice: _parseMoney(data['unitPrice']) ?? 0,
        subtotal: _parseMoney(data['amount']) ?? 0,
      );
    }

    String _resolveCell(
          String key,
          ReceiptItem item,
          Map<String, String> data, {
          ItemsTableColumn? column,
        }) {
          final effectiveFormat = column?.format ?? 'raw';
          final effectiveShowUnit = column?.showUnit ?? false;

          switch (key.trim()) {
            case 'productName':
            case 'product_name':
            case 'name':
              return item.productName;
            case 'quantity':
            case 'qty':
            case 'volume':
              final value = _formatQuantity(item.quantity);
              return effectiveShowUnit ? '$value ${item.unit}' : value;
            case 'quantityUnit':
            case 'quantity_unit':
              return '${_formatQuantity(item.quantity)} ${item.unit}';
            case 'unit':
            case 'satuan':
              return item.unit;
            case 'unitPrice':
            case 'unit_price':
            case 'price':
              return '${item.unitPrice}';
            case 'unitPriceCurrency':
            case 'unit_price_currency':
              return formatRupiah(item.unitPrice);
            case 'subtotal':
            case 'amount':
              return effectiveFormat == 'currency'
                  ? formatRupiah(item.subtotal)
                  : '${item.subtotal}';
            case 'subtotalCurrency':
            case 'subtotal_currency':
            case 'amountCurrency':
              return formatRupiah(item.subtotal);
            case 'total':
              return data['total'] ?? '${item.subtotal}';
            default:
              return data[key] ?? '';
          }
        }

    String _formatQuantity(double value) =>
        value.toStringAsFixed(2).replaceAll('.', ',');

    double? _parseDecimal(String? raw) {
      final cleaned = (raw ?? '').trim().replaceAll(',', '.');
      return double.tryParse(cleaned);
    }

    int? _parseMoney(String? raw) {
      final cleaned = (raw ?? '')
          .replaceAll('Rp', '')
          .replaceAll('.', '')
          .replaceAll(',', '')
          .trim();
      return int.tryParse(cleaned);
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