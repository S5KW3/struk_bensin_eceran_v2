import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/models/template_editor_state.dart';

void main() {
  TemplateEditorState newState(List<ReceiptElement> elements) {
    return TemplateEditorState(
      activeTemplateId: 7,
      template: ReceiptTemplate(elements: elements, paperWidth: 40),
    );
  }

  List<String> contents(TemplateEditorState state) => state
      .elements
      .map((element) => (element as TextElement).content)
      .toList();

  group('TemplateEditorState', () {
    test('memulai dengan salinan template dan metadata aktif', () {
      const original = ReceiptTemplate(
        elements: [TextElement('A')],
        paperWidth: 40,
      );

      final state = TemplateEditorState(
        activeTemplateId: 7,
        template: original,
      );

      expect(state.activeTemplateId, 7);
      expect(state.elementCount, 1);
      expect(state.elements.single, isA<TextElement>());
      expect(state.elements.single.content, 'A');
      expect(state.currentTemplate.paperWidth, 40);
    });

    test('menyimpan salinan sehingga template asal tidak berubah', () {
      const original = ReceiptTemplate(
        elements: [TextElement('A')],
        paperWidth: 40,
      );

      final state = TemplateEditorState(
        activeTemplateId: 7,
        template: original,
      );
      expect(state.addElement(TemplateElementType.text), isTrue);
      expect(state.updateElement(1, const TextElement('B')), isTrue);

      expect(original.elements, hasLength(1));
      expect(original.elements.single.content, 'A');
      expect(state.elementCount, 2);
      expect(contents(state), ['A', 'B']);
      expect(state.currentTemplate.paperWidth, 40);
    });

    test('addElement membuat elemen default untuk setiap tipe', () {
      for (final type in TemplateElementType.values) {
        final state = newState(const <ReceiptElement>[]);

        expect(state.addElement(type), isTrue);
        expect(state.elementCount, 1);
        final expectedType =
            type == TemplateElementType.row2 || type == TemplateElementType.row3
                ? 'row'
                : type == TemplateElementType.signatureLine
                                ? 'signature_line'
                                : type == TemplateElementType.storeLogo
                                ? 'store_logo'
                                : type.name;
        expect(state.elements.single.type, expectedType);
      }
    });

    test('addElement spacer dan qrcode memakai default yang aman', () {
          final spacer = newState(const <ReceiptElement>[]);
          expect(spacer.addElement(TemplateElementType.spacer), isTrue);
          expect((spacer.elements.single as SpacerElement).content, '1');

          final qrcode = newState(const <ReceiptElement>[]);
          expect(qrcode.addElement(TemplateElementType.qrcode), isTrue);
          expect((qrcode.elements.single as QrCodeElement).content, '');
        });

        test('addElement signature_line memakai default yang aman', () {
          final state = newState(const <ReceiptElement>[]);

          expect(state.addElement(TemplateElementType.signatureLine), isTrue);
          final element = state.elements.single;
          expect(element, isA<SignatureLineElement>());
          expect((element as SignatureLineElement).label, 'Tanda Tangan');
          expect(element.subtitle, isNull);
          expect(element.showOnlyWhenUnpaid, isFalse);
          expect(element.width, 24);
          expect(element.align, ReceiptAlign.left);
        });

    test('menambahkan elemen hingga 50 lalu menolak elemen ke-51', () {
      final state = newState(
        List<ReceiptElement>.generate(
          TemplateEditorState.maxElements,
          (_) => const TextElement('x'),
        ),
      );

      expect(state.isFull, isTrue);
      expect(state.canAddElement, isFalse);
      expect(state.addElement(TemplateElementType.text), isFalse);
      expect(state.elementCount, TemplateEditorState.maxElements);
    });

    test('setelah menghapus, elemen dapat ditambahkan lagi', () {
      final state = newState(
        List<ReceiptElement>.generate(
          TemplateEditorState.maxElements,
          (_) => const TextElement('x'),
        ),
      );

      expect(state.removeElement(TemplateEditorState.maxElements - 1), isTrue);
      expect(state.addElement(TemplateElementType.spacer), isTrue);
      expect(state.elementCount, TemplateEditorState.maxElements);
      expect(state.isFull, isTrue);
    });

    test('removeElement menghapus elemen dan mengizinkan template kosong', () {
      final state = newState(const [
        TextElement('A'),
        TextElement('B'),
      ]);

      expect(state.removeElement(0), isTrue);
      expect(state.elementCount, 1);
      expect(contents(state), ['B']);

      expect(state.removeElement(0), isTrue);
      expect(state.isEmpty, isTrue);
      expect(state.currentTemplate.elements, isEmpty);
      expect(state.removeElement(0), isFalse);
    });

    test('removeElement menolak indeks yang tidak valid', () {
      final state = newState(const [TextElement('A')]);

      expect(state.removeElement(-1), isFalse);
      expect(state.removeElement(1), isFalse);
      expect(state.elementCount, 1);
      expect(contents(state), ['A']);
    });

    test('moveUp dan moveDown menukar posisi', () {
      final state = newState(const [
        TextElement('A'),
        TextElement('B'),
        TextElement('C'),
      ]);

      expect(state.moveDown(0), isTrue);
      expect(contents(state), ['B', 'A', 'C']);

      expect(state.moveUp(2), isTrue);
      expect(contents(state), ['B', 'C', 'A']);

      expect(state.moveUp(0), isFalse);
      expect(state.moveDown(2), isFalse);
      expect(contents(state), ['B', 'C', 'A']);
    });

    test('moveUp dan moveDown menolak indeks yang tidak valid', () {
      final state = newState(const [
        TextElement('A'),
        TextElement('B'),
      ]);

      expect(state.moveUp(-1), isFalse);
      expect(state.moveDown(-1), isFalse);
      expect(state.moveUp(2), isFalse);
      expect(state.moveDown(2), isFalse);
      expect(contents(state), ['A', 'B']);
    });

    test('updateElement mengganti isi dan properti elemen', () {
      final state = newState(const [
        TextElement('A'),
        TextElement('B'),
      ]);
      const updated = TextElement(
        'A2',
        align: ReceiptAlign.center,
        bold: true,
        size: TextSize.big,
      );

      expect(state.updateElement(0, updated), isTrue);
      expect(state.elements[0].content, 'A2');
      expect(state.elements[0].align, ReceiptAlign.center);
      expect(state.elements[0].bold, isTrue);
      expect(state.elements[0].size, TextSize.big);
      expect(contents(state), ['A2', 'B']);
    });

    test('updateElement menolak indeks yang tidak valid', () {
      final state = newState(const [TextElement('A')]);

      expect(state.updateElement(-1, const TextElement('X')), isFalse);
      expect(state.updateElement(1, const TextElement('X')), isFalse);
      expect(contents(state), ['A']);
    });

    test('template kosong dapat ditambahkan elemen', () {
      final state = newState(const <ReceiptElement>[]);

      expect(state.isEmpty, isTrue);
      expect(state.canAddElement, isTrue);
      expect(state.addElement(TemplateElementType.text), isTrue);
      expect(state.elementCount, 1);
    });
  });
}