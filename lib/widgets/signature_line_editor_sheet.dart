import 'package:flutter/material.dart';

import '../models/receipt_template.dart';

/// Bottom sheet untuk mengubah properti [SignatureLineElement].
class SignatureLineEditorSheet extends StatefulWidget {
  const SignatureLineEditorSheet({
    super.key,
    required this.element,
    required this.onSaved,
  });

  final SignatureLineElement element;
  final ValueChanged<ReceiptElement> onSaved;

  @override
  State<SignatureLineEditorSheet> createState() =>
      _SignatureLineEditorSheetState();
}

class _SignatureLineEditorSheetState extends State<SignatureLineEditorSheet> {
  late final TextEditingController _labelController;
  late final TextEditingController _subtitleController;
  late final TextEditingController _widthController;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late bool _showOnlyWhenUnpaid;
  late ReceiptAlign _align;

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController(text: widget.element.label);
    _subtitleController =
        TextEditingController(text: widget.element.subtitle ?? '');
    _widthController = TextEditingController(text: '${widget.element.width}');
    _showOnlyWhenUnpaid = widget.element.showOnlyWhenUnpaid;
    _align = widget.element.align;
  }

  @override
  void dispose() {
    _labelController.dispose();
    _subtitleController.dispose();
    _widthController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final label = _labelController.text.trim();
    final subtitle = _subtitleController.text.trim();
    final width = int.tryParse(_widthController.text.trim());
    if (label.isEmpty || width == null || width <= 0) return;

    widget.onSaved(
      SignatureLineElement(
        label,
        subtitle: subtitle.isEmpty ? null : subtitle,
        showOnlyWhenUnpaid: _showOnlyWhenUnpaid,
        width: width,
        align: _align,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Edit Tanda Tangan',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _labelController,
              decoration: const InputDecoration(
                labelText: 'Label',
                border: OutlineInputBorder(),
                helperText: 'Nama atau keterangan tanda tangan.',
              ),
              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return 'Label tidak boleh kosong.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _subtitleController,
              decoration: const InputDecoration(
                labelText: 'Subtitle',
                border: OutlineInputBorder(),
                helperText: 'Opsional, mis. Pelanggan.',
              ),
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _showOnlyWhenUnpaid,
              onChanged: (value) =>
                  setState(() => _showOnlyWhenUnpaid = value),
              title: const Text('Hanya tampil belum lunas'),
              subtitle: const Text('Sembunyikan saat status Lunas.'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _widthController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Panjang garis (karakter)',
                border: OutlineInputBorder(),
                helperText: 'Default 24.',
              ),
              validator: (value) {
                final parsed = int.tryParse((value ?? '').trim());
                if (parsed == null || parsed <= 0) {
                  return 'Harus angka bulat lebih dari 0.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ReceiptAlign>(
              value: _align,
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
}