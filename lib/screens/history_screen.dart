import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/receipt.dart';
import '../models/receipt_item.dart';
import '../services/receipt_builder.dart';
import '../services/store_logo_store.dart';
import '../services/receipt_template_resolver.dart';
import '../services/thermal_printer.dart';
import '../utils/history_summary.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    Future<List<HistorySummary>> Function()? historyLoader,
      }) : _historyLoader = historyLoader;

      final Future<List<HistorySummary>> Function()? _historyLoader;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<HistorySummary>> _future;
  bool _isReprinting = false;

  @override
  void initState() {
    super.initState();
    _future = _loadHistory();
  }

  Future<List<HistorySummary>> _loadHistory() async {
    final loader = widget._historyLoader;
    if (loader != null) return await loader();

    final receipts = await DatabaseHelper.instance.fetchReceipts();
    final ids = receipts.map((receipt) => receipt.id).whereType<int>().toList();
    final items = ids.isEmpty
        ? const <ReceiptItem>[]
        : await DatabaseHelper.instance.fetchItemsForReceipts(ids);
    return buildHistorySummaries(receipts, items);
  }

  Future<void> _refresh() async {
    final future = _loadHistory();
    setState(() {
      _future = future;
    });
    await future;
  }

  Future<void> _reprint(Receipt receipt) async {
    if (_isReprinting) return;
    setState(() => _isReprinting = true);

    try {
      final settings = await DatabaseHelper.instance.readSettings();
      if (!mounted) return;

      if (settings.printerMac.trim().isEmpty) {
        _showMessage(
          'Printer Bluetooth belum dipilih. Silakan buka Pengaturan.',
          error: true,
        );
        return;
      }

      final db = await DatabaseHelper.instance.database;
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
      debugPrint('[receipt] history/settings db error: $error');
      _showMessage('Gagal memuat data struk. Coba lagi.', error: true);
    } finally {
      if (mounted) setState(() => _isReprinting = false);
    }
  }

  Future<void> _delete(Receipt receipt) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: Text('Receipt No. ${receipt.receiptNo} akan dihapus dari riwayat.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final id = receipt.id;
    if (id == null) return;

    await DatabaseHelper.instance.deleteReceipt(id);
    if (!mounted) return;

    _showMessage('Transaksi dihapus.');
    await _refresh();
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
      appBar: AppBar(title: const Text('Riwayat Transaksi')),
      body: FutureBuilder<List<HistorySummary>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Riwayat gagal dimuat.'),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => _refresh(),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          final summaries = snapshot.data ?? const <HistorySummary>[];
                    if (summaries.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.receipt_long, size: 64),
                              SizedBox(height: 12),
                              Text('Belum ada transaksi.'),
                              SizedBox(height: 4),
                              Text(
                                'Transaksi yang dicetak akan tersimpan di sini.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      );
                    }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              itemCount: summaries.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                              final summary = summaries[index];
                              final receipt = summary.receipt;
                              return ListTile(
                                title: Text(
                                  '${receipt.receiptNo} · ${receipt.formattedCreatedAt}',
                                ),
                                subtitle: Text(summary.line),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      onPressed: _isReprinting
                                          ? null
                                          : () => _reprint(receipt),
                                      tooltip: _isReprinting ? 'Mencetak...' : 'Cetak ulang',
                                      icon: Icon(_isReprinting ? Icons.sync : Icons.print),
                                    ),
                                    IconButton(
                                      onPressed: () => _delete(receipt),
                                      tooltip: 'Hapus',
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                ),
                              );
                            },
            ),
          );
        },
      ),
    );
  }
}
