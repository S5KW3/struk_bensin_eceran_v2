import 'dart:io';

import 'package:flutter/material.dart';

import '../models/receipt.dart';

class TransactionCsvExportSection extends StatefulWidget {
  const TransactionCsvExportSection({
    super.key,
    required this.fetchReceipts,
    required this.export,
  });

  final Future<List<Receipt>> Function() fetchReceipts;
  final Future<File?> Function(List<Receipt> receipts) export;

  @override
  State<TransactionCsvExportSection> createState() =>
      _TransactionCsvExportSectionState();
}

class _TransactionCsvExportSectionState
    extends State<TransactionCsvExportSection> {
  bool _busy = false;

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final receipts = await widget.fetchReceipts();
      if (!mounted) return;

      if (receipts.isEmpty) {
        _showMessage('Belum ada data untuk diekspor', error: true);
        return;
      }

      final file = await widget.export(receipts);
      if (!mounted) return;

      if (file == null) {
        _showMessage('Belum ada data untuk diekspor', error: true);
        return;
      }

      _showMessage('Transaksi berhasil diekspor:\n${file.path}');
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Gagal mengekspor transaksi: ${_message(error)}',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
          'Ekspor semua transaksi ke CSV UTF-8 BOM di folder Download. '
          'Nilai angka memakai titik desimal agar koma tetap pemisah kolom.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _busy ? null : _export,
            icon: const Icon(Icons.table_view),
            label: Text(_busy ? 'Mengekspor...' : 'Ekspor Transaksi (CSV)'),
          ),
        ),
      ],
    );
  }
}