import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../models/receipt_reset_settings.dart';
import '../services/receipt_number_reset_store.dart';
import '../utils/receipt_no.dart';

/// Layar Nomor Resi: menampilkan nomor terakhir/berikutnya dan pengaturan
/// reset harian/bulanan.
class ReceiptNumberScreen extends StatefulWidget {
  const ReceiptNumberScreen({
    super.key,
    this.loadLastNumber,
    this.store,
    this.setLastReceiptNumber,
  });

  /// Callback uji untuk membaca nomor terakhir. Bila null, memakai
  /// [DatabaseHelper.instance].
  final Future<String> Function()? loadLastNumber;

  /// Store pengaturan reset. Bila null, memakai
  /// [ReceiptNumberResetStore] (SharedPreferences).
  final ReceiptNumberResetStore? store;

  /// Callback uji untuk menulis nomor terakhir. Bila null, memakai
  /// [DatabaseHelper.instance].
  final Future<void> Function(String)? setLastReceiptNumber;

  @override
  State<ReceiptNumberScreen> createState() => _ReceiptNumberScreenState();
}

class _ReceiptNumberScreenState extends State<ReceiptNumberScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _startController = TextEditingController();

  late final ReceiptNumberResetStore _store =
      widget.store ?? const ReceiptNumberResetStore();

  late ReceiptResetSettings _settings = ReceiptResetSettings.defaults;
  late ReceiptResetMode _mode = _settings.mode;

  String _lastReceiptNo = '000000';
  String _nextNumber = '000001';
  bool _ready = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startController.text = _settings.startNumber;
    _load();
  }

  @override
  void dispose() {
    _startController.dispose();
    super.dispose();
  }

  Future<String> _loadLastNumber() async {
      final loader = widget.loadLastNumber;
      if (loader != null) return loader();
      return DatabaseHelper.instance.lastReceiptNumber();
    }

    Future<void> _setLastReceiptNumber(String receiptNo) async {
      final setter = widget.setLastReceiptNumber;
      if (setter != null) {
        await setter(receiptNo);
        return;
      }
      await DatabaseHelper.instance.setLastReceiptNumber(receiptNo);
    }

    Future<void> _load() async {
      try {
        final last = await _loadLastNumber();
        var settings = await _store.load();
        var result = nextReceiptNumberFor(
          lastReceiptNo: last,
          settings: settings,
          now: DateTime.now(),
        );

        if (result.reset) {
          settings = result.settings;
          final previous = previousReceiptNumber(settings.startNumber);
          _lastReceiptNo = previous;
          await _setLastReceiptNumber(previous);
          await _store.save(settings);
        } else {
          _lastReceiptNo = last;
        }

        if (!mounted) return;
        setState(() {
          _settings = settings;
          _mode = settings.mode;
          _startController.text = settings.startNumber;
          _nextNumber = result.number;
          _ready = true;
          _error = null;
        });
      } catch (error) {
        if (!mounted) return;
        setState(() {
          _ready = true;
          _error = 'Gagal membaca pengaturan nomor resi: $error';
        });
      }
    }

    ReceiptResetSettings get _draftSettings => _settings.copyWith(
          mode: _mode,
          startNumber: ReceiptResetSettings.normalizeStart(_startController.text),
        );

    Future<void> _save() async {
      if (!(_formKey.currentState?.validate() ?? false)) return;
      if (_saving) return;

      setState(() => _saving = true);
      try {
        final draft = _draftSettings;
        final result = nextReceiptNumberFor(
          lastReceiptNo: _lastReceiptNo,
          settings: draft,
          now: DateTime.now(),
        );

        await _store.save(draft);
        if (result.reset) {
          final previous = previousReceiptNumber(draft.startNumber);
          _lastReceiptNo = previous;
          await _setLastReceiptNumber(previous);
        }

        if (!mounted) return;
        setState(() {
          _settings = draft;
          _nextNumber = result.number;
          _saving = false;
          _error = null;
        });
        _showMessage('Pengaturan nomor resi disimpan.');
      } catch (error) {
        if (!mounted) return;
        setState(() => _saving = false);
        _showMessage('Gagal menyimpan pengaturan: $error', error: true);
      }
    }

    Future<void> _resetNow() async {
      if (_settings.mode == ReceiptResetMode.never) {
        _showMessage(
          'Aktifkan reset harian atau bulanan sebelum mereset.',
          error: true,
        );
        return;
      }
      if (_saving) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Reset nomor resi sekarang?'),
          content: Text(
            'Nomor akan kembali ke ${_draftSettings.startNumber} dan periode '
            'reset diperbarui sekarang.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Reset sekarang'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      setState(() => _saving = true);
      try {
        final draft = _draftSettings;
        final resetSettings = draft.markReset(DateTime.now());
        final previous = previousReceiptNumber(draft.startNumber);

        await _store.save(resetSettings);
        await _setLastReceiptNumber(previous);

        if (!mounted) return;
        setState(() {
          _settings = resetSettings;
          _mode = resetSettings.mode;
          _startController.text = resetSettings.startNumber;
          _lastReceiptNo = previous;
          _nextNumber = resetSettings.startNumber;
          _saving = false;
        });
        _showMessage('Nomor resi direset ke ${resetSettings.startNumber}.');
      } catch (error) {
        if (!mounted) return;
        setState(() => _saving = false);
        _showMessage('Gagal reset nomor resi: $error', error: true);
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

    String _modeLabel(ReceiptResetMode mode) => switch (mode) {
              ReceiptResetMode.never => 'Tidak pernah (naik terus)',
              ReceiptResetMode.daily => 'Reset tiap hari',
              ReceiptResetMode.monthly => 'Reset tiap bulan',
            };

      Widget _section(
        BuildContext context, {
        required String title,
        required IconData icon,
        required List<Widget> children,
      }) {
        return Card(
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
        );
      }

      @override
      Widget build(BuildContext context) {
    return Scaffold(
          appBar: AppBar(title: const Text('Nomor Resi')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _section(
                context,
                title: 'Ringkasan',
                icon: Icons.sort,
                children: [
                  Text(
                    'Nomor terakhir: $_lastReceiptNo',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Nomor berikutnya: $_nextNumber',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Mode: ${_modeLabel(_settings.mode)}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Nilai awal: ${_settings.startNumber}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Reset terakhir: '
                    '${_settings.lastResetDate ?? 'Belum pernah'}'
                    '${_settings.lastResetMonth == null ? '' : ' (${_settings.lastResetMonth})'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _section(
                context,
                title: 'Pengaturan Reset',
                icon: Icons.refresh,
                children: [
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<ReceiptResetMode>(
                          value: _mode,
                          decoration: const InputDecoration(
                            labelText: 'Mode reset',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final mode in ReceiptResetMode.values)
                              DropdownMenuItem(
                                value: mode,
                                child: Text(_modeLabel(mode)),
                              ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _mode = value);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _startController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Nilai awal setelah reset',
                            border: OutlineInputBorder(),
                            helperText: 'Default 000001. Nilai ini dipakai saat '
                                'mode harian/bulanan reset.',
                          ),
                          validator: (value) {
                            final trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty) {
                              return 'Nilai awal wajib diisi';
                            }
                            if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
                              return 'Hanya angka';
                            }
                            if (int.tryParse(trimmed) == null ||
                                int.parse(trimmed) < 1) {
                              return 'Harus angka lebih dari 0';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Perubahan mode/nilai awal disimpan saat tekan Simpan. '
                          'Reset hanya terjadi ketika periode berubah.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _saving ? null : _save,
                            child: _saving
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Simpan Pengaturan'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _saving ||
                                    _settings.mode == ReceiptResetMode.never
                                ? null
                                : _resetNow,
                            icon: const Icon(Icons.restart_alt),
                            label: const Text('Reset sekarang'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Nomor berikutnya dihitung otomatis setelah transaksi disimpan. '
                'Nomor dapat diubah manual di formulir.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        );
      }
    }