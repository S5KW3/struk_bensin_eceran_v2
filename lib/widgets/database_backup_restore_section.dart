import 'dart:io';

import 'package:flutter/material.dart';

import '../services/database_backup_service.dart';

class DatabaseBackupRestoreSection extends StatefulWidget {
  const DatabaseBackupRestoreSection({
    super.key,
    required this.backup,
    required this.restore,
    required this.pickArchive,
  });

  final Future<File> Function() backup;
  final Future<BackupRestoreSummary> Function(String zipPath) restore;
  final Future<String?> Function() pickArchive;

  @override
  State<DatabaseBackupRestoreSection> createState() =>
      _DatabaseBackupRestoreSectionState();
}

class _DatabaseBackupRestoreSectionState
    extends State<DatabaseBackupRestoreSection> {
  bool _busy = false;

  Future<void> _backup() async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final file = await widget.backup();
      if (!mounted) return;
      _showMessage('Backup berhasil:\n${file.path}');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal membackup: ${_message(error)}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    if (_busy) return;

    final zipPath = await widget.pickArchive();
    if (zipPath == null || zipPath.trim().isEmpty) return;
    if (!mounted) return;

    final first = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restore Database'),
        content: const Text(
          'Restore akan MENGGANTI semua data (transaksi, template, produk, '
          'pengaturan). Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (first != true) return;
    if (!mounted) return;

    final second = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Yakin Restore?'),
        content: const Text(
          'Semua data sekarang akan diganti dengan isi file ZIP ini. '
          'Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Yakin, restore?'),
          ),
        ],
      ),
    );
    if (second != true) return;
    if (!mounted) return;

    setState(() => _busy = true);
    try {
      final summary = await widget.restore(zipPath);
      if (!mounted) return;
      await _showSummary(summary);
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal restore: ${_message(error)}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showSummary(BackupRestoreSummary summary) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hasil Restore'),
        content: SingleChildScrollView(
          child: Text(summary.detailedSummaryText),
        ),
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
          'Backup semua data dan logo ke ZIP di folder Download, atau '
          'restore ZIP ke perangkat ini/perangkat lain. Restore menggantikan '
          'semua data.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _busy ? null : _backup,
            icon: const Icon(Icons.backup),
            label: Text(_busy ? 'Memproses...' : 'Backup Database (ZIP)'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _restore,
            icon: const Icon(Icons.restore),
            label: Text(_busy ? 'Memproses...' : 'Restore Database (ZIP)'),
          ),
        ),
      ],
    );
  }
}