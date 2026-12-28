import '../models/multi_column.dart';
import '../models/receipt_template.dart';

/// Logika editor template struk tanpa dependency UI.
///
/// State menyimpan salinan elemen dan metadata template aktif. Simpan tetap
/// melalui `updateTemplate` di `ReceiptTemplateRepository`; kelas ini tidak
/// mengakses database.
class TemplateEditorState {
  TemplateEditorState({
    required int activeTemplateId,
    required ReceiptTemplate template,
  })  : _activeTemplateId = activeTemplateId,
        _paperWidth = template.paperWidth,
        _elements = List<ReceiptElement>.of(template.elements);

  /// Batas maksimum elemen yang boleh ada di editor.
  static const int maxElements = 50;

  final int _activeTemplateId;
  final int _paperWidth;
  final List<ReceiptElement> _elements;

  int get activeTemplateId => _activeTemplateId;

  int get elementCount => _elements.length;

  bool get isEmpty => _elements.isEmpty;

  bool get isFull => _elements.length >= maxElements;

  bool get canAddElement => !isFull;

  /// Salinan elemen saat ini untuk UI.
  List<ReceiptElement> get elements => List<ReceiptElement>.unmodifiable(_elements);

  /// Template yang siap disimpan, memakai lebar kertas aktif.
  ReceiptTemplate get currentTemplate => ReceiptTemplate(
        elements: List<ReceiptElement>.unmodifiable(_elements),
        paperWidth: _paperWidth,
      );

  /// Menambahkan elemen default untuk [type].
  ///
  /// Mengembalikan `false` bila [maxElements] sudah tercapai.
  bool addElement(TemplateElementType type) {
    if (isFull) return false;
    _elements.add(_defaultElement(type));
    return true;
  }

  /// Menghapus elemen di [index].
  ///
  /// Mengembalikan `false` bila [index] tidak valid. Mengizinkan template
  /// menjadi kosong.
  bool removeElement(int index) {
    if (!_isValidIndex(index)) return false;
    _elements.removeAt(index);
    return true;
  }

  /// Memindahkan elemen [index] satu posisi ke atas.
  ///
  /// Mengembalikan `false` bila [index] tidak valid atau elemen sudah di
  /// posisi pertama.
  bool moveUp(int index) {
    if (!_isValidIndex(index) || index == 0) return false;
    final previous = index - 1;
    final temp = _elements[index];
    _elements[index] = _elements[previous];
    _elements[previous] = temp;
    return true;
  }

  /// Memindahkan elemen [index] satu posisi ke bawah.
  ///
  /// Mengembalikan `false` bila [index] tidak valid atau elemen sudah di
  /// posisi terakhir.
  bool moveDown(int index) {
    if (!_isValidIndex(index) || index == _elements.length - 1) return false;
    final next = index + 1;
    final temp = _elements[index];
    _elements[index] = _elements[next];
    _elements[next] = temp;
    return true;
  }

  /// Mengganti elemen di [index] dengan [element].
  ///
  /// Mengembalikan `false` bila [index] tidak valid.
  bool updateElement(int index, ReceiptElement element) {
    if (!_isValidIndex(index)) return false;
    _elements[index] = element;
    return true;
  }

  bool _isValidIndex(int index) => index >= 0 && index < _elements.length;

  ReceiptElement _defaultElement(TemplateElementType type) {
      switch (type) {
        case TemplateElementType.text:
          return const TextElement('');
        case TemplateElementType.divider:
          return const DividerElement('');
        case TemplateElementType.spacer:
          return const SpacerElement('1');
        case TemplateElementType.qrcode:
          return const QrCodeElement('');
        case TemplateElementType.image:
                          return const ImageElement('');
                        case TemplateElementType.storeLogo:
                          return const StoreLogoElement();
                case TemplateElementType.signatureLine:
                          return SignatureLineElement('Tanda Tangan');
                case TemplateElementType.row2:
          return const MultiColumnElement([
            RowColumn(''),
            RowColumn(''),
          ]);
        case TemplateElementType.row3:
          return const MultiColumnElement([
            RowColumn(''),
            RowColumn(''),
            RowColumn(''),
          ]);
      }
    }
  }

  /// Jenis elemen yang tersedia di editor MVP.
  enum TemplateElementType { text, divider, spacer, qrcode, image, storeLogo, signatureLine, row2, row3 }