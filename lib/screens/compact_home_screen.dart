import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:flutter/services.dart';

import '../data/database_helper.dart';
import '../models/app_settings.dart';
import '../models/cart.dart';
import '../models/product.dart';
import '../models/receipt.dart';
import '../models/payment_status.dart';
import '../models/receipt_reset_settings.dart';
import '../models/user_labels.dart';
import '../services/checkout_submission.dart';
import '../services/product_repository.dart';
import '../services/receipt_builder.dart';
import '../services/receipt_template_resolver.dart';
import '../services/thermal_printer.dart';
import '../services/user_labels_store.dart';
import '../services/receipt_number_reset_store.dart';
import '../services/store_logo_store.dart';
import '../utils/format.dart';
import '../utils/product_initials.dart';
import '../utils/receipt_no.dart';
import '../utils/today_summary.dart';
import '../widgets/cart_view.dart';
import '../widgets/checkout_actions.dart';
import '../widgets/today_summary_cards.dart';
import 'history_screen.dart';
import 'preview_screen.dart';
import 'settings_hub_screen.dart';
import 'store_settings_screen.dart';

/// Beranda compact ala prototipe: pilih produk, isi volume/total, keranjang,
/// pembayaran, lalu preview/simpan/cetak. Header toko dan form lama dipindah
/// ke layar Toko; grade sudah diwakili grid produk.
class CompactHomeScreen extends StatefulWidget {
  const CompactHomeScreen({
      super.key,
      this.helper,
      this.saveOverride,
      this.storeLogoStore,
    });

    final DatabaseHelper? helper;

    /// Override untuk widget test: simulasi penyimpanan tanpa DB nyata.
    /// Production memakai [saveCheckout] saat nilainya null.
    final Future<int> Function(CheckoutForm form, ReceiptCart cart)? saveOverride;

    /// Penyimpan logo toko; bisa diganti di widget test.
    final StoreLogoStore? storeLogoStore;

  @override
  State<CompactHomeScreen> createState() => _CompactHomeScreenState();
}

class _CompactHomeScreenState extends State<CompactHomeScreen> {
  DatabaseHelper _db() => widget.helper ?? DatabaseHelper.instance;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  Database? _dbInstance;

  final TextEditingController _receiptNoController = TextEditingController();
  final TextEditingController _pumpController = TextEditingController(text: '01');
  final TextEditingController _vehicleController = TextEditingController();
    final TextEditingController _operatorController = TextEditingController();
  final TextEditingController _amountPaidController = TextEditingController();
  final TextEditingController _cashReceivedController = TextEditingController();
  PaymentStatus _paymentStatus = PaymentStatus.paid;

