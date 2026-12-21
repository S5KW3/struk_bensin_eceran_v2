import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../data/database_helper.dart';
import '../models/app_settings.dart';

/// Layar Printer: status dan pemilihan printer Bluetooth.
class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  final DatabaseHelper _db = DatabaseHelper.instance;
  String _printerMac = '';
  String _printerName = '';
  bool _ready = false;
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final settings = await _db.readSettings();
    if (!mounted) return;
    setState(() {
      _printerMac = settings.printerMac;
      _printerName = settings.printerName;
      _ready = true;
    });
  }

  Future<void> _savePrinter(String mac, String name) async {
    final settings = await _db.readSettings();
    final updated = AppSettings(
      storeName: settings.storeName,
      storeAddress: settings.storeAddress,
      storePhone: settings.storePhone,
      printerMac: mac,
      printerName: name,
    );
    await _db.writeSettings(updated);
    if (!mounted) return;
    setState(() {
      _printerMac = mac;
      _printerName = name;
    });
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

    return Scaffold(
      appBar: AppBar(title: const Text('Printer')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Printer Terpilih',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  if (_printerMac.isEmpty)
                    const Text('Belum ada printer dipilih')
                  else
                    Text(
                      '$_printerName\n$_printerMac',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _scanning ? null : _pickPrinter,
                      icon: const Icon(Icons.bluetooth_searching),
                      label: Text(_scanning ? 'Mencari...' : 'Scan / Pilih Printer'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Pastikan printer GP-58N dipasang (pair) di pengaturan Bluetooth HP. '
            'Jika printer tidak muncul, aktifkan Bluetooth dan izin lokasi/bluetooth '
            'di HP, lalu coba lagi.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}