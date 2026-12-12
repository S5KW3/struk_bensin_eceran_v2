import 'dart:io';

import 'package:flutter/material.dart';

import '../models/receipt_template.dart';
import '../services/logo_image_store.dart';

class ImageElementEditorSheet extends StatefulWidget {
  const ImageElementEditorSheet({
    super.key,
    required this.element,
    required this.onSaved,
    this.imageStore,
  });

  final ImageElement element;
  final ValueChanged<ImageElement> onSaved;
  final LogoImageStore? imageStore;

  @override
  State<ImageElementEditorSheet> createState() => _ImageElementEditorSheetState();
}

class _ImageElementEditorSheetState extends State<ImageElementEditorSheet> {
  late String _path = widget.element.path;
  late int _width = widget.element.width ?? 384;
  late ReceiptAlign _align = widget.element.align;
  bool _busy = false;

  Future<void> _pickImage() async {
    final store = widget.imageStore ?? AppLogoImageStore();
    setState(() => _busy = true);
    try {
      final picked = await store.pickImage();
      if (!mounted) return;
      if (picked == null) return;
      setState(() {
        _path = picked.path;
        _width = picked.width ?? 384;
        _align = picked.align;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih gambar: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    widget.onSaved(
      ImageElement(
        _path,
        width: _width,
        align: _align,
        bold: widget.element.bold,
        size: widget.element.size,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Edit Gambar',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Container(
              height: 220,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: _path.isEmpty
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.image_not_supported, size: 48),
                        SizedBox(height: 8),
                        Text('Belum ada gambar'),
                      ],
                    )
                  : Image.file(
                      File(_path),
                      width: _width.toDouble(),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.broken_image, size: 48),
                          SizedBox(height: 8),
                          Text('Gambar tidak dapat dimuat'),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            Text(
              'Path gambar',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            SelectableText(
              _path.isEmpty ? '-' : _path,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text('Posisi', style: Theme.of(context).textTheme.labelLarge),
            Wrap(
              spacing: 8,
              children: [
                for (final align in ReceiptAlign.values)
                  ChoiceChip(
                    label: Text(switch (align) {
                      ReceiptAlign.left => 'Kiri',
                      ReceiptAlign.center => 'Tengah',
                      ReceiptAlign.right => 'Kanan',
                    }),
                    selected: _align == align,
                    onSelected: (_) => setState(() => _align = align),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Lebar', style: Theme.of(context).textTheme.labelLarge),
            Slider(
              min: 50,
              max: 384,
              divisions: 334,
              value: _width.toDouble(),
              onChanged: (value) => setState(() => _width = value.round()),
            ),
            Row(
              children: [
                Text('$_width px', style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                Text(
                  'Maksimum 384 px',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy ? null : _pickImage,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.photo_library),
              label: const Text('Pilih Gambar dari Galeri'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: const Text('Simpan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}