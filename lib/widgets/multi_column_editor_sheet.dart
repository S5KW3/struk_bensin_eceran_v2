import 'package:flutter/material.dart';

import '../models/multi_column.dart';
import '../models/receipt_template.dart';
import 'placeholder_picker.dart';

class MultiColumnEditorSheet extends StatefulWidget {
  const MultiColumnEditorSheet({
    super.key,
    required this.columnCount,
    this.initialColumns,
    required this.onSaved,
  });

  final int columnCount;
  final List<RowColumn>? initialColumns;
  final ValueChanged<List<RowColumn>> onSaved;

  @override
  State<MultiColumnEditorSheet> createState() => _MultiColumnEditorSheetState();
}

class _MultiColumnEditorSheetState extends State<MultiColumnEditorSheet> {
  late final List<TextEditingController> _controllers;
    late final List<ReceiptAlign> _aligns;
    late final List<bool> _bolds;
    String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialColumns;
    _controllers = List.generate(widget.columnCount, (index) {
      return TextEditingController(text: initial?[index].text ?? '');
    });
    _aligns = initial != null
            ? initial.map((column) => column.align).toList()
            : List<ReceiptAlign>.filled(widget.columnCount, ReceiptAlign.left);
        _bolds = initial != null
            ? initial.map((column) => column.bold).toList()
            : List<bool>.filled(widget.columnCount, false);
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _setAlign(int index, ReceiptAlign align) {
      setState(() => _aligns[index] = align);
    }

    void _setBold(int index, bool value) {
      setState(() => _bolds[index] = value);
    }

  void _submit() {
    final texts = _controllers.map((controller) => controller.text.trim()).toList();
    if (texts.any((text) => text.isEmpty)) {
      setState(() => _error = 'Semua kolom harus diisi.');
      return;
    }

    widget.onSaved([
      for (var index = 0; index < texts.length; index++)
        RowColumn(texts[index], align: _aligns[index], bold: _bolds[index]),
    ]);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.columnCount == 2 ? 'Teks 2 Kolom' : 'Teks 3 Kolom';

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
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            for (var index = 0; index < widget.columnCount; index++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Kolom ${index + 1}',
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _controllers[index],
                        decoration: InputDecoration(
                          labelText: 'Teks kolom ${index + 1}',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      PlaceholderPicker(
                        key: ValueKey('placeholder-picker-$index'),
                        controller: _controllers[index],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final align in ReceiptAlign.values)
                            ChoiceChip(
                              label: Text(_alignLabel(align)),
                              selected: _aligns[index] == align,
                              onSelected: (_) => _setAlign(index, align),
                            ),
                        ],
                                              ),
                                              const SizedBox(height: 4),
                                              SwitchListTile(
                                                key: ValueKey('bold-toggle-$index'),
                                                contentPadding: EdgeInsets.zero,
                                                value: _bolds[index],
                                                onChanged: (value) => _setBold(index, value),
                                                title: const Text('Tebal'),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _submit,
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

  String _alignLabel(ReceiptAlign align) => switch (align) {
        ReceiptAlign.left => 'Kiri',
        ReceiptAlign.center => 'Tengah',
        ReceiptAlign.right => 'Kanan',
      };
}