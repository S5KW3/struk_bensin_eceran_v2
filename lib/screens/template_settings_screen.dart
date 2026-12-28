import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/receipt.dart';
import '../services/build_info.dart';
import '../services/receipt_builder.dart';
import '../services/receipt_template_repository.dart';
import '../services/receipt_template_resolver.dart';
import '../services/store_logo_store.dart';
import '../services/thermal_printer.dart';
import '../utils/format.dart';
import '../widgets/template_transfer_section.dart';
import 'template_list_screen.dart';

/// Layar Template Struk: kelola template, ekspor/impor JSON, dan contoh cetak.
class TemplateSettingsScreen extends StatefulWidget {
  const TemplateSettingsScreen({super.key});

  @override
  State<TemplateSettingsScreen> createState() => _TemplateSettingsScreenState();
}

class _TemplateSettingsScreenState extends State<TemplateSettingsScreen> {
  final DatabaseHelper _db = DatabaseHelper.instance;
  bool _printing = false;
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

  Future<void> _openTemplateList() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => TemplateListScreen(database: _db.database),
      ),
    );
  }

  Future<void> _printExample() async {
    if (_printing) return;
    setState(() => _printing = true);

    try {
      final settings = await _db.readSettings();
      if (!mounted) return;

      if (settings.printerMac.trim().isEmpty) {
        _showMessage('Pilih printer Bluetooth di halaman Printer.', error: true);
        return;
      }

      final receipt = Receipt(
        receiptNo: '020123',
        storeName: settings.storeName,
        storeAddress: settings.storeAddress,
        storePhone: settings.storePhone,
        createdAt: DateTime.now(),
        pumpNo: '01',
        grade: 'PERTALITE',
        volume: calculateVolume(amount: 200000, unitPrice: 13000),
        unitPrice: 13000,
        amount: 200000,
        vehicleNo: '',
      );

      final db = await _db.database;
            final logoPath = await loadStoreLogoPath();
            final bytes = await ReceiptBuilder.build(
              receipt,
              db: db,
              template: await resolveReceiptTemplate(db, receipt),
              storeLogoPath: logoPath,
            );
      final result = await ThermalPrinter.printBytes(
        bytes,
        settings.printerMac,
        printerName: settings.printerName,
      );
      if (!mounted) return;
      _showMessage(result.message, error: !result.success);
    } catch (error) {
      if (!mounted) return;
      debugPrint('[template] history/settings db error: $error');
      _showMessage('Gagal memuat data struk. Coba lagi.', error: true);
    } finally {
      if (mounted) setState(() => _printing = false);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Template Struk')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Template Struk',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
                      'Kelola template, ekspor/impor JSON, dan cetak contoh struk '
                      'untuk menguji format dan pengaturan printer.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Placeholder: {{storeName}}, {{storeAddress}}, {{storePhone}}, '
                      '{{dateTime}}, {{receiptNo}}, {{pump}}, {{grade}}, {{volume}}, '
                      '{{unitPrice}}, {{amount}}, {{total}}, {{vehicle}}, {{operator}}, '
                      '{{customerName}}, {{paymentStatus}}, {{amountPaid|currency}}, '
                      '{{amountDue|currency}}, {{cashReceived|currency}}, '
                      '{{change|currency}}, {{paymentNote}}, {{paymentNoteShort}}. '
                      'Alias: {{table}}, {{cashier}}, {{customer}}.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _openTemplateList,
              icon: const Icon(Icons.tune),
              label: const Text('Kelola Template'),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Ekspor / Impor JSON',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TemplateTransferSection(
            repositoryFactory: () async =>
                ReceiptTemplateRepository(await _db.database),
          ),
          const SizedBox(height: 20),
          Text(
            'Cetak Contoh',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _printing ? null : _printExample,
              icon: _printing
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.print),
              label: Text(_printing ? 'Mencetak...' : 'Cetak contoh struk'),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Build ${_buildInfo.version} (${ _buildInfo.buildNumber })',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}