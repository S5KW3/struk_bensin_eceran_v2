import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/multi_column.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';
import 'package:struk_bensin_eceran/widgets/multi_column_editor_sheet.dart';
import 'package:struk_bensin_eceran/widgets/template_element_editor_sheet.dart';

Receipt _receipt({
  String paymentStatus = 'paid',
  String? customerName,
  int? amountPaid,
  int amountDue = 0,
  int cashReceived = 0,
}) {
  const total = 100000;
  return Receipt(
    receiptNo: '000100',
    storeName: 'Toko Test',
    storeAddress: 'Jl. Test 1',
    storePhone: '081234567890',
    createdAt: DateTime(2026, 12, 20, 10, 0),
    pumpNo: '01',
    grade: 'PERTALITE',
    volume: 2,
    unitPrice: 50000,
    amount: total,
    vehicleNo: 'B 1234 XY',
    customerName: customerName,
    paymentStatus: paymentStatus,
    amountPaid: amountPaid ?? (paymentStatus == 'paid' ? total : 0),
    amountDue: amountDue,
    cashReceived: cashReceived,
  );
}

void main() {
  group('paymentNote', () {
    test('paid menghasilkan paymentNote dan paymentNoteShort kosong', () {
      final data = receiptData(_receipt(customerName: 'Budi'));

      expect(data['paymentNote'], '');
      expect(data['paymentNoteShort'], '');
    });

    test('partial menghasilkan paymentNote dan paymentNoteShort lengkap', () {
      final data = receiptData(_receipt(
        paymentStatus: 'partial',
        customerName: 'Budi',
        amountPaid: 40000,
        amountDue: 60000,
      ));

      expect(data['paymentNote'], 'Pelanggan: Budi, Sisa: Rp 60.000');
      expect(data['paymentNoteShort'], 'Sisa: Rp 60.000');
    });

    test('unpaid menghasilkan paymentNote dan paymentNoteShort lengkap', () {
      final data = receiptData(_receipt(
        paymentStatus: 'unpaid',
        customerName: 'Anang',
        amountPaid: 0,
        amountDue: 100000,
      ));

      expect(data['paymentNote'], 'Pelanggan: Anang, Sisa: Rp 100.000');
      expect(data['paymentNoteShort'], 'Sisa: Rp 100.000');
    });

    test('customerName kosong menghilangkan bagian pelanggan', () {
      final data = receiptData(_receipt(
        paymentStatus: 'partial',
        customerName: null,
        amountPaid: 40000,
        amountDue: 60000,
      ));

      expect(data['paymentNote'], 'Sisa: Rp 60.000');
      expect(data['paymentNoteShort'], 'Sisa: Rp 60.000');
    });

    test('newline di customerName disanitasi menjadi spasi', () {
      final data = receiptData(_receipt(
        paymentStatus: 'partial',
        customerName: 'Budi\nRT 01',
        amountPaid: 40000,
        amountDue: 60000,
      ));

      expect(data['paymentNote'], 'Pelanggan: Budi RT 01, Sisa: Rp 60.000');
      expect(data['paymentNote'], isNot(contains('\n')));
    });
  });

  group('parser paymentNote', () {
    test('{{paymentNote}} muncul untuk partial dan tidak muncul untuk paid',
        () {
      const parser = TemplateParser();
      final partial = _receipt(
        paymentStatus: 'partial',
        customerName: 'Budi',
        amountPaid: 40000,
        amountDue: 60000,
      );
      final paid = _receipt(customerName: 'Budi');

      final partialOps = parser.parse(
        const ReceiptTemplate(elements: [TextElement('{{paymentNote}}')]),
        receiptData(partial),
      );
      expect((partialOps.single as TextOp).line.text,
          'Pelanggan: Budi, Sisa: Rp 60.000');

      final paidOps = parser.parse(
        const ReceiptTemplate(elements: [TextElement('{{paymentNote}}')]),
        receiptData(paid),
      );
      expect(paidOps, isEmpty);
    });

    test('{{paymentNote}} pada baris multi-kolom 2 dan 3 kolom', () {
      const parser = TemplateParser();
      final partial = _receipt(
        paymentStatus: 'partial',
        customerName: 'Budi',
        amountPaid: 40000,
        amountDue: 60000,
      );
      final paid = _receipt(customerName: 'Budi');

      for (final columnCount in const [2, 3]) {
        final template = ReceiptTemplate(
          elements: [
            MultiColumnElement(
              [
                for (var index = 0; index < columnCount; index++)
                  RowColumn(index == 0 ? '{{paymentNote}}' : ''),
              ],
            ),
          ],
        );

        final partialOps = parser.parse(template, receiptData(partial));
        final row = partialOps.single as RowOp;
        expect(row.columns.first.text, 'Pelanggan: Budi, Sisa: Rp 60.000');
        expect(row.columns.skip(1).every((column) => column.text.isEmpty),
            isTrue);

        final paidOps = parser.parse(template, receiptData(paid));
        expect(paidOps, isEmpty);
      }
    });
  });

  group('golden bytes paymentNote', () {
    Future<List<int>> render(
      String body,
      Map<String, String> data,
    ) async {
      final template = ReceiptTemplate(
        paperWidth: 32,
        elements: [TextElement(body)],
      );
      final ops = const TemplateParser().parse(template, data);
      return const ReceiptRenderer().render(ops, paperWidth: 32);
    }

    test('paid dengan paymentNote menghasilkan bytes sama tanpa note',
            () async {
          final data = receiptData(_receipt(customerName: 'Budi'));
          final withoutNote = await render('Total {{total|currency}}', data);
          final withNote = await render(
            'Total {{total|currency}}\n{{paymentNote}}',
            data,
          );

          expect(withNote, equals(withoutNote));
        });

        test('partial dengan paymentNote menghasilkan bytes berbeda',
            () async {
          final data = receiptData(_receipt(
            paymentStatus: 'partial',
            customerName: 'Budi',
            amountPaid: 40000,
            amountDue: 60000,
          ));
          final withoutNote = await render('Total {{total|currency}}', data);
          final withNote = await render(
            'Total {{total|currency}}\n{{paymentNote}}',
            data,
          );

          expect(withNote, isNot(equals(withoutNote)));
        });
  });

  group('PlaceholderPicker paymentNote', () {
    testWidgets('editor 1 kolom menampilkan chip dan menyisipkan paymentNote',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TemplateElementEditorSheet(
              element: const TextElement(''),
              onSaved: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final placeholder in const [
        '{{cashReceived|currency}}',
        '{{change|currency}}',
        '{{paymentNote}}',
        '{{paymentNoteShort}}',
      ]) {
        expect(
          find.widgetWithText(ActionChip, placeholder),
          findsOneWidget,
          reason: 'chip $placeholder hilang',
        );
      }

      await tester.ensureVisible(
              find.widgetWithText(ActionChip, '{{paymentNote}}'),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.widgetWithText(ActionChip, '{{paymentNote}}'),
            );
            await tester.pump();

      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.controller?.text, contains('{{paymentNote}}'));
    });

    for (final columnCount in const [2, 3]) {
      testWidgets('editor $columnCount kolom menyisipkan paymentNote per kolom',
          (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MultiColumnEditorSheet(
                columnCount: columnCount,
                onSaved: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (var column = 0; column < columnCount; column++) {
          await tester.ensureVisible(
            find.byKey(ValueKey('placeholder-picker-$column')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byKey(ValueKey('placeholder-picker-$column')),
              matching: find.widgetWithText(ActionChip, '{{paymentNote}}'),
            ),
          );
          await tester.pump();

          final text =
              tester.widget<TextField>(find.byType(TextField).at(column)).controller?.text ??
                  '';
          expect(text, contains('{{paymentNote}}'),
              reason: 'kolom ${column + 1} tidak menerima paymentNote');
        }
      });
    }
  });
}