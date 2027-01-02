import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../data/database_helper.dart';
import '../models/receipt.dart';
import '../services/database_backup_service.dart';
import '../services/database_backup_writer.dart';
import '../services/transaction_csv_exporter.dart';
import '../services/store_logo_store.dart';
import '../services/transaction_csv_writer.dart';
import '../services/user_labels_store.dart';
import '../services/build_info.dart';
import '../widgets/database_backup_restore_section.dart';
import '../widgets/transaction_csv_export_section.dart';

/// Layar Database: backup/restore ZIP dan ekspor transaksi CSV.
class DatabaseSettingsScreen extends StatefulWidget {
  const DatabaseSettingsScreen({super.key});

  @override
  State<DatabaseSettingsScreen> createState() => _DatabaseSettingsScreenState();
}

class _DatabaseSettingsScreenState extends State<DatabaseSettingsScreen> {
  final DatabaseHelper _db = DatabaseHelper.instance;
  BuildInfo _buildInfo = BuildInfo.fallback;

  @override
  void initState() {
    super.initState();
    _loadBuildInfo();
  }

  Future<void> _loadBuildInfo() async {
    try {
      final info = await BuildInfo.load();
      if (!mounted) return;
      setState(() => _buildInfo = info);
    } catch (_) {
      // Fallback sudah aman untuk tampilan.
    }
  }

  Future<File> _backup() async {
      final labels = await const UserLabelsStore().load();
      final bytes = await const DatabaseBackupService().buildBackupBytes(
        db: await _db.database,
        appVersion: _buildInfo.version,
        buildNumber: _buildInfo.buildNumber,
        appDocumentsPath: (await getApplicationDocumentsDirectory()).path,
                labels: labels,
                storeLogoPath: await loadStoreLogoPath(),
              );
      return DatabaseBackupWriter.writeToDownloads(
        bytes,
        databaseBackupFileName(),
      );
    }

    Future<BackupRestoreSummary> _restore(String zipPath) async {
      return const DatabaseBackupService().restoreBackup(
        db: await _db.database,
        zipPath: zipPath,
        appDocumentsPath: (await getApplicationDocumentsDirectory()).path,
        applyLabels: (labels) => const UserLabelsStore().save(labels),
                applyStoreLogoPath: (path) =>
                    const SharedPreferencesStoreLogoStore().save(path),
              );
    }

  Future<String?> _pickArchive() async {
    final file = await openFile();
    return file?.path;
  }

  Future<File?> _export(List<Receipt> receipts) async {
    final items = await _db.fetchItemsForReceipts(
      receipts.map((receipt) => receipt.id).whereType<int>().toList(),
    );
    return const TransactionCsvExporter(
      writeFile: TransactionCsvWriter.writeToDownloads,
    ).export(receipts, items);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Database')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Backup & Restore Database',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
                      'Backup semua transaksi, template, produk, pengaturan, label struk, '
                      'dan logo ke ZIP di folder Download. Backup v7 juga menyertakan tabel '
                      'payments untuk cicilan. Restore menggantikan semua data dan '
                      'menampilkan ringkasan hasil; restore dari backup v6 tetap '
                      'kompatibel (payments kosong, lalu cicilan baru bisa dicatat).',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
          const SizedBox(height: 12),
          DatabaseBackupRestoreSection(
            backup: _backup,
            restore: _restore,
            pickArchive: _pickArchive,
          ),
          const SizedBox(height: 20),
          Text(
            'Ekspor Transaksi (CSV)',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Ekspor semua transaksi ke CSV UTF-8 BOM di folder Download.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TransactionCsvExportSection(
            fetchReceipts: () => _db.fetchReceipts(),
            export: _export,
          ),
        ],
      ),
    );
  }
}