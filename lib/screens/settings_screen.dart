import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../data/database_helper.dart';
import '../models/app_settings.dart';
import '../models/receipt.dart';
import '../models/user_labels.dart';
import '../utils/format.dart';
import '../services/receipt_builder.dart';
import '../services/store_logo_store.dart';
import '../services/receipt_template_repository.dart';
import '../services/receipt_template_resolver.dart';
import '../services/transaction_csv_exporter.dart';
import '../services/transaction_csv_writer.dart';
import '../services/build_info.dart';
import '../services/database_backup_service.dart';
import '../services/debt_repository.dart';
import '../services/database_backup_writer.dart';
import '../services/thermal_printer.dart';
import '../services/user_labels_store.dart';
import '../widgets/label_settings_fields.dart';
import '../widgets/database_backup_restore_section.dart';
import '../widgets/template_transfer_section.dart';
import '../widgets/transaction_csv_export_section.dart';
import 'template_list_screen.dart';
import 'debt_list_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final DatabaseHelper _db = DatabaseHelper.instance;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _storeNameController = TextEditingController();
  final TextEditingController _storeAddressController = TextEditingController();
  final TextEditingController _storePhoneController = TextEditingController();

    String _printerMac = '';
    String _printerName = '';
    UserLabels _labels = const UserLabels();
    bool _ready = false;
  bool _saving = false;
  bool _scanning = false;
  bool _printing = false;
  String _lastReceiptNo = '000000';
  BuildInfo _buildInfo = BuildInfo.fallback;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    _storeAddressController.dispose();
    _storePhoneController.dispose();
        super.dispose();
  }

  Future<void> _load() async {
      final settings = await _db.readSettings();
      final labels = await const UserLabelsStore().load();
      final last = await _db.lastReceiptNumber();
      BuildInfo buildInfo;
      try {
        buildInfo = await BuildInfo.load();
      } catch (_) {
        buildInfo = BuildInfo.fallback;
      }
      if (!mounted) return;
      setState(() {
        _storeNameController.text = settings.storeName;
        _storeAddressController.text = settings.storeAddress;
        _storePhoneController.text = settings.storePhone;
              _labels = labels;
              _printerMac = settings.printerMac;
        _printerName = settings.printerName;
        _lastReceiptNo = last;
        _buildInfo = buildInfo;
        _ready = true;
      });
    }

  AppSettings _settingsFromForm({String? printerMac, String? printerName}) {
    return AppSettings(
      storeName: _storeNameController.text.trim(),
      storeAddress: _storeAddressController.text.trim(),
      storePhone: _storePhoneController.text.trim(),
      printerMac: printerMac ?? _printerMac,
      printerName: printerName ?? _printerName,
    );
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final settings = _settingsFromForm();
        final labels = _labels;

        setState(() => _saving = true);
        try {
          await _db.writeSettings(settings);
          await const UserLabelsStore().save(labels);
          if (!mounted) return;
          Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal menyimpan pengaturan: $error', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _savePrinter(String mac, String name) async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _showMessage('Perbaiki form sebelum memilih printer.', error: true);
      return;
    }

    try {
      final settings = _settingsFromForm(
        printerMac: mac,
        printerName: name,
      );
      await _db.writeSettings(settings);
      if (!mounted) return;
      setState(() {
        _printerMac = mac;
        _printerName = name;
      });
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        _showMessage('Gagal menyimpan pilihan printer: $error', error: true);
      }
    }
  }

  Future<void> _openTemplateList() async {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => TemplateListScreen(database: _db.database),
        ),
      );
    }

  Future<void> _pickPrinter() async {
    if (_scanning) return;
    setState(() => _scanning = true);

    try {
      if (!await PrintBluetoothThermal.bluetoothEnabled) {
        if (!mounted) return;
        _showMessage(
          'Bluetooth belum aktif. Nyalakan Bluetooth di HP, lalu coba lagi.',
          error: true,
        );
        return;
      }

      if (!await PrintBluetoothThermal.isPermissionBluetoothGranted) {
        final statuses = await [
          Permission.bluetoothConnect,
          Permission.bluetoothScan,
        ].request();
        final granted = statuses.values.every((status) => status.isGranted);
        if (!granted) {
          if (!mounted) return;
          _showMessage(
            'Izin Bluetooth diperlukan untuk memeriksa perangkat.',
            error: true,
          );
          await openAppSettings();
          return;
        }
      }

      final devices = await PrintBluetoothThermal.pairedBluetooths;
      final paired = devices.whereType<BluetoothInfo>().toList();
      if (!mounted) return;

      if (paired.isEmpty) {
        await _showNoPrinterDialog();
        return;
      }

      final selected = await showDialog<BluetoothInfo>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pilih Printer Bluetooth'),
          content: SizedBox(
            width: 420,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: paired.length,
              itemBuilder: (context, index) {
                final device = paired[index];
                return ListTile(
                  leading: const Icon(Icons.print),
                  title: Text(
                    device.name.isEmpty ? 'Printer Bluetooth' : device.name,
                  ),
                  subtitle: Text(device.macAdress),
                  onTap: () => Navigator.pop(context, device),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
          ],
        ),
      );

      if (selected == null || !mounted) return;
      await _savePrinter(
        selected.macAdress,
        selected.name.isEmpty ? 'Printer Bluetooth' : selected.name,
      );
    } catch (error) {
      if (mounted) {
        _showMessage('Gagal membaca perangkat Bluetooth: $error', error: true);
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _showNoPrinterDialog() async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Printer Tidak Ditemukan'),
        content: const Text(
          'Pastikan printer GP-58N sudah dipasang (pair) di pengaturan '
          'Bluetooth HP. Setelah terpair, kembali ke aplikasi dan tekan '
          'Scan / Pilih Printer lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Mengerti'),
          ),
        ],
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
        _showMessage(
          'Pilih printer Bluetooth di halaman Pengaturan.',
          error: true,
        );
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
      debugPrint('[receipt] history/settings db error: $error');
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

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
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
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
                          ),
                          _section(
                            title: 'Label Struk',
                            icon: Icons.label,
                            children: [
                                                          LabelSettingsFields(
                                                            initialLabels: _labels,
                                                            onChanged: (labels) {
                                                              setState(() => _labels = labels);
                                                            },
                                                          ),
                                                        ],
                          ),
                                                    _section(
                                                      title: 'Daftar Utang',
                                                      icon: Icons.account_balance_wallet,
                                                      children: [
                                                        Text(
                                                          'Lihat transaksi belum lunas dan tandai lunas '
                                                          'saat pelanggan melakukan pembayaran penuh.',
                                                          style: Theme.of(context).textTheme.bodySmall,
                                                        ),
                                                        const SizedBox(height: 12),
                                                        SizedBox(
                                                          width: double.infinity,
                                                          child: FilledButton.icon(
                                                            onPressed: _saving
                                                                ? null
                                                                : () async {
                                                                                                                                    final navigator = Navigator.of(context);
                                                                                                                                    final db = await _db.database;
                                                                                                                                    if (!mounted) return;
                                                                                                                                    await navigator.push<void>(
                                                                      MaterialPageRoute<void>(
                                                                        builder: (_) =>
                                                                            DebtListScreen(
                                                                              repository:
                                                                                  DebtRepository(db),
                                                                            ),
                                                                      ),
                                                                    );
                                                                  },
                                                            icon: const Icon(Icons.account_balance_wallet),
                                                            label: const Text('Buka Daftar Utang'),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    _section(
                                                      title: 'Printer Thermal Bluetooth',
              icon: Icons.bluetooth,
              children: [
                Text(
                  _printerMac.isEmpty
                      ? 'Belum ada printer Bluetooth terpilih.'
                      : 'Printer: '
                          '${_printerName.isEmpty ? 'Printer' : _printerName}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (_printerMac.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(
                        'MAC: $_printerMac',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _scanning || _saving ? null : _pickPrinter,
                    icon: _scanning
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.bluetooth),
                    label: Text(
                      _scanning ? 'Mencari perangkat...' : 'Scan / Pilih Printer',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Pastikan printer GP-58N sudah dipasang (pair) di pengaturan '
                  'Bluetooth HP. Aplikasi menampilkan perangkat Bluetooth yang '
                  'sudah terpair; setelah dipasang, tekan Scan / Pilih Printer '
                  'dan pilih printer yang tersedia.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            _section(
              title: 'Template Struk',
              icon: Icons.note_alt,
              children: [
                Text(
                                  'Kelola semua template struk. Simpan variasi layout, '
                                  'ganti nama, duplikat, hapus, dan jadikan template aktif. '
                                  'Alur cetak otomatis memakai template yang aktif.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: _saving || _scanning || _printing
                                        ? null
                                        : _openTemplateList,
                                    icon: const Icon(Icons.folder_open),
                                    label: const Text('Kelola Template'),
                                  ),
                                ),
              ],
            ),
            _section(
              title: 'Ekspor & Impor Template',
              icon: Icons.file_upload,
              children: [
                Text(
                  'Ekspor semua template ke JSON di folder Download atau '
                  'impor file/teks JSON. Template hasil impor selalu non-aktif.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                TemplateTransferSection(
                  repositoryFactory: () async => ReceiptTemplateRepository(
                    await _db.database,
                  ),
                ),
              ],
            ),
            _section(
                          title: 'Backup & Restore Database',
                          icon: Icons.backup,
                          children: [
                            Text(
                                                          'Backup semua transaksi, template, produk, pengaturan, '
                                                          'label struk, dan logo ke ZIP di folder Download. '
                                                          'Restore menggantikan semua data dan menampilkan '
                                                          'ringkasan hasil.',
                                                          style: Theme.of(context).textTheme.bodySmall,
                                                        ),
                            const SizedBox(height: 12),
                            DatabaseBackupRestoreSection(
                              backup: () async {
                                                              final labels = await const UserLabelsStore().load();
                                                              final bytes = await const DatabaseBackupService()
                                                                  .buildBackupBytes(
                                                                db: await _db.database,
                                                                appVersion: _buildInfo.version,
                                                                buildNumber: _buildInfo.buildNumber,
                                                                appDocumentsPath:
                                                                                                                                    (await getApplicationDocumentsDirectory()).path,
                                                                                                                                labels: labels,
                                                                                                                                storeLogoPath:
                                                                                                                                    await loadStoreLogoPath(),
                                                                                                                              );
                                                              return DatabaseBackupWriter.writeToDownloads(
                                                                bytes,
                                                                databaseBackupFileName(),
                                                              );
                                                            },
                                                            restore: (zipPath) async {
                                                              return const DatabaseBackupService().restoreBackup(
                                                                db: await _db.database,
                                                                zipPath: zipPath,
                                                                appDocumentsPath:
                                                                    (await getApplicationDocumentsDirectory()).path,
                                                                applyLabels: (labels) =>
                                                                                                                                    const UserLabelsStore().save(labels),
                                                                                                                                applyStoreLogoPath: (path) =>
                                                                                                                                    const SharedPreferencesStoreLogoStore().save(path),
                                                                                                                              );
                                                            },
                              pickArchive: () async {
                                final file = await openFile();
                                return file?.path;
                              },
                            ),
                          ],
                        ),
                        _section(
                          title: 'Ekspor Transaksi (CSV)',
                          icon: Icons.table_view,
                          children: [
                            Text(
                              'Ekspor semua transaksi ke CSV UTF-8 BOM di folder Download.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            TransactionCsvExportSection(
                                                          fetchReceipts: () => _db.fetchReceipts(),
                                                          export: (receipts) async {
                                                            final items = await _db.fetchItemsForReceipts(
                                                              receipts
                                                                  .map((receipt) => receipt.id)
                                                                  .whereType<int>()
                                                                  .toList(),
                                                            );
                                                            return const TransactionCsvExporter(
                                                              writeFile: TransactionCsvWriter.writeToDownloads,
                                                            ).export(receipts, items);
                                                          },
                                                        ),
                          ],
                        ),
            _section(
              title: 'Nomor Receipt',
              icon: Icons.sort,
              children: [
                Text(
                  'Nomor urut terakhir: $_lastReceiptNo',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Nomor berikutnya akan diisi otomatis setelah transaksi '
                  'disimpan. Nomor dapat diubah manual di formulir.',
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan Pengaturan'),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _saving || _scanning || _printing ? null : _printExample,
              icon: const Icon(Icons.print),
              label: _printing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Cetak contoh struk'),
            ),
            const SizedBox(height: 12),
            Text(
              'Contoh: Volume 15,38 L · Unit Price Rp 13.000 · '
              'Amount Rp 200.000.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(
              _buildInfo.label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
