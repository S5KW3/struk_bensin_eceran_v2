import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/payment.dart';
import '../models/receipt.dart';
import '../services/debt_repository.dart';
import '../utils/format.dart';

class DebtListScreen extends StatefulWidget {
  const DebtListScreen({
    super.key,
    required this.repository,
    this.initialDebts,
  });

  final DebtDataSource repository;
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

  Future<void> _recordPayment(Receipt receipt) async {
    if (_busyReceiptId != null) return;
    final input = await showDialog<_PaymentInput>(
      context: context,
      builder: (context) => _InstallmentDialog(receipt: receipt),
    );
    if (input == null || !mounted) return;

    setState(() => _busyReceiptId = receipt.id.toString());
    try {
      await widget.repository.recordPayment(
        receiptId: receipt.id!,
        amount: input.amount,
        paidAt: input.paidAt,
        note: input.note,
      );
      await _load();
      if (!mounted) return;
      setState(() => _busyReceiptId = null);
      _showMessage('Pembayaran ${formatRupiah(input.amount)} dicatat.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busyReceiptId = null);
      _showMessage('Gagal mencatat pembayaran: $error', error: true);
    }
  }

  Future<void> _showPayments(Receipt receipt) async {
    if (_busyReceiptId != null) return;
    setState(() => _busyReceiptId = receipt.id.toString());
    try {
      final payments = await widget.repository.getPayments(receipt.id!);
      if (!mounted) return;
      setState(() => _busyReceiptId = null);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => _PaymentsDialog(
          receipt: receipt,
          payments: payments,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busyReceiptId = null);
      _showMessage('Gagal memuat riwayat pembayaran: $error', error: true);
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
                      onRecordPayment: () => _recordPayment(receipt),
                      onHistory: () => _showPayments(receipt),
                    ),
                  ),
              ],
            ),
    );
    return content;
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({
    required this.receipt,
    required this.busy,
    required this.onMarkPaid,
    required this.onRecordPayment,
    required this.onHistory,
  });

  final Receipt receipt;
  final bool busy;
  final VoidCallback onMarkPaid;
  final VoidCallback onRecordPayment;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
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
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton.icon(
                  key: ValueKey('history-${receipt.id}'),
                  onPressed: busy ? null : onHistory,
                  icon: const Icon(Icons.history),
                  label: const Text('Riwayat'),
                ),
                FilledButton.tonalIcon(
                  key: ValueKey('cicil-${receipt.id}'),
                  onPressed: busy ? null : onRecordPayment,
                  icon: const Icon(Icons.add),
                  label: Text(busy ? 'Menyimpan...' : 'Cicil'),
                ),
                FilledButton.tonalIcon(
                  key: ValueKey('mark-paid-${receipt.id}'),
                  onPressed: busy ? null : onMarkPaid,
                  icon: const Icon(Icons.check),
                  label: Text(busy ? 'Menyimpan...' : 'Tandai Lunas'),
                ),
              ],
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

class _PaymentInput {
  const _PaymentInput({
    required this.amount,
    required this.paidAt,
    this.note,
  });

  final int amount;
  final DateTime paidAt;
  final String? note;
}

class _InstallmentDialog extends StatefulWidget {
  const _InstallmentDialog({required this.receipt});

  final Receipt receipt;

  @override
  State<_InstallmentDialog> createState() => _InstallmentDialogState();
}

class _InstallmentDialogState extends State<_InstallmentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime _paidAt = DateTime.now();

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) setState(() => _paidAt = picked);
  }

  void _submit() {
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) return;
    final amount = int.parse(_amountController.text.trim());
    Navigator.of(context).pop(
      _PaymentInput(
        amount: amount,
        paidAt: _paidAt,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Catat Pembayaran Cicilan'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sisa: ${formatRupiah(widget.receipt.amountDue)}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Jumlah',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) return 'Jumlah wajib diisi';
                  if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
                    return 'Hanya angka';
                  }
                  final parsed = int.tryParse(trimmed);
                  if (parsed == null || parsed <= 0) {
                    return 'Harus angka lebih dari 0';
                  }
                  if (parsed > widget.receipt.amountDue) {
                    return 'Jumlah melebihi sisa utang';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tanggal: ${DateFormat('dd/MM/yyyy').format(_paidAt)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: _pickDate,
                    child: const Text('Ubah'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _PaymentsDialog extends StatelessWidget {
  const _PaymentsDialog({
    required this.receipt,
    required this.payments,
  });

  final Receipt receipt;
  final List<Payment> payments;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Riwayat Pembayaran ${receipt.receiptNo}'),
      content: SizedBox(
        width: 360,
        child: payments.isEmpty
            ? const Text('Belum ada pembayaran cicilan.')
            : ListView.builder(
                itemCount: payments.length,
                itemBuilder: (context, index) {
                  final payment = payments[index];
                  final note = payment.note;
                  final suffix =
                      note == null || note.isEmpty ? '' : ' — $note';
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(formatRupiah(payment.amount)),
                    subtitle: Text(
                      '${DateFormat('dd/MM/yyyy HH:mm').format(payment.paidAt)}'
                      '$suffix',
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Tutup'),
        ),
      ],
    );
  }
}