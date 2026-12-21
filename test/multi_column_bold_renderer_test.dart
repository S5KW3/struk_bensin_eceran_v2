import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/multi_column.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

const _boldOn = [0x1B, 0x21, 0x01];
const _boldOff = [0x1B, 0x21, 0x00];

int _countSequence(List<int> bytes, List<int> sequence) {
  var count = 0;
  for (var index = 0; index <= bytes.length - sequence.length; index++) {
    var matched = true;
    for (var offset = 0; offset < sequence.length; offset++) {
      if (bytes[index + offset] != sequence[offset]) {
        matched = false;
        break;
      }
    }
    if (matched) count++;
  }
  return count;
}

int? _indexOf(List<int> bytes, List<int> sequence) {
  for (var index = 0; index <= bytes.length - sequence.length; index++) {
    var matched = true;
    for (var offset = 0; offset < sequence.length; offset++) {
      if (bytes[index + offset] != sequence[offset]) {
        matched = false;
        break;
      }
    }
    if (matched) return index;
  }
  return null;
}

Future<List<int>> _expectedRow(List<PosColumn> columns) async {
  final profile = await CapabilityProfile.load(name: 'default');
  final generator = Generator(PaperSize.mm58, profile);
  return <int>[...generator.row(columns), ...generator.cut()];
}

Future<List<int>> _renderRow(List<RowColumn> columns) {
  return const ReceiptRenderer().render(
    [RowOp(columns)],
    paperWidth: 32,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('renderer hanya menerapkan bold pada kolom yang dipilih', () async {
    final normal = await _renderRow([
      const RowColumn('Busa'),
      const RowColumn('10.000', align: ReceiptAlign.right),
    ]);
    final firstBold = await _renderRow([
      const RowColumn('Busa', bold: true),
      const RowColumn('10.000', align: ReceiptAlign.right),
    ]);
    final secondBold = await _renderRow([
      const RowColumn('Busa'),
      const RowColumn('10.000', bold: true, align: ReceiptAlign.right),
    ]);

    expect(
      normal,
      await _expectedRow([
        PosColumn(
          text: 'Busa',
          width: 6,
          styles: const PosStyles(align: PosAlign.left),
        ),
        PosColumn(
          text: '10.000',
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]),
    );
    expect(
      firstBold,
      await _expectedRow([
        PosColumn(
          text: 'Busa',
          width: 6,
          styles: const PosStyles(align: PosAlign.left, bold: true),
        ),
        PosColumn(
          text: '10.000',
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]),
    );
    expect(
      secondBold,
      await _expectedRow([
        PosColumn(
          text: 'Busa',
          width: 6,
          styles: const PosStyles(align: PosAlign.left),
        ),
        PosColumn(
          text: '10.000',
          width: 6,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]),
    );

    expect(normal, isNot(equals(firstBold)));
    expect(normal, isNot(equals(secondBold)));
    expect(firstBold, isNot(equals(secondBold)));

    expect(_countSequence(normal, _boldOn), 0);
    expect(_countSequence(firstBold, _boldOn), 1);
    expect(_countSequence(secondBold, _boldOn), 1);
    expect(_countSequence(firstBold, _boldOff), 1);
    expect(_countSequence(secondBold, _boldOff), 1);

    final firstBoldOn = _indexOf(firstBold, _boldOn);
    final busa = firstBold.indexOf('Busa'.codeUnitAt(0));
    expect(firstBoldOn, isNotNull);
    expect(firstBoldOn, lessThan(busa));

    final secondBoldOn = _indexOf(secondBold, _boldOn);
    final secondBusa = secondBold.indexOf('Busa'.codeUnitAt(0));
    final secondAmount = secondBold.indexOf('10.000'.codeUnitAt(0));
    expect(secondBoldOn, isNotNull);
    expect(secondBusa, lessThan(secondBoldOn!));
    expect(secondBoldOn, lessThan(secondAmount));
  });

  test('parser dan renderer mempertahankan bold per kolom', () async {
    const template = ReceiptTemplate(
      elements: [
        MultiColumnElement([
          RowColumn('Busa', bold: true),
          RowColumn('10.000', align: ReceiptAlign.right),
        ]),
      ],
    );

    final ops = const TemplateParser().parse(template, {});
    final row = ops.single as RowOp;
    expect(row.columns[0].bold, isTrue);
    expect(row.columns[1].bold, isFalse);

    final bytes = await const ReceiptRenderer().render(ops, paperWidth: 32);
    expect(_countSequence(bytes, _boldOn), 1);
  });
}