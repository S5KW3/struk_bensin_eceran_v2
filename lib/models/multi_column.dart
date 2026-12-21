import 'receipt_template.dart';

/// Satu kolom pada baris multi-kolom.
class RowColumn {
  const RowColumn(
      this.text, {
      this.align = ReceiptAlign.left,
      this.weight = 1,
      this.bold = false,
    });

    final String text;
    final ReceiptAlign align;

    /// Proporsi lebar kolom; total lebar kolom selalu dinormalkan ke 12 unit.
    final double weight;

    /// Jika true, kolom dicetak bold saat ditampilkan.
    final bool bold;

    Map<String, dynamic> toJson() => {
          'text': text,
          'align': align.name,
          'weight': weight,
          'bold': bold,
        };

  factory RowColumn.fromJson(Map<String, dynamic> json) {
    final text = json['text'];
    if (text is! String) {
      throw const FormatException('Kolom baris memerlukan field text string.');
    }

    final rawWeight = json['weight'] ?? 1;
    final weight = rawWeight is num
        ? rawWeight.toDouble()
        : double.tryParse('$rawWeight');
    if (weight == null || weight <= 0) {
      throw const FormatException('Field weight harus angka lebih dari 0.');
    }

    return RowColumn(
          text,
          align: _parseAlign(json['align']),
          weight: weight,
          bold: _parseBool(json['bold'], false),
        );
  }
}

/// Elemen baris 2 atau 3 kolom.
///
/// JSON memakai tipe `"row"`; `"multiColumn"` juga diterima sebagai kompatibilitas.
class MultiColumnElement extends ReceiptElement {
  const MultiColumnElement(
    this.columns, {
    super.align = ReceiptAlign.left,
    super.bold = false,
    super.size = TextSize.normal,
  }) : super(content: '');

  final List<RowColumn> columns;

  @override
  String get type => 'row';

  @override
  Map<String, dynamic> toJson() => {
        'type': 'row',
        'columns': columns.map((column) => column.toJson()).toList(),
        'bold': bold,
        'size': size.name,
      };

  factory MultiColumnElement.fromJson(Map<String, dynamic> json) {
    final rawColumns = json['columns'];
    if (rawColumns is! List) {
      throw const FormatException('Elemen row memerlukan field columns array.');
    }

    final columns = <RowColumn>[];
    for (final raw in rawColumns) {
      if (raw is! Map) {
        throw const FormatException('Setiap kolom baris harus berupa object.');
      }
      columns.add(RowColumn.fromJson(Map<String, dynamic>.from(raw)));
    }

    if (columns.length != 2 && columns.length != 3) {
      throw const FormatException('Elemen row hanya mendukung 2 atau 3 kolom.');
    }

    return MultiColumnElement(
      columns,
      bold: _parseBool(json['bold'], false),
      size: _parseSize(json['size']),
    );
  }
}

/// Memetakan bobot kolom ke 12 unit lebar ESC/POS tanpa menyimpang dari total.
class MultiColumnLayout {
  static const int units = 12;

  static List<int> widthsFor(List<RowColumn> columns) {
      if (columns.length < 2 || columns.length > 12) {
        throw ArgumentError('Baris hanya mendukung 2 sampai 12 kolom.');
      }

    final totalWeight = columns
        .map((column) => column.weight)
        .fold(0.0, (sum, weight) => sum + weight);
    if (totalWeight <= 0) {
      throw ArgumentError('Total weight kolom harus lebih dari 0.');
    }

    // Setiap kolom dapat berupa spacer minimal 1 unit.
    final widths = List<int>.filled(columns.length, 1);
    var remaining = units - columns.length;

    final shares = columns
        .map((column) => column.weight * remaining / totalWeight)
        .map((value) => value.floor())
        .toList();
    remaining -= shares.fold(0, (sum, value) => sum + value);

    final order = List<int>.generate(columns.length, (index) => index)
      ..sort((a, b) {
        final fractionA = columns[a].weight * (units - columns.length) / totalWeight -
            shares[a];
        final fractionB = columns[b].weight * (units - columns.length) / totalWeight -
            shares[b];
        return fractionB.compareTo(fractionA);
      });

    for (var index = 0; index < remaining; index++) {
      shares[order[index % order.length]] += 1;
    }

    return [
      for (var index = 0; index < columns.length; index++)
        widths[index] + shares[index],
    ];
  }
}

ReceiptAlign _parseAlign(Object? value) => switch (value) {
      'center' => ReceiptAlign.center,
      'right' => ReceiptAlign.right,
      _ => ReceiptAlign.left,
    };

bool _parseBool(Object? value, bool fallback) =>
    value is bool ? value : fallback;

TextSize _parseSize(Object? value) => switch (value) {
      'wide' => TextSize.wide,
      'big' => TextSize.big,
      _ => TextSize.normal,
    };