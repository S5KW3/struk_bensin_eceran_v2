import 'package:flutter/material.dart';

import '../models/receipt_template.dart';

/// Bottom sheet untuk mengubah satu elemen template.
///
/// Sheet tidak menyimpan apa pun sampai tombol Simpan ditekan; validation
/// di sini hanya mencegah input jelas tidak valid (kosong untuk teks/QR,
/// angka tidak valid untuk spacer).
class TemplateElementEditorSheet extends StatefulWidget {
  const TemplateElementEditorSheet({
    super.key,
    required this.element,
    required this.onSaved,
  });

  final ReceiptElement element;
  final ValueChanged<ReceiptElement> onSaved;

  @override
  State<TemplateElementEditorSheet> createState() =>
      _TemplateElementEditorSheetState();
}

class _TemplateElementEditorSheetState
    extends State<TemplateElementEditorSheet> {
  static const List<String> _placeholders = [
    '{{storeName}}',
    '{{storeAddress}}',
    '{{storePhone}}',
    '{{dateTime}}',
    '{{receiptNo}}',
    '{{pump}}',
    '{{grade}}',
    '{{volume}}',
    '{{unitPrice}}',
    '{{amount}}',
    '{{total}}',
    '{{vehicle}}',
    '{{operator}}',
  ];

  late final TextEditingController _controller;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late ReceiptAlign _align;
  late bool _bold;
  late TextSize _size;

  @override
  void initState() {
    super.initState();
    final element = widget.element;
    _controller = TextEditingController(text: element.content);
    _align = element.align;
    _bold = element.bold;
    _size = element.size;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _insertPlaceholder(String placeholder) {
    final text = _controller.text;
    final selection = _controller.selection;
    final offset = selection.isValid ? selection.start : text.length;
    final updated = text.replaceRange(offset, offset, placeholder);
    _controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: offset + placeholder.length),
    );
  }

  ReceiptElement _buildElement(String content) {
    final align = _align;
    final bold = _bold;
    final size = _size;
    switch (widget.element.type) {
      case 'text':
        return TextElement(content, align: align, bold: bold, size: size);
      case 'divider':
        return DividerElement(content, align: align, bold: bold, size: size);
      case 'spacer':
        return SpacerElement(content, align: align, bold: bold, size: size);
      case 'qrcode':
        return QrCodeElement(content, align: align, bold: bold, size: size);
      default:
        throw StateError('Tipe elemen tidak didukung: ${widget.element.type}');
    }
  }

  Future<void> _onPlaceholderPressed(String placeholder) async {
    final key = placeholder.substring(2, placeholder.length - 2);
    if (key == 'dateTime') {
      final choice = await _chooseFormat(
        title: 'Format tanggal',
        choices: const [
          _FormatChoice('', 'Tanpa format'),
          _FormatChoice('dd/MM/yyyy', 'dd/MM/yyyy'),
          _FormatChoice('dd/MM/yy', 'dd/MM/yy'),
          _FormatChoice('HH:mm', 'HH:mm'),
          _FormatChoice('HH:mm:ss', 'HH:mm:ss'),
        ],
      );
      if (choice != null) {
        _insertPlaceholder(_formatPlaceholder(key, choice.format));
      }
      return;
    }

    if (const ['amount', 'unitPrice', 'total'].contains(key)) {
      final choice = await _chooseFormat(
        title: 'Format harga',
        choices: const [
          _FormatChoice('', 'Tanpa format'),
          _FormatChoice('currency', 'Rupiah (Rp)'),
        ],
      );
      if (choice != null) {
        _insertPlaceholder(_formatPlaceholder(key, choice.format));
      }
      return;
    }

    _insertPlaceholder(placeholder);
  }

  Future<_FormatChoice?> _chooseFormat({
    required String title,
    required List<_FormatChoice> choices,
  }) {
    return showDialog<_FormatChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final choice in choices)
                ListTile(
                  title: Text(choice.label),
                  onTap: () => Navigator.of(context).pop(choice),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
  }

  String _formatPlaceholder(String key, String format) => format.isEmpty
      ? '{{$key}}'
      : '{{$key|$format}}';

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.onSaved(_buildElement(_controller.text));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.element is ImageElement ||
        widget.element is BarcodeElement) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Edit Elemen',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            const Text(
              'Tipe image/barcode tidak didukung oleh editor MVP. '
              'Element ini tidak dapat diubah di sini.',
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tutup'),
              ),
            ),
          ],
        ),
      );
    }

    final isSpacer = widget.element is SpacerElement;
    final requiresContent = widget.element is TextElement ||
        widget.element is QrCodeElement;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Edit Elemen',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _controller,
              minLines: isSpacer ? 1 : 2,
              maxLines: isSpacer ? 1 : 6,
              decoration: InputDecoration(
                labelText: isSpacer ? 'Jumlah baris' : 'Isi',
                border: const OutlineInputBorder(),
                helperText: isSpacer
                    ? 'Angka bulat >= 0.'
                    : 'Bisa memakai placeholder seperti {{storeName}}.',
              ),
              validator: (value) {
                final text = value ?? '';
                if (isSpacer) {
                  final parsed = int.tryParse(text.trim());
                  if (parsed == null || parsed < 0) {
                    return 'Harus angka bulat >= 0.';
                  }
                  return null;
                }
                if (requiresContent && text.trim().isEmpty) {
                  return widget.element is QrCodeElement
                      ? 'Payload QR tidak boleh kosong.'
                      : 'Isi tidak boleh kosong.';
                }
                return null;
              },
            ),
            if (!isSpacer && (widget.element is TextElement ||
                widget.element is QrCodeElement)) ...[
              const SizedBox(height: 12),
              Text(
                'Placeholder tersedia:',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final placeholder in _placeholders)
                    ActionChip(
                      label: Text(placeholder),
                      onPressed: () => _onPlaceholderPressed(placeholder),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Untuk format tanggal dan jam, pisahkan dengan spasi. '
                'Contoh: {{dateTime|dd/MM/yyyy}} {{dateTime|HH:mm}}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 16),
            DropdownButtonFormField<ReceiptAlign>(
              initialValue: _align,
              decoration: const InputDecoration(
                labelText: 'Rata',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final align in ReceiptAlign.values)
                  DropdownMenuItem(
                    value: align,
                    child: Text(_alignLabel(align)),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _align = value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TextSize>(
              initialValue: _size,
              decoration: const InputDecoration(
                labelText: 'Ukuran',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final size in TextSize.values)
                  DropdownMenuItem(
                    value: size,
                    child: Text(_sizeLabel(size)),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _size = value);
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _bold,
              onChanged: (value) => setState(() => _bold = value),
              title: const Text('Tebal'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submit,
                child: const Text('Simpan'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Batal'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _alignLabel(ReceiptAlign align) => switch (align) {
        ReceiptAlign.left => 'Kiri',
        ReceiptAlign.center => 'Tengah',
        ReceiptAlign.right => 'Kanan',
      };

  static String _sizeLabel(TextSize size) => switch (size) {
        TextSize.normal => 'Normal',
        TextSize.wide => 'Wide',
        TextSize.big => 'Big',
      };
}

class _FormatChoice {
  const _FormatChoice(this.format, this.label);

  final String format;
  final String label;
}
