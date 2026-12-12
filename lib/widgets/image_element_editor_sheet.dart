import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _widthController =
      TextEditingController(text: widget.element.width?.toString() ?? '');
  late String _path = widget.element.path;
  bool _busy = false;

  @override
  void dispose() {
    _widthController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final store = widget.imageStore ?? AppLogoImageStore();
    setState(() => _busy = true);
    try {
      final picked = await store.pickImage();
      if (!mounted) return;
      if (picked == null) return;
      setState(() {
        _path = picked.path;
        _widthController.text = picked.width?.toString() ?? '';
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
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final widthText = _widthController.text.trim();
    final width = widthText.isEmpty ? null : int.parse(widthText);
    widget.onSaved(
      ImageElement(
        _path,
        width: width,
        align: widget.element.align,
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
        child: Form(
          key: _formKey,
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
                height: 180,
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
              const SizedBox(height: 12),
              TextFormField(
                controller: _widthController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: const InputDecoration(
                  labelText: 'Lebar (opsional, piksel)',
                  helperText:
                      'Kosongkan untuk memakai lebar sumber, dibatasi maksimum 384 px.',
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return null;
                  final parsed = int.tryParse(text);
                  if (parsed == null || parsed <= 0) {
                    return 'Lebar harus angka positif.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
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
      ),
    );
  }
}