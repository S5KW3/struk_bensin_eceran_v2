import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database_helper.dart';
import '../models/app_settings.dart';
import '../models/receipt.dart';
import '../services/receipt_builder.dart';
import '../services/receipt_template_resolver.dart';
import '../services/thermal_printer.dart';
import '../utils/format.dart';
import '../utils/receipt_no.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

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
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _vehicleController = TextEditingController();
  final TextEditingController _customGradeController = TextEditingController();

  AppSettings _settings = const AppSettings();
  DateTime _now = DateTime.now();
  DateTime _selectedDateTime = DateTime.now();
  String _lastReceiptNo = '000000';
  bool _ready = false;
  bool _saving = false;
  bool _useCurrentTime = true;
  bool _isCustomGrade = false;
  String? _selectedGrade = 'PERTALITE';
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
    _priceController.dispose();
    _amountController.dispose();
    _vehicleController.dispose();
    _customGradeController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final settings = await _db.readSettings();
    final last = await _db.lastReceiptNumber();
    if (!mounted) return;

    setState(() {
      _settings = settings;
      _storeNameController.text = settings.storeName;
      _storeAddressController.text = settings.storeAddress;
      _storePhoneController.text = settings.storePhone;
      _lastReceiptNo = last;
      _receiptNoController.text = nextReceiptNumber(last);
      _selectedDateTime = DateTime.now();
      _now = DateTime.now();
      _ready = true;
    });

    if (_useCurrentTime) _startTicker();
  }

  Future<void> _refreshFromSettings() async {
    final settings = await _db.readSettings();
    final last = await _db.lastReceiptNumber();
    if (!mounted) return;

    setState(() {
      _settings = settings;
      _storeNameController.text = settings.storeName;
      _storeAddressController.text = settings.storeAddress;
      _storePhoneController.text = settings.storePhone;
      _lastReceiptNo = last;
      _receiptNoController.text = nextReceiptNumber(last);
    });
  }

  String get _gradeValue {
    if (_isCustomGrade) return _customGradeController.text.trim();
    return _selectedGrade ?? '';
  }

  int _intFrom(String value) {
    return int.tryParse(value.replaceAll('.', '').replaceAll(' ', '')) ?? 0;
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

  void _fillExample() {
    setState(() {
      _storeNameController.text = _settings.storeName;
      _storeAddressController.text = _settings.storeAddress;
      _storePhoneController.text = _settings.storePhone;
      _receiptNoController.text = nextReceiptNumber(_lastReceiptNo);
      _pumpController.text = '01';
      _selectedGrade = 'PERTALITE';
      _isCustomGrade = false;
      _customGradeController.clear();
      _priceController.text = '13000';
      _amountController.text = '200000';
      _vehicleController.clear();
      _useCurrentTime = true;
      _selectedDateTime = DateTime.now();
      _now = DateTime.now();
    });
    _startTicker();
  }

  void _resetForm() {
    setState(() {
      _receiptNoController.text = nextReceiptNumber(_lastReceiptNo);
      _pumpController.text = '01';
      _selectedGrade = 'PERTALITE';
      _isCustomGrade = false;
      _customGradeController.clear();
      _priceController.clear();
      _amountController.clear();
      _vehicleController.clear();
      _useCurrentTime = true;
      _selectedDateTime = DateTime.now();
      _now = DateTime.now();
    });
    _startTicker();
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = _intFrom(_amountController.text);
    final unitPrice = _intFrom(_priceController.text);
    final volume = calculateVolume(amount: amount, unitPrice: unitPrice);
    final grade = _gradeValue;
    final now = _useCurrentTime ? _now : _selectedDateTime;

    if (grade.isEmpty) {
      _showMessage('Grade tidak boleh kosong.', error: true);
      return;
    }

    final receipt = Receipt(
      receiptNo: _receiptNoController.text.trim(),
      storeName: _storeNameController.text.trim(),
      storeAddress: _storeAddressController.text.trim(),
      storePhone: _storePhoneController.text.trim(),
      createdAt: now,
      pumpNo: _pumpController.text.trim(),
      grade: grade,
      volume: volume,
      unitPrice: unitPrice,
      amount: amount,
      vehicleNo: _vehicleController.text.trim(),
    );

    final settings = _settings.copyWith(
      storeName: receipt.storeName,
      storeAddress: receipt.storeAddress,
      storePhone: receipt.storePhone,
    );

    setState(() => _saving = true);

    try {
      await _db.writeSettings(settings);
      await _db.insertReceipt(receipt);

      final db = await _db.database;
            final template = await resolveReceiptTemplate(db, receipt);
            final bytes = await ReceiptBuilder.build(receipt, db: db, template: template);
      final result = await ThermalPrinter.printBytes(
        bytes,
        settings.printerMac,
        printerName: settings.printerName,
      );

      if (!mounted) return;

      setState(() {
        _settings = settings;
        _lastReceiptNo = receipt.receiptNo;
        _receiptNoController.text = nextReceiptNumber(receipt.receiptNo);
      });

      if (result.success) {
        _showMessage('Struk tersimpan dan berhasil dicetak.');
      } else {
        _showMessage(
          'Struk tersimpan, tetapi cetak gagal. ${result.message}',
          error: true,
        );
      }
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal menyimpan transaksi: $error', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openHistory() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
    );
  }

  Future<void> _openSettings() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (_) => const SettingsScreen()),
    );
    if (changed == true && mounted) {
      await _refreshFromSettings();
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

    final amount = _intFrom(_amountController.text);
    final unitPrice = _intFrom(_priceController.text);
    final volume = calculateVolume(amount: amount, unitPrice: unitPrice);
    final grade = _gradeValue;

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
                  decoration: const InputDecoration(
                    labelText: 'Pump No',
                    border: OutlineInputBorder(),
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
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Unit Price (harga per liter)',
                    prefixText: 'Rp ',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (value) {
                    if (_intFrom(value ?? '') <= 0) {
                      return 'Harga per liter harus lebih dari 0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Nominal Uang (Amount)',
                    prefixText: 'Rp ',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (value) {
                    if (_intFrom(value ?? '') <= 0) {
                      return 'Nominal harus lebih dari 0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _vehicleController,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle No',
                    hintText: 'Kosongkan untuk Not Entered',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            _section(
              title: 'Ringkasan Kalkulasi',
              icon: Icons.calculate,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('Grade')),
                    Expanded(
                      child: Text(
                        grade.isEmpty ? '-' : grade,
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(child: Text('Volume')),
                    Expanded(
                      child: Text(
                        '${formatVolume(volume)} L',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(child: Text('Nominal')),
                    Expanded(
                      child: Text(
                        formatRupiah(amount),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Volume = Nominal / Unit Price, dibulatkan 2 desimal.',
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Cetak & Simpan Struk'),
              ),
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
      ),
    );
  }
}