  AppSettings _settings = const AppSettings();
    UserLabels _labels = const UserLabels();
    String? _storeLogoPath;
  DateTime _now = DateTime.now();
  DateTime _selectedDateTime = DateTime.now();
  String _lastReceiptNo = '000000';
  ReceiptResetSettings _receiptResetSettings = ReceiptResetSettings.defaults;
  final ReceiptNumberResetStore _resetStore = const ReceiptNumberResetStore();
  bool _ready = false;
  bool _saving = false;
  bool _useCurrentTime = true;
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
    _receiptNoController.dispose();
    _pumpController.dispose();
    _vehicleController.dispose();
        _operatorController.dispose();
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
    final db = _db();
    final result = nextReceiptNumberFor(
      lastReceiptNo: last,
      settings: settings,
      now: DateTime.now(),
    );
    if (result.reset) {
      _receiptResetSettings = result.settings;
      _lastReceiptNo = previousReceiptNumber(result.settings.startNumber);
      await _resetStore.save(result.settings);
      await db.setLastReceiptNumber(_lastReceiptNo);
    } else {
      _receiptResetSettings = settings;
      _lastReceiptNo = last;
    }
    return result.number;
  }

  Future<void> _load() async {
      debugPrint('load: start');
      final helper = _db();
      final db = await helper.database;
      _dbInstance = db;
      debugPrint('load: db');
      final settings = await helper.readSettings();
            debugPrint('load: settings');
            final labels = await const UserLabelsStore().load();
            debugPrint('load: labels');
            final logoPath = widget.storeLogoStore != null
                ? await widget.storeLogoStore!.load()
                : null;
            final logoExists = logoPath != null && await File(logoPath).exists();
            debugPrint('load: logo');
      final last = await helper.lastReceiptNumber();
      debugPrint('load: last');
      final resetSettings = await _resetStore.load();
      debugPrint('load: reset');
      final nextReceiptNo = await _resolveNextReceiptNumber(
        last,
        resetSettings,
      );
      final products = await ProductRepository(db).getActiveProducts();
      debugPrint('load: products');
      final receipts = await helper.fetchReceipts();
      debugPrint('load: receipts');
    if (!mounted) return;

    setState(() {
      _settings = settings;
            _labels = labels;
            _storeLogoPath = logoExists ? logoPath : null;
            _receiptNoController.text = nextReceiptNo;
            _products = products;
      _todaySummary = computeTodaySummary(receipts, DateTime.now());
      _selectedDateTime = DateTime.now();
      _now = DateTime.now();
      _ready = true;
    });
      debugPrint('load: ready');

    if (_useCurrentTime) _startTicker();
  }

  Future<void> _refreshFromSettings() async {
    final db = _db();
    final settings = await db.readSettings();
        final labels = await const UserLabelsStore().load();
        final logoPath = widget.storeLogoStore != null
            ? await widget.storeLogoStore!.load()
            : null;
        final logoExists = logoPath != null && await File(logoPath).exists();
        final last = await db.lastReceiptNumber();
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
            _storeLogoPath = logoExists ? logoPath : null;
            _receiptNoController.text = nextReceiptNo;
          });
  }

  Future<void> _ensureReceiptReset(DateTime now) async {
    final db = _db();
    final result = nextReceiptNumberFor(
      lastReceiptNo: _lastReceiptNo,
      settings: _receiptResetSettings,
      now: now,
    );
    if (!result.reset) return;

    _receiptResetSettings = result.settings;
    _lastReceiptNo = previousReceiptNumber(result.settings.startNumber);
    await _resetStore.save(result.settings);
    await db.setLastReceiptNumber(_lastReceiptNo);
    _receiptNoController.text = result.number;
  }

  Future<void> _refreshSummary() async {
    final db = _dbInstance ?? await _db().database;
    final rows = await db.query('receipts', orderBy: 'id DESC');
    final receipts = rows.map(Receipt.fromMap).toList();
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
      _vehicleController.clear();
            _operatorController.clear();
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
      final vehicleNo = _vehicleController.text.trim();
      return CheckoutForm(
        receiptNo: _receiptNoController.text.trim(),
        storeName: _settings.storeName,
        storeAddress: _settings.storeAddress,
        storePhone: _settings.storePhone,
        pumpNo: _pumpController.text.trim(),
        createdAt: _useCurrentTime ? _now : _selectedDateTime,
        vehicleNo: vehicleNo,
        operator: _operatorController.text.trim(),
        customerName: _paymentStatus == PaymentStatus.paid ? '' : vehicleNo,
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

    String? _metaError() {
    final receipt = _receiptNoController.text.trim();
    if (receipt.isEmpty) return 'Nomor resi wajib diisi';
    if (int.tryParse(receipt) == null) return 'Nomor resi harus angka';
    final pump = _pumpController.text.trim();
    if (pump.isEmpty) return 'Meja wajib diisi';
    final operator = _operatorController.text.trim();
    if (operator.isEmpty) return 'Kasir/Operator wajib diisi';
    return null;
  }

  String? _paymentError(int total) {
      if (_cart.isEmpty) return null;
      return validatePaymentValues(
        status: _paymentStatus.value,
        customerName: _vehicleController.text,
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

  Future<void> _toggleFavorite(Product product) async {
    final updated = product.copyWith(isFavorite: !product.isFavorite);
    final db = _dbInstance ?? await _db().database;
    await ProductRepository(db).updateProduct(updated);
    if (!mounted) return;
    setState(() {
      _products = [
        for (final item in _products)
          item.id == updated.id ? updated : item,
      ];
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
        final metaError = _metaError();
        if (metaError != null) {
          _formKey.currentState?.validate();
          _showMessage(metaError, error: true);
          return;
        }
        if (!(_formKey.currentState?.validate() ?? false)) return;
        final paymentError = _paymentError(_cart.total);
    if (paymentError != null) {
      _showMessage(paymentError, error: true);
      return;
    }
    await _ensureReceiptReset(_now);
        final receipt = _buildReceipt();
        final helper = _db();
        final db = await helper.database;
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
                  storeLogoPath: _storeLogoPath,
                ),
      ),
    );
  }

  Future<void> _submit({required bool print}) async {
    if (_saving || _cart.isEmpty) return;
        final metaError = _metaError();
        if (metaError != null) {
          _formKey.currentState?.validate();
          _showMessage(metaError, error: true);
          return;
        }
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
        final helper = _db();
        final db = _dbInstance ?? await helper.database;
        _dbInstance = db;

        setState(() => _saving = true);

        try {
          if (widget.saveOverride == null) {
            await helper.writeSettings(settings);
          }
      final receiptId = widget.saveOverride != null
          ? await widget.saveOverride!(_checkoutForm(), _cart)
          : await saveCheckout(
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
                  storeLogoPath: _storeLogoPath,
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
                _vehicleController.clear();
                _amountPaidController.clear();
                _cashReceivedController.clear();
        _paymentStatus = PaymentStatus.paid;
        _saving = false;
      });
      if (widget.saveOverride == null) {
        await _refreshSummary();
      }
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

  Future<void> _openStore() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
              builder: (_) => StoreSettingsScreen(
                              storeLogoStore: widget.storeLogoStore,
                              helper: widget.helper,
                            ),
            ),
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

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final canSubmit = !_saving &&
        !_cart.isEmpty &&
        _paymentError(_cart.total) == null;

    return Scaffold(
          appBar: AppBar(
            title: InkWell(
              key: const Key('app-bar-store'),
              onTap: _openStore,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  _storeLogoAvatar(
                                    size: 32,
                                    key: const Key('app-bar-store-avatar'),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 240),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _settings.storeName.isEmpty
                                                ? 'Toko'
                                                : _settings.storeName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme.titleSmall
                                                ?.copyWith(fontWeight: FontWeight.bold),
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            _settings.storeAddress.isEmpty
                                                ? 'Tap untuk mengatur toko'
                                                : _settings.storeAddress,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                                                          ),
                                                      ),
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
              padding: const EdgeInsets.all(12),
              children: [
                _metaGrid(),
                const SizedBox(height: 8),
                _summaryCard(),
                const SizedBox(height: 8),
                _CompactCartEntryForm(
                  key: ValueKey(_cartFormResetKey),
                  products: _products,
                  onAdd: _addToCart,
                  enabled: !_saving,
                  resetKey: _cartFormResetKey,
                  onToggleFavorite: _toggleFavorite,
                ),
                const SizedBox(height: 8),
                CartView(
                  cart: _cart,
                  onRemove: _removeFromCart,
                  onClear: _clearCart,
                  busy: _saving,
                ),
                const SizedBox(height: 8),
                _totalCard(_cart.total),
                const SizedBox(height: 8),
                _paymentCard(_cart.total),
                const SizedBox(height: 8),
                CheckoutActions(
                  enabled: canSubmit,
                  busy: _saving,
                  onPreview: _preview,
                  onSave: () => _submit(print: false),
                  onPrint: () => _submit(print: true),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    TextButton(
                      onPressed: _saving ? null : _resetForm,
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                _timeCard(),
              ],
            ),
          ),
        );
  }

  Widget _storeLogoAvatar({double size = 32, Key? key}) {
      final path = _storeLogoPath;
      if (path == null) {
        return Icon(
          Icons.store_outlined,
          size: size * 0.6,
          key: key,
        );
      }
      return Container(
        key: key,
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.08),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        child: Image.file(
          File(path),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Icon(
            Icons.store_outlined,
            size: size * 0.6,
          ),
        ),
      );
    }

  Widget _summaryCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ringkasan Hari Ini',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        TodaySummaryCards(summary: _todaySummary),
      ],
    );
  }

  Widget _totalCard(int total) {
    return Container(
      key: const Key('total-belanja'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Total Belanja',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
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
        final statusLabel = switch (_paymentStatus) {
          PaymentStatus.paid => 'Lunas',
          PaymentStatus.partial => 'Bayar Sebagian',
          PaymentStatus.unpaid => 'Bayar Nanti',
        };

    return Column(
      key: const Key('payment-card'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pembayaran',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<PaymentStatus>(
                    style: SegmentedButton.styleFrom(
                      textStyle: const TextStyle(fontSize: 11),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
                    ),
                    segments: const [
                      ButtonSegment(
                        value: PaymentStatus.paid,
                        label: Text(
                          'Lunas',
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                      ButtonSegment(
                        value: PaymentStatus.partial,
                        label: Text(
                          'Bayar Sebagian',
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                      ButtonSegment(
                        value: PaymentStatus.unpaid,
                        label: Text(
                          'Bayar Nanti',
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ],
                    selected: {_paymentStatus},
                    onSelectionChanged: _saving || _cart.isEmpty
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
                ),
        const SizedBox(height: 12),
                TextFormField(
                  key: const Key('vehicle-field'),
                  controller: _vehicleController,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: _labels.vehicle,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) {
                    if (mounted) setState(() {});
                  },
                ),
                const SizedBox(height: 12),
                if (_paymentStatus == PaymentStatus.partial) ...[
          TextFormField(
            key: const Key('amount-paid'),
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
            key: const Key('cash-received'),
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
                  'Status: $statusLabel — sisa ${formatRupiah(remaining)}',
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

  Widget _timeCard() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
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
              title: const Text('Waktu otomatis'),
              subtitle: Text(
                _useCurrentTime
                    ? 'Waktu tercetak: ${_formatDateTime(_now)}'
                    : 'Matikan untuk memilih tanggal dan jam manual.',
              ),
            ),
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
      ),
    );
  }

  Widget _metaGrid() {
      return Column(
        key: const Key('meta-grid'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: const Key('meta-receipt-no'),
                  controller: _receiptNoController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Nomor Resi',
                    hintText: 'Otomatis',
                    border: const OutlineInputBorder(),
                                        floatingLabelBehavior: FloatingLabelBehavior.always,
                                        isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                    ),
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return 'Nomor resi wajib diisi';
                    if (int.tryParse(text) == null) {
                      return 'Nomor resi harus angka';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextFormField(
                  key: const Key('meta-pump'),
                  controller: _pumpController,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: _labels.pump,
                    border: const OutlineInputBorder(),
                                        floatingLabelBehavior: FloatingLabelBehavior.always,
                                        isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Meja wajib diisi';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextFormField(
                  key: const Key('meta-operator'),
                  controller: _operatorController,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: _labels.operator,
                    border: const OutlineInputBorder(),
                                        floatingLabelBehavior: FloatingLabelBehavior.always,
                                        isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Kasir wajib diisi';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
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
}

enum _ProductViewMode { grid, list }

enum _ProductSortMode { name, favorites, priceAsc, priceDesc }

class _CompactCartEntryForm extends StatefulWidget {
  const _CompactCartEntryForm({
    super.key,
    required this.products,
    required this.onAdd,
    required this.enabled,
    required this.resetKey,
    required this.onToggleFavorite,
  });

  final List<Product> products;
  final ValueChanged<CartItem> onAdd;
  final bool enabled;
  final int resetKey;
  final Future<void> Function(Product product) onToggleFavorite;

  @override
  State<_CompactCartEntryForm> createState() => _CompactCartEntryFormState();
}

class _CompactCartEntryFormState extends State<_CompactCartEntryForm> {
  final TextEditingController _volumeController = TextEditingController();
  final TextEditingController _totalController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  Product? _selected;
  String _query = '';
  String _category = 'Semua';
  _ProductSortMode _sort = _ProductSortMode.name;
  _ProductViewMode _view = _ProductViewMode.grid;

  @override
  void initState() {
    super.initState();
    if (widget.products.isNotEmpty) {
      _selected = widget.products.first;
    }
  }

  @override
  void didUpdateWidget(covariant _CompactCartEntryForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selected == null && widget.products.isNotEmpty) {
      _selected = widget.products.first;
    }
    if (widget.resetKey != oldWidget.resetKey) {
      _volumeController.clear();
      _totalController.clear();
      if (widget.products.isNotEmpty) {
        _selected = widget.products.first;
      } else {
        _selected = null;
      }
    }
    if (_selected != null) {
      final visibleIds = _visibleProducts.map((product) => product.id).toSet();
      if (!visibleIds.contains(_selected!.id)) {
        _selected = _visibleProducts.isEmpty ? null : _visibleProducts.first;
      }
    }
  }

  @override
  void dispose() {
    _volumeController.dispose();
    _totalController.dispose();
    super.dispose();
  }

  double? get _volumeValue => _parseVolume(_volumeController.text);

  int? get _totalValue => int.tryParse(_totalController.text.trim());

  Product? get _currentProduct {
    if (_selected != null) return _selected;
    return widget.products.isEmpty ? null : widget.products.first;
  }

  bool get _canAdd {
    final volume = _volumeValue;
    final total = _totalValue;
    return widget.enabled &&
        _currentProduct != null &&
        ((volume != null && volume > 0) || (total != null && total > 0));
  }

  static double? _parseVolume(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    if (normalized.contains('.')) {
      final parts = normalized.split('.');
      if (parts.length > 2) return null;
    }
    return double.tryParse(normalized);
  }

  void _select(Product product) {
    setState(() {
      _selected = product;
      _volumeController.clear();
      _totalController.clear();
    });
  }

  void _add() {
    if (!_canAdd) return;
    final product = _currentProduct;
    if (product == null) return;

    final volume = _volumeValue;
    final total = _totalValue;
    final unitPrice = product.price;
    double quantity;
    int subtotal;

    if (volume != null && volume > 0 && total != null && total > 0) {
      quantity = volume;
      subtotal = total;
    } else if (total != null && total > 0) {
      quantity = total / unitPrice;
      subtotal = total;
    } else if (volume != null && volume > 0) {
      quantity = volume;
      subtotal = (volume * unitPrice).round();
    } else {
      return;
    }

    if (quantity <= 0 || subtotal <= 0) return;

    widget.onAdd(
      CartItem(
        productId: product.id!,
        productName: product.name,
        unit: product.unit,
        unitPrice: unitPrice,
        quantity: quantity,
        subtotal: subtotal,
      ),
    );
    setState(() {
      _volumeController.clear();
      _totalController.clear();
    });
  }

  List<Product> get _visibleProducts {
    final query = _query.trim().toLowerCase();
    var items = widget.products
        .where((product) => product.name.toLowerCase().contains(query))
        .toList();

    if (_category == '★ Favorit') {
      items = items.where((product) => product.isFavorite).toList();
    } else if (_category != 'Semua') {
      items = items.where((product) => product.category == _category).toList();
    }

    switch (_sort) {
      case _ProductSortMode.name:
        items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case _ProductSortMode.favorites:
        items.sort((a, b) {
          final byFavorite = (b.isFavorite ? 1 : 0).compareTo(a.isFavorite ? 1 : 0);
          return byFavorite != 0
              ? byFavorite
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        break;
      case _ProductSortMode.priceAsc:
        items.sort((a, b) =>
            a.price != b.price ? a.price.compareTo(b.price) : a.name.compareTo(b.name));
        break;
      case _ProductSortMode.priceDesc:
        items.sort((a, b) =>
            a.price != b.price ? b.price.compareTo(a.price) : a.name.compareTo(b.name));
        break;
    }
    return items;
  }

  List<String> get _categories {
    final categories = widget.products
        .map((product) => product.category)
        .whereType<String>()
        .where((category) => category.isNotEmpty)
        .toList()
      ..sort();
    return ['Semua', '★ Favorit', ...categories];
  }

  void _ensureSelection() {
    if (_selected == null) {
      if (_visibleProducts.isNotEmpty) _selected = _visibleProducts.first;
      return;
    }
    if (_visibleProducts.any((product) => product.id == _selected!.id)) return;
    _selected = _visibleProducts.isEmpty ? null : _visibleProducts.first;
  }

  void _setQuery(String value) {
    _query = value;
    _ensureSelection();
    setState(() {});
  }

  void _setCategory(String value) {
    _category = value;
    _ensureSelection();
    setState(() {});
  }

  void _setSort(_ProductSortMode value) {
    _sort = value;
    setState(() {});
  }

  void _setView(_ProductViewMode value) {
    _view = value;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pilih produk',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('product-search'),
          controller: _searchController,
          onChanged: _setQuery,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Cari produk...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    key: const Key('product-search-clear'),
                    tooltip: 'Bersihkan pencarian',
                    onPressed: () {
                      _searchController.clear();
                      _setQuery('');
                    },
                    icon: const Icon(Icons.clear),
                  ),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 42,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final category in _categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(category),
                      selected: _category == category,
                      selectedColor: category == '★ Favorit' &&
                              _category == category
                          ? const Color(0xFFFFF0CC)
                          : Theme.of(context).colorScheme.primaryContainer,
                      checkmarkColor: Colors.green.shade900,
                      onSelected: (_) => _setCategory(category),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: SizedBox(
                height: 40,
                child: SegmentedButton<_ProductViewMode>(
                  key: const Key('product-view-toggle'),
                  style: SegmentedButton.styleFrom(
                    textStyle: const TextStyle(fontSize: 11),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  segments: const [
                    ButtonSegment(
                      value: _ProductViewMode.grid,
                      label: Text('Grid'),
                    ),
                    ButtonSegment(
                      value: _ProductViewMode.list,
                      label: Text('List'),
                    ),
                  ],
                  selected: {_view},
                  onSelectionChanged: widget.enabled
                      ? (values) {
                          if (values.isEmpty) return;
                          _setView(values.first);
                        }
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: DropdownButton<_ProductSortMode>(
                key: const Key('product-sort'),
                value: _sort,
                isExpanded: true,
                isDense: true,
                items: [
                  DropdownMenuItem(
                    value: _ProductSortMode.name,
                    child: Text('Nama A–Z',
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
                  DropdownMenuItem(
                    value: _ProductSortMode.favorites,
                    child: Text('Favorit dulu',
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
                  DropdownMenuItem(
                    value: _ProductSortMode.priceAsc,
                    child: Text('Termurah',
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
                  DropdownMenuItem(
                    value: _ProductSortMode.priceDesc,
                    child: Text('Termahal',
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
                ],
                onChanged: widget.enabled
                    ? (value) {
                        if (value != null) _setSort(value);
                      }
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (widget.products.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Belum ada produk aktif. Tambah produk di Pengaturan → Produk.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        else if (_visibleProducts.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Tidak ada produk yang cocok.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        else if (_view == _ProductViewMode.grid)
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1.05,
            children: [
              for (final product in _visibleProducts)
                _ProductCard(
                  product: product,
                  selected: _selected?.id == product.id,
                  enabled: widget.enabled,
                  onTap: () => _select(product),
                  onToggleFavorite: widget.onToggleFavorite,
                ),
            ],
          )
        else
          Column(
            children: [
              for (final product in _visibleProducts)
                _ProductListTile(
                  product: product,
                  selected: _selected?.id == product.id,
                  enabled: widget.enabled,
                  onTap: () => _select(product),
                  onToggleFavorite: widget.onToggleFavorite,
                ),
            ],
          ),
        if (_selected != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: const Key('cart-volume'),
                  controller: _volumeController,
                  onChanged: (_) {
                    if (mounted) setState(() {});
                  },
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: false,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: InputDecoration(
                    labelText: 'Volume',
                    suffixText: _selected?.unit,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  key: const Key('cart-total'),
                  controller: _totalController,
                  onChanged: (_) {
                    if (mounted) setState(() {});
                  },
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Total bayar',
                    prefixText: 'Rp ',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Isi volume atau total (salah satu cukup). '
            'Jika keduanya diisi, total dipakai sebagai nominal.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('add-to-cart'),
              onPressed: _canAdd ? _add : null,
              icon: const Icon(Icons.add),
              label: const Text('Tambah ke Keranjang'),
            ),
          ),
        ],
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.selected,
    required this.enabled,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final Product product;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final Future<void> Function(Product product) onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 90;
        final initialSize = compact ? 30.0 : 42.0;
        final nameStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: compact ? 9 : 11,
        );
        final priceStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: compact ? 9 : null,
        );
        return Card(
          key: const Key('product-grid-item'),
          margin: EdgeInsets.zero,
          color: selected ? scheme.primaryContainer : null,
          child: Stack(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: enabled ? onTap : null,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: initialSize,
                        height: initialSize,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD8F0E4),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          productInitials(product.name),
                          style: TextStyle(
                            color: const Color(0xFF0B5E3B),
                            fontSize: compact ? 10 : 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 2 : 4),
                      Text(
                        product.name,
                        maxLines: compact ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: nameStyle,
                      ),
                      if (!compact &&
                          product.category != null &&
                          product.category!.isNotEmpty)
                        Text(
                          product.category!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontSize: 9),
                        ),
                      Text(
                        formatRupiah(product.price),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: priceStyle,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 2,
                right: 2,
                child: IconButton(
                  tooltip: product.isFavorite ? 'Hapus favorit' : 'Favoritkan',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  iconSize: 18,
                  icon: Icon(
                    product.isFavorite ? Icons.star : Icons.star_border,
                    color: product.isFavorite
                        ? const Color(0xFFF5B73C)
                        : scheme.onSurfaceVariant,
                  ),
                  onPressed: enabled
                      ? () => onToggleFavorite(product)
                      : null,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

}

class _ProductListTile extends StatelessWidget {
  const _ProductListTile({
    required this.product,
    required this.selected,
    required this.enabled,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final Product product;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final Future<void> Function(Product product) onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: const Key('product-list-item'),
      margin: const EdgeInsets.only(bottom: 6),
      color: selected ? scheme.primaryContainer : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: Color(0xFFD8F0E4),
                  borderRadius: BorderRadius.all(Radius.circular(6)),
                ),
                alignment: Alignment.center,
                child: Text(
                  productInitials(product.name),
                  style: const TextStyle(
                    color: Color(0xFF0B5E3B),
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      '${product.category ?? 'Tanpa kategori'} · '
                      '${product.unit} ${formatRupiah(product.price)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: product.isFavorite ? 'Hapus favorit' : 'Favoritkan',
                icon: Icon(
                  product.isFavorite ? Icons.star : Icons.star_border,
                  color: product.isFavorite
                      ? const Color(0xFFF5B73C)
                      : scheme.onSurfaceVariant,
                ),
                onPressed: enabled
                    ? () => onToggleFavorite(product)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
