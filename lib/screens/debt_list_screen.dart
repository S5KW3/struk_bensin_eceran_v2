import 'package:flutter/material.dart';

import '../models/receipt.dart';
import '../utils/format.dart';
import '../services/debt_repository.dart';

class DebtListScreen extends StatefulWidget {
  const DebtListScreen({
    super.key,
    required this.repository,
    this.initialDebts,
  });

  final DebtRepository repository;
  final List<Receipt>? initialDebts;

  @override
  State<DebtListScreen> createState() => _DebtListScreenState();
}

class _DebtListScreenState extends State<DebtListScreen> {
  List<Receipt> _debts;
  bool _loading;
  String? _busyReceiptId;

  _DebtListScreenState({List<Receipt>? initialDebts})
      : _debts = initialDebts ?? const <Receipt>[],
        _loading = initialDebts == null;

  @override
  void initState() {
    super.initState();
    if (widget.initialDebts != null) {
      _debts = widget.initialDebts!;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final debts = await widget.repository.outstanding();
      if (!mounted) return;
      setState(() {
        _debts = debts;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _debts = const <Receipt>[];
      });
      _showMessage('Gagal memuat daftar utang: $error', error: true);
    }
  }

  Future<void> _markPaid(Receipt receipt) async {
    if (_busyReceiptId != null) return;
    setState(() => _busyReceiptId = receipt.id.toString());
    try {
      await widget.repository.markPaid(receipt.id!);
      await _load();
      if (!mounted) return;
      setState(() => _busyReceiptId = null);
      _showMessage('Transaksi ${receipt.receiptNo} ditandai lunas.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busyReceiptId = null);
      _showMessage('Gagal menandai lunas: $error', error: true);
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
    debugPrint('DEBUG screen build start loading=$_loading debts=${_debts.length}');
    final remaining = _debts.fold<int>(
      0,
      (sum, receipt) => sum + receipt.amountDue,
    );
    final content = Scaffold(
      appBar: AppBar(title: const Text('Daftar Utang')),
      body: _loading
          ? const Center(child: Text('Memuat daftar utang...'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Total sisa utang',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Text(
                          formatRupiah(remaining),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_debts.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'Belum ada utang tercatat',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                    ),
                  )
                else
                  ..._debts.map(
                    (receipt) => _DebtCard(
                      receipt: receipt,
                      busy: _busyReceiptId == receipt.id.toString(),
                      onMarkPaid: () => _markPaid(receipt),
                    ),
                  ),
              ],
            ),
    );
    debugPrint('DEBUG screen build done');
    return content;
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({
    required this.receipt,
    required this.busy,
    required this.onMarkPaid,
  });

  final Receipt receipt;
  final bool busy;
  final VoidCallback onMarkPaid;

  @override
  Widget build(BuildContext context) {
    debugPrint('DEBUG debt card build start');
    final customer = _customerName(receipt);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    customer,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  receipt.receiptNo,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              receipt.formattedCreatedAt,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _AmountLabel('Total', formatRupiah(receipt.amount)),
                const SizedBox(width: 16),
                _AmountLabel('Dibayar', formatRupiah(receipt.amountPaid)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  'Sisa',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const Spacer(),
                Text(
                  formatRupiah(receipt.amountDue),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: busy ? null : onMarkPaid,
                key: ValueKey('mark-paid-${receipt.id}'),
                icon: const Icon(Icons.check),
                label: Text(busy ? 'Menyimpan...' : 'Tandai Lunas'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _customerName(Receipt receipt) {
    final name = receipt.customerName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final vehicle = receipt.vehicleNo.trim();
    return vehicle.isEmpty ? 'Pelanggan tidak diisi' : vehicle;
  }
}

class _AmountLabel extends StatelessWidget {
  const _AmountLabel(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Text(
        '$label\n$value',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}