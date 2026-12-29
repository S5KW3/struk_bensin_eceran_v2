import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database_helper.dart';
import '../models/app_settings.dart';
import '../models/user_labels.dart';
import '../widgets/label_settings_fields.dart';
import '../services/user_labels_store.dart';
import '../services/store_logo_store.dart';

/// Layar Toko: header toko, label struk, dan tombol simpan.
class StoreSettingsScreen extends StatefulWidget {
  const StoreSettingsScreen({super.key, this.helper, this.storeLogoStore});

  /// Database testing; production memakai singleton.
  final DatabaseHelper? helper;

  /// Penyimpan logo toko; bisa diganti di widget test.
    final StoreLogoStore? storeLogoStore;

    @override
  State<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends State<StoreSettingsScreen> {
  DatabaseHelper get _db => widget.helper ?? DatabaseHelper.instance;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

    StoreLogoStore get _logoStore =>
        widget.storeLogoStore ?? const SharedPreferencesStoreLogoStore();

    final TextEditingController _storeNameController = TextEditingController();
  final TextEditingController _storeAddressController = TextEditingController();
  final TextEditingController _storePhoneController = TextEditingController();

  UserLabels _labels = const UserLabels();
    String? _storeLogoPath;
    bool _ready = false;
    bool _saving = false;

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
        final logoPath = await _logoStore.load();
        final logoExists = logoPath != null && await File(logoPath).exists();
        if (!mounted) return;
        setState(() {
          _storeNameController.text = settings.storeName;
          _storeAddressController.text = settings.storeAddress;
          _storePhoneController.text = settings.storePhone;
          _labels = labels;
          _storeLogoPath = logoExists ? logoPath : null;
          _ready = true;
        });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final settings = AppSettings(
      storeName: _storeNameController.text.trim(),
      storeAddress: _storeAddressController.text.trim(),
      storePhone: _storePhoneController.text.trim(),
      printerMac: (await _db.readSettings()).printerMac,
      printerName: (await _db.readSettings()).printerName,
    );

    setState(() => _saving = true);
    try {
      await _db.writeSettings(settings);
      await const UserLabelsStore().save(_labels);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal menyimpan pengaturan toko: $error', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickLogo() async {
    final store = _logoStore;
    try {
      final path = await store.pick();
      if (!mounted) return;
      if (path == null) return;
      setState(() => _storeLogoPath = path);
      _showMessage('Logo toko diperbarui.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal memilih logo toko: $error', error: true);
    }
  }

  Future<void> _clearLogo() async {
    final store = _logoStore;
    try {
      await store.clear();
      if (!mounted) return;
      setState(() => _storeLogoPath = null);
      _showMessage('Logo toko dihapus.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal menghapus logo toko: $error', error: true);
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
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Toko')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Header Toko',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Label dan nama toko muncul pada struk. Simpan setelah mengubah.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 20),
                        Text(
                          'Logo Toko',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Logo tampil di Beranda. Untuk struk, tambahkan elemen '
                          '"Logo Toko" di Template Struk.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 80,
                              height: 80,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                              ),
                              child: _storeLogoPath == null
                                  ? const Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.storefront, size: 28),
                                        SizedBox(height: 6),
                                        Text(
                                          'Belum ada logo',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(fontSize: 11),
                                        ),
                                      ],
                                    )
                                  : Image.file(
                                      File(_storeLogoPath!),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.broken_image, size: 28),
                                          SizedBox(height: 6),
                                          Text(
                                            'Logo tidak dapat dimuat',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FilledButton.icon(
                                    onPressed: _pickLogo,
                                    icon: const Icon(Icons.photo_library),
                                    label: const Text('Pilih Logo Toko'),
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: _storeLogoPath == null ? null : _clearLogo,
                                      icon: const Icon(Icons.delete_outline),
                                      label: const Text('Hapus Logo'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Label Struk',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
            const SizedBox(height: 12),
            LabelSettingsFields(
              initialLabels: _labels,
              onChanged: (labels) => setState(() => _labels = labels),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan Pengaturan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}