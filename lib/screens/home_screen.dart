import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database_helper.dart';
import '../models/app_settings.dart';
import '../models/cart.dart';
import '../models/product.dart';
import '../models/receipt.dart';
import '../models/payment_status.dart';
import '../models/receipt_reset_settings.dart';
import '../models/user_labels.dart';
import '../services/product_repository.dart';
import '../services/receipt_builder.dart';
import '../services/receipt_template_resolver.dart';
import '../services/checkout_submission.dart';
import '../services/thermal_printer.dart';
import '../services/user_labels_store.dart';
import '../services/receipt_number_reset_store.dart';
import '../utils/format.dart';
import '../utils/receipt_no.dart';
import '../utils/today_summary.dart';
import '../widgets/cart_entry_form.dart';
import '../widgets/today_summary_cards.dart';
import '../widgets/cart_view.dart';
import '../widgets/checkout_actions.dart';
import 'history_screen.dart';
import 'settings_hub_screen.dart';
import 'preview_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final DatabaseHelper _db = DatabaseHelper.instance;
    final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _storeNameController = TextEditingController();
  final TextEditingController _storeAddressController = TextEditingController();
  final TextEditingController _storePhoneController = TextEditingController();
  final TextEditingController _receiptNoController = TextEditingController();
  final TextEditingController _pumpController = TextEditingController(text: '01');
  final TextEditingController _vehicleController = TextEditingController();
    final TextEditingController _operatorController = TextEditingController();
    final TextEditingController _customGradeController = TextEditingController();
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _amountPaidController = TextEditingController();
    final TextEditingController _cashReceivedController = TextEditingController();
    PaymentStatus _paymentStatus = PaymentStatus.paid;

      AppSettings _settings = const AppSettings();
      UserLabels _labels = const UserLabels();
  DateTime _now = DateTime.now();
  DateTime _selectedDateTime = DateTime.now();
  String _lastReceiptNo = '000000';
    ReceiptResetSettings _receiptResetSettings = ReceiptResetSettings.defaults;
    final ReceiptNumberResetStore _resetStore = const ReceiptNumberResetStore();
    bool _ready = false;
  bool _saving = false;
  bool _useCurrentTime = true;
  bool _isCustomGrade = false;
  String? _selectedGrade = 'PERTALITE';
  List<Product> _products = const <Product>[];
    TodaySummary _todaySummary = const TodaySummary(
      salesTotal: 0,
      transactionCount: 0,
      totalDebt: 0,
    );
    final ReceiptCart _cart = ReceiptCart();
  int _cartFormResetKey = 0;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _storeNameController.dispose();
    _storeAddressController.dispose();
    _storePhoneController.dispose();
    _receiptNoController.dispose();
    _pumpController.dispose();
    _vehicleController.dispose();
        _operatorController.dispose();
                _customGradeController.dispose();
                _customerNameController.dispose();
                                _amountPaidController.dispose();
                                _cashReceivedController.dispose();
    super.dispose();
  }

  String _nextReceiptNumberForForm() {
    final result = nextReceiptNumberFor(
      lastReceiptNo: _lastReceiptNo,
      settings: _receiptResetSettings,
      now: _now,
    );
    if (result.reset) {
      _receiptResetSettings = result.settings;
      _lastReceiptNo = previousReceiptNumber(result.settings.startNumber);
    }
    return result.number;
  }

  Future<String> _resolveNextReceiptNumber(
    String last,
    ReceiptResetSettings settings,
  ) async {
    final result = nextReceiptNumberFor(
      lastReceiptNo: last,
      settings: settings,
      now: DateTime.now(),
    );
    if (result.reset) {
      _receiptResetSettings = result.settings;
      _lastReceiptNo = previousReceiptNumber(result.settings.startNumber);
      await _resetStore.save(result.settings);
      await _db.setLastReceiptNumber(_lastReceiptNo);
    } else {
      _receiptResetSettings = settings;
      _lastReceiptNo = last;
    }
    return result.number;
  }

  Future<void> _load() async {
    final db = await _db.database;
    final settings = await _db.readSettings();
        final labels = await const UserLabelsStore().load();
        final last = await _db.lastReceiptNumber();
                final resetSettings = await _resetStore.load();
                final nextReceiptNo = await _resolveNextReceiptNumber(
                  last,
                  resetSettings,
                  );
                final products = await ProductRepository(db).getActiveProducts();
                        final receipts = await _db.fetchReceipts();
                if (!mounted) return;

                setState(() {
                  _settings = settings;
                  _labels = labels;
                  _storeNameController.text = settings.storeName;
      _storeAddressController.text = settings.storeAddress;
      _storePhoneController.text = settings.storePhone;
                  _receiptNoController.text = nextReceiptNo;
            _products = products;
            _todaySummary = computeTodaySummary(receipts, DateTime.now());
            _selectedDateTime = DateTime.now();
      _now = DateTime.now();
      _ready = true;
    });

    if (_useCurrentTime) _startTicker();
  }

  Future<void> _refreshFromSettings() async {
        final settings = await _db.readSettings();
        final labels = await const UserLabelsStore().load();
        final last = await _db.lastReceiptNumber();
        if (!mounted) return;

        final resetSettings = await _resetStore.load();
        final nextReceiptNo = await _resolveNextReceiptNumber(
          last,
          resetSettings,
        );

        if (!mounted) return;
        setState(() {
          _settings = settings;
          _labels = labels;
          _storeNameController.text = settings.storeName;
          _storeAddressController.text = settings.storeAddress;
          _storePhoneController.text = settings.storePhone;
          _receiptNoController.text = nextReceiptNo;
        });
      }

    Future<void> _ensureReceiptReset(DateTime now) async {
    final result = nextReceiptNumberFor(
      lastReceiptNo: _lastReceiptNo,
      settings: _receiptResetSettings,
      now: now,
    );
    if (!result.reset) return;

    _receiptResetSettings = result.settings;
    _lastReceiptNo = previousReceiptNumber(result.settings.startNumber);
    await _resetStore.save(result.settings);
    await _db.setLastReceiptNumber(_lastReceiptNo);
    _receiptNoController.text = result.number;
  }

  Future<void> _refreshSummary() async {
        final receipts = await _db.fetchReceipts();
      if (!mounted) return;
      setState(() => _todaySummary = computeTodaySummary(receipts, DateTime.now()));
    }

    void _startTicker() {
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_useCurrentTime) return;
        setState(() => _now = DateTime.now());
      });
    }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _selectedDateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDateTime.hour,
        _selectedDateTime.minute,
        _selectedDateTime.second,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _selectedDateTime = DateTime(
        _selectedDateTime.year,
        _selectedDateTime.month,
        _selectedDateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  void _resetForm() {
      setState(() {
        _receiptNoController.text = _nextReceiptNumberForForm();
        _pumpController.text = '01';
        _selectedGrade = 'PERTALITE';
        _isCustomGrade = false;
        _customGradeController.clear();
              _vehicleController.clear();
              _operatorController.clear();
              _customerNameController.clear();
              _amountPaidController.clear();
              _cashReceivedController.clear();
              _paymentStatus = PaymentStatus.paid;
              _cart.clear();
              _cartFormResetKey++;
              _useCurrentTime = true;
              _selectedDateTime = DateTime.now();
              _now = DateTime.now();
            });
            _startTicker();
          }

        void _fillExample() {
    setState(() {
      _storeNameController.text = _settings.storeName;
      _storeAddressController.text = _settings.storeAddress;
      _storePhoneController.text = _settings.storePhone;
      _receiptNoController.text = _nextReceiptNumberForForm();
      _pumpController.text = '01';
      _selectedGrade = 'PERTALITE';
      _isCustomGrade = false;
      _customGradeController.clear();
      _vehicleController.clear();
                  _operatorController.clear();
                  _customerNameController.clear();
                  _amountPaidController.clear();
              _cashReceivedController.clear();
                  _paymentStatus = PaymentStatus.paid;
                  _cart.clear();
            _cartFormResetKey++;
            _useCurrentTime = true;
            _selectedDateTime = DateTime.now();
            _now = DateTime.now();
          });
          _startTicker();
        }

        Receipt _buildReceipt() {
            return receiptFromCheckoutForm(form: _checkoutForm(), cart: _cart);
          }

          CheckoutForm _checkoutForm() {
            return CheckoutForm(
              receiptNo: _receiptNoController.text.trim(),
              storeName: _storeNameController.text.trim(),
              storeAddress: _storeAddressController.text.trim(),
              storePhone: _storePhoneController.text.trim(),
              pumpNo: _pumpController.text.trim(),
              createdAt: _useCurrentTime ? _now : _selectedDateTime,
              vehicleNo: _vehicleController.text.trim(),
                            operator: _operatorController.text.trim(),
                            customerName: _paymentStatus == PaymentStatus.paid
                                ? null
                                : _customerNameController.text.trim(),
                            paymentStatus: _paymentStatus.value,
                                                        amountPaid: _paymentStatus == PaymentStatus.partial
                                                            ? _amountPaidValue
                                                            : null,
                                                        cashReceived: _paymentStatus == PaymentStatus.paid
                                                            ? _cashReceivedValue
                                                            : null,
                                                      );
                                                    }

                                            int? get _amountPaidValue =>
                                                int.tryParse(_amountPaidController.text.trim());

                                            int? get _cashReceivedValue =>
                                                int.tryParse(_cashReceivedController.text.trim());

                                            String? _paymentError(int total) {
                                                if (_cart.isEmpty) return null;
                                                return validatePaymentValues(
                                                  status: _paymentStatus.value,
                                                  customerName: _customerNameController.text,
                                                  amountPaid: _amountPaidValue,
                                                  cashReceived: _cashReceivedValue,
                                                  total: total,
                                                );
                                              }

  Future<void> _addToCart(CartItem item) async {
    if (_saving) return;
    setState(() {
      _cart.add(item);
    });
  }

  void _removeFromCart(CartItem item) {
    setState(() => _cart.remove(item.productId));
  }

  void _clearCart() {
      setState(() => _cart.clear());
    }

  Future<void> _preview() async {
      if (_saving || _cart.isEmpty) return;
      final paymentError = _paymentError(_cart.total);
              if (paymentError != null) {
                _showMessage(paymentError, error: true);
                return;
              }
              await _ensureReceiptReset(_now);
              final receipt = _buildReceipt();
    final db = await _db.database;
    final template = await resolveReceiptTemplate(db, receipt);
    final items = _cart.toReceiptItems(receiptId: receipt.id ?? 0);
    if (!mounted) return;

    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PreviewScreen(
          template: template,
          receipt: receipt,
          items: items,
        ),
      ),
    );
  }

  Future<void> _submit({required bool print}) async {
    if (_saving || _cart.isEmpty) return;
        if (!(_formKey.currentState?.validate() ?? false)) return;
        final paymentError = _paymentError(_cart.total);
                if (paymentError != null) {
                  _showMessage(paymentError, error: true);
                  return;
                }
                await _ensureReceiptReset(_now);

                final receipt = _buildReceipt();
        final settings = _settings.copyWith(
          storeName: receipt.storeName,
          storeAddress: receipt.storeAddress,
          storePhone: receipt.storePhone,
        );
        final db = await _db.database;

                setState(() => _saving = true);

                try {
                  await _db.writeSettings(settings);
                  final receiptId = await saveCheckout(
                    db: db,
                    form: _checkoutForm(),
                    cart: _cart,
                  );
          final savedItems = _cart.toReceiptItems(receiptId: receiptId);

          var message = 'Struk tersimpan.';
          var hasError = false;
          if (print) {
            final template = await resolveReceiptTemplate(db, receipt);
            final bytes = await ReceiptBuilder.build(
              receipt,
              db: db,
              template: template,
              items: savedItems,
            );
            final result = await ThermalPrinter.printBytes(
              bytes,
              settings.printerMac,
              printerName: settings.printerName,
            );
            message = result.success
                ? 'Struk tersimpan dan berhasil dicetak.'
                : 'Struk tersimpan, tetapi cetak gagal. ${result.message}';
            hasError = !result.success;
          }

      if (!mounted) return;
      setState(() {
        _cart.clear();
        _lastReceiptNo = receipt.receiptNo;
        _receiptNoController.text = nextReceiptNumber(receipt.receiptNo);
                _cartFormResetKey++;
                                _customerNameController.clear();
                                                                _amountPaidController.clear();
                                                                _cashReceivedController.clear();
                                                                _paymentStatus = PaymentStatus.paid;
                                _saving = false;
                      });
                      await _refreshSummary();
                      _showMessage(message, error: hasError);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage('Gagal menyimpan transaksi: $error', error: true);
    }
  }

  Future<void> _openHistory() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
    );
  }

  Future<void> _openSettings() async {
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(builder: (_) => const SettingsHubScreen()),
      );
      if (!mounted) return;
      await _refreshFromSettings();
      await _refreshSummary();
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

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon),
                  const SizedBox(width: 8),
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  Widget _totalCard(int total) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text('Total belanja',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          Text(
            formatRupiah(total),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _paymentCard(int total) {
    final error = _paymentError(total);
        final paid = _paymentStatus == PaymentStatus.paid
            ? total
            : (_amountPaidValue ?? 0);
        final remaining = (total - paid).clamp(0, total);
        final cashReceived =
            _paymentStatus == PaymentStatus.paid ? _cashReceivedValue : null;
        final disabled = _saving || _cart.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pembayaran',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        SegmentedButton<PaymentStatus>(
          segments: const [
            ButtonSegment(value: PaymentStatus.paid, label: Text('Lunas')),
            ButtonSegment(
              value: PaymentStatus.partial,
              label: Text('Bayar Sebagian'),
            ),
            ButtonSegment(
              value: PaymentStatus.unpaid,
              label: Text('Bayar Nanti'),
            ),
          ],
          selected: {_paymentStatus},
          onSelectionChanged: disabled
                        ? null
                        : (values) {
                            if (values.isEmpty) return;
                            setState(() {
                              _paymentStatus = values.first;
                              if (values.first != PaymentStatus.paid) {
                                _cashReceivedController.clear();
                              }
                            });
                          },
        ),
        const SizedBox(height: 12),
        if (_paymentStatus != PaymentStatus.paid) ...[
          TextFormField(
            controller: _customerNameController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Nama Pelanggan',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) {
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 12),
        ],
        if (_paymentStatus == PaymentStatus.partial) ...[
                  TextFormField(
                    controller: _amountPaidController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Jumlah Dibayar',
                      prefixText: 'Rp ',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) {
                      if (mounted) setState(() {});
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                if (_paymentStatus == PaymentStatus.paid) ...[
                  TextFormField(
                    controller: _cashReceivedController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Uang Diterima (Rp)',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) {
                      if (mounted) setState(() {});
                    },
                  ),
                  const SizedBox(height: 8),
                  if (cashReceived != null && cashReceived > total)
                    Text(
                      'Kembalian: ${formatRupiah(cashReceived - total)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  if (cashReceived != null && cashReceived > 0 && cashReceived <= total)
                    const Text('Kembalian: Rp 0'),
                ],
                Text(
                  _paymentStatus == PaymentStatus.paid
                      ? 'Status: Lunas — sisa Rp 0'
                      : 'Sisa: ${formatRupiah(remaining)}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }

  String _formatDateTime(DateTime value) {
    return '${_two(value.day)}/${_two(value.month)}/${value.year} '
        '${_two(value.hour)}:${_two(value.minute)}:${_two(value.second)}';
  }

  String _formatDate(DateTime value) {
    return '${_two(value.day)}/${_two(value.month)}/${value.year}';
  }

  String _formatTime(DateTime value) {
    return '${_two(value.hour)}:${_two(value.minute)}';
  }

  String _two(int value) => value.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final canSubmit = !_saving && !_cart.isEmpty && _paymentError(_cart.total) == null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Struk Bensin Eceran'),
        actions: [
          IconButton(
            onPressed: _openHistory,
            tooltip: 'Riwayat',
            icon: const Icon(Icons.receipt_long),
          ),
          IconButton(
            onPressed: _openSettings,
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _section(
              title: 'Header Toko',
              icon: Icons.store,
              children: [
                TextFormField(
                  controller: _storeNameController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Nama Toko',
                    hintText: 'SPBU MINI 47-42100',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama toko wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _storeAddressController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Alamat',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _storePhoneController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'No Telepon',
                    hintText: '083190009000',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            _section(
                          title: 'Ringkasan Hari Ini',
                          icon: Icons.today,
                          children: [
                            TodaySummaryCards(summary: _todaySummary),
                          ],
                        ),
                        _section(
                          title: 'Tanggal & Jam',
                          icon: Icons.schedule,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _useCurrentTime,
                  onChanged: (value) {
                    setState(() {
                      _useCurrentTime = value;
                      if (value) {
                        _selectedDateTime = DateTime.now();
                        _now = DateTime.now();
                        _startTicker();
                      } else {
                        _ticker?.cancel();
                      }
                    });
                  },
                  title: const Text('Gunakan Waktu Saat Ini (Otomatis)'),
                  subtitle: const Text(
                    'Jika dimatikan, pilih tanggal dan jam secara manual.',
                  ),
                ),
                if (_useCurrentTime) ...[
                  Text(
                    'Waktu tercetak: ${_formatDateTime(_now)}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                if (!_useCurrentTime) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today),
                    title: const Text('Tanggal'),
                    subtitle: Text(_formatDate(_selectedDateTime)),
                    trailing: TextButton(
                      onPressed: _pickDate,
                      child: const Text('Pilih'),
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.access_time),
                    title: const Text('Jam'),
                    subtitle: Text(_formatTime(_selectedDateTime)),
                    trailing: TextButton(
                      onPressed: _pickTime,
                      child: const Text('Pilih'),
                    ),
                  ),
                ],
              ],
            ),
            _section(
              title: 'Transaksi',
              icon: Icons.local_gas_station,
              children: [
                TextFormField(
                  controller: _receiptNoController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Receipt No',
                    helperText: 'Otomatis nomor urut; bisa diubah manual.',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Receipt No wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _pumpController,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                                      labelText: _labels.pump,
                                      border: const OutlineInputBorder(),
                                                        ),
                                                        validator: (value) {
                                                          if (value == null || value.trim().isEmpty) {
                                                            return 'Pump No wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  // ignore: deprecated_member_use
                  value: _isCustomGrade ? '__other__' : _selectedGrade,
                  decoration: const InputDecoration(
                    labelText: 'Grade',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'PERTALITE', child: Text('PERTALITE')),
                    DropdownMenuItem(value: 'PERTAMAX', child: Text('PERTAMAX')),
                    DropdownMenuItem(value: 'DEX', child: Text('DEX')),
                    DropdownMenuItem(
                      value: '__other__',
                      child: Text('Lainnya...'),
                    ),
                  ],
                  validator: (value) {
                    if (_isCustomGrade) {
                      return _customGradeController.text.trim().isEmpty
                          ? 'Grade tidak boleh kosong'
                          : null;
                    }
                    if (value == null) return 'Pilih grade';
                    return null;
                  },
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      if (value == '__other__') {
                        _isCustomGrade = true;
                        _selectedGrade = '__other__';
                      } else {
                        _isCustomGrade = false;
                        _selectedGrade = value;
                      }
                    });
                  },
                ),
                if (_isCustomGrade) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _customGradeController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Grade lainnya',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _vehicleController,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                                      labelText: _labels.vehicle,
                                      hintText: 'Kosongkan untuk Not Entered',
                                                                            border: const OutlineInputBorder(),
                                    ),
                                      key: const Key('vehicle-no'),
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _operatorController,
                                      textInputAction: TextInputAction.done,
                                      decoration: InputDecoration(
                                                                              labelText: _labels.operator,
                                                                              hintText: 'Kosongkan bila tidak ada',
                                                                              border: const OutlineInputBorder(),
                                                                                                                    ),
                                                                                                                    key: const Key('operator-field'),
                                    ),
              ],
            ),
            _section(
              title: 'Produk & Keranjang',
              icon: Icons.shopping_cart_outlined,
              children: [
                CartEntryForm(
                  key: ValueKey(_cartFormResetKey),
                  products: _products,
                  onAdd: _addToCart,
                  enabled: !_saving,
                ),
                const SizedBox(height: 12),
                CartView(
                  cart: _cart,
                  onRemove: _removeFromCart,
                  onClear: _clearCart,
                  busy: _saving,
                ),
                const SizedBox(height: 12),
                _totalCard(_cart.total),
                                const SizedBox(height: 12),
                                _paymentCard(_cart.total),
                                const SizedBox(height: 12),
                                CheckoutActions(
                  enabled: canSubmit,
                  busy: _saving,
                  onPreview: _preview,
                  onSave: () => _submit(print: false),
                  onPrint: () => _submit(print: true),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton(
                      onPressed: _saving ? null : _fillExample,
                      child: const Text('Isi contoh'),
                    ),
                    const SizedBox(width: 16),
                    TextButton(
                      onPressed: _saving ? null : _resetForm,
                      child: const Text('Reset'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}