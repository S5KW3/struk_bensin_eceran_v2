import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../services/receipt_template_repository.dart';
import '../services/template_export_writer.dart';
import '../services/template_json.dart';

class TemplateTransferSection extends StatefulWidget {
  const TemplateTransferSection({
    super.key,
    required this.repositoryFactory,
  });

  final Future<TemplateRepository> Function() repositoryFactory;

  @override
  State<TemplateTransferSection> createState() => _TemplateTransferSectionState();
}

class _TemplateTransferSectionState extends State<TemplateTransferSection> {
  bool _busy = false;

  Future<void> _exportTemplates() async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final repository = await widget.repositoryFactory();
      final templates = await repository.getAllTemplates();
      if (templates.isEmpty) {
        if (!mounted) return;
        _showMessage('Belum ada template yang dapat diekspor.', error: true);
        return;
      }

      final contents = TemplateJsonCodec.encode(templates);
      final file = await TemplateExportWriter.writeToDownloads(contents);
      if (!mounted) return;
      _showMessage('Template berhasil diekspor:\n${file.path}');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal mengekspor template: ${_message(error)}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importTemplates() async {
    if (_busy) return;

    final input = await showDialog<String>(
      context: context,
      builder: (_) => const _TemplateImportDialog(),
    );

    if (input == null || input.trim().isEmpty) return;
    await _importText(input);
  }

  Future<void> _importText(String input) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final repository = await widget.repositoryFactory();
      final summary = await TemplateImporter(repository).importText(input);
      if (!mounted) return;
      await _showImportSummary(summary);
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal mengimpor template: ${_message(error)}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showImportSummary(TemplateImportSummary summary) async {
    final imported = summary.importedCount;
    final skipped = summary.skippedCount;

    final buffer = StringBuffer()
      ..writeln(
        imported == 1
            ? '1 template berhasil ditambahkan sebagai non-aktif.'
            : '$imported template berhasil ditambahkan sebagai non-aktif.',
      );

    if (skipped > 0) {
      buffer.writeln('$skipped item dilewati:');
      for (final reason in summary.skipped.take(8)) {
        buffer.writeln('• $reason');
      }
      if (skipped > 8) {
        buffer.writeln('• dan ${skipped - 8} lainnya.');
      }
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(imported == 0 ? 'Impor Template' : 'Hasil Impor'),
        content: SingleChildScrollView(child: Text(buffer.toString())),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  static String _message(Object error) {
    if (error is FormatException) return error.message;
    return error.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ekspor semua template ke JSON di folder Download, atau impor JSON '
          'template. Template hasil impor selalu non-aktif.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : _exportTemplates,
                icon: const Icon(Icons.upload),
                label: Text(_busy ? 'Memproses...' : 'Ekspor Template'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _importTemplates,
                icon: const Icon(Icons.file_download),
                label: Text(_busy ? 'Memproses...' : 'Impor Template'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TemplateImportDialog extends StatefulWidget {
  const _TemplateImportDialog();

  @override
  State<_TemplateImportDialog> createState() => _TemplateImportDialogState();
}

class _TemplateImportDialogState extends State<_TemplateImportDialog> {
  final TextEditingController _controller = TextEditingController();

  Future<void> _pickJsonFile() async {
    try {
      final file = await openFile();
      if (file == null) return;
      _controller.text = await file.readAsString();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Gagal membaca file JSON: ${templateErrorMessage(error)}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Impor Template'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pilih file JSON atau tempel isi JSON array template. '
              'Template diimpor sebagai non-aktif.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              minLines: 5,
              maxLines: 10,
              keyboardType: TextInputType.multiline,
              textAlign: TextAlign.start,
              decoration: const InputDecoration(
                labelText: 'JSON template',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _pickJsonFile,
                icon: const Icon(Icons.file_open),
                label: const Text('Pilih File JSON'),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Impor'),
        ),
      ],
    );
  }
}
