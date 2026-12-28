import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../data/database_helper.dart';
import '../models/receipt_template.dart';
import '../services/default_receipt_template.dart';
import '../services/receipt_template_repository.dart';
import '../services/store_logo_store.dart';
import 'template_editor_screen.dart';

/// Daftar template struk serta aksi kelola: edit, rename, duplikat,
/// hapus, dan ganti template aktif.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ganti Nama Template'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Nama template',
          border: OutlineInputBorder(),
        ),
        onSubmitted: _submit,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => _submit(_controller.text),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class TemplateListScreen extends StatefulWidget {
  const TemplateListScreen({
    super.key,
    this.database,
    this.repository,
    this.storeLogoStore,
  });

  /// Database yang sudah terbuka. Jika tidak diberikan, pakai singleton
  /// [DatabaseHelper] seperti halaman lain.
  final Future<Database>? database;

  /// Repository opsional untuk test atau penyimpanan kustom.
  final TemplateRepository? repository;

  /// Penyimpan logo toko; bisa diganti di widget test.
  final StoreLogoStore? storeLogoStore;

  @override
  State<TemplateListScreen> createState() => _TemplateListScreenState();
}

class _TemplateListScreenState extends State<TemplateListScreen> {
  late final Future<Database>? _databaseSource;
  TemplateRepository? _repository;
  List<ReceiptTemplateRecord> _templates = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _databaseSource = widget.repository == null
        ? (widget.database ?? DatabaseHelper.instance.database)
        : null;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final repository = widget.repository ??
          ReceiptTemplateRepository(await _databaseSource!);
      final templates = await repository.getAllTemplates();
      if (!mounted) return;
      setState(() {
        _repository = repository;
        _templates = templates;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat template: $error';
      });
    }
  }

  Future<void> _openEditor(ReceiptTemplateRecord record) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TemplateEditorScreen(
                  database: _databaseSource,
                  storeLogoStore:
                      widget.storeLogoStore ?? const SharedPreferencesStoreLogoStore(),
                  templateId: record.id,
                ),
      ),
    );
    if (!mounted) return;
    if (result == true) await _load();
  }

  Future<void> _rename(ReceiptTemplateRecord record) async {
    final newName = await _askName(record);
    if (newName == null || !mounted) return;

    try {
      await _repository!.renameTemplate(record.id, newName);
      await _load();
      _showMessage('Nama template diubah.');
    } catch (error) {
      _showMessage('Gagal mengubah nama template: $error', error: true);
    }
  }

  Future<String?> _askName(ReceiptTemplateRecord record) async {
    return showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(initial: record.name),
    );
  }

  Future<void> _duplicate(ReceiptTemplateRecord record) async {
    try {
      await _repository!.insertTemplate('Copy of ${record.name}', record.template);
      await _load();
      _showMessage('Template berhasil diduplikasikan.');
    } catch (error) {
      _showMessage('Gagal menduplikasikan template: $error', error: true);
    }
  }

  Future<void> _delete(ReceiptTemplateRecord record) async {
    if (record.isActive) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Template'),
        content: Text(
          'Yakin ingin menghapus "${record.name}"? Tindakan ini tidak '
          'bisa dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _repository!.deleteTemplate(record.id);
      await _load();
      _showMessage('Template dihapus.');
    } catch (error) {
      _showMessage('Gagal menghapus template: $error', error: true);
    }
  }

  Future<void> _setActive(ReceiptTemplateRecord record) async {
    if (record.isActive) return;

    try {
      await _repository!.setActiveTemplate(record.id);
      await _load();
      _showMessage('Template aktif diganti.');
    } catch (error) {
      _showMessage('Gagal mengaktifkan template: $error', error: true);
    }
  }

  Future<void> _createTemplate() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tambah Template Baru'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.create),
              title: const Text('Template Kosong'),
              subtitle: const Text('Mulai dari struktur kosong'),
              onTap: () => Navigator.pop(context, 'empty'),
            ),
            ListTile(
              leading: const Icon(Icons.content_copy),
              title: const Text('Salin Template Default'),
              subtitle: const Text('Gunakan struktur template default'),
              onTap: () => Navigator.pop(context, 'default'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
        ],
      ),
    );

    if (choice == null || !mounted) return;

    final ReceiptTemplate template;
    if (choice == 'default') {
      template = canonicalDefaultTemplate();
    } else {
      template = const ReceiptTemplate(elements: []);
    }
    final name = choice == 'default' ? 'Copy of Default' : 'Template Baru';

    try {
      await _repository!.insertTemplate(name, template);
      await _load();
      _showMessage('Template baru dibuat.');
    } catch (error) {
      _showMessage('Gagal membuat template: $error', error: true);
    }
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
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
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Template')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Template')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _load,
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Template')),
      body: _templates.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.note_alt_outlined, size: 48),
                    SizedBox(height: 12),
                    Text('Belum ada template.'),
                    SizedBox(height: 4),
                    Text(
                      'Tambahkan template baru dengan tombol di bawah.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _templates.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _buildTile(_templates[index]),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createTemplate,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Template'),
      ),
    );
  }

  Widget _buildTile(ReceiptTemplateRecord record) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          record.isActive ? Icons.check_circle : Icons.note_alt,
          color: record.isActive
              ? Theme.of(context).colorScheme.primary
              : null,
        ),
        title: Text(record.name),
        subtitle: Row(
          children: [
            Text('ID ${record.id}'),
            if (record.isActive) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Aktif',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ],
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Opsi ${record.name}',
          icon: const Icon(Icons.more_vert),
          onSelected: (value) async {
            switch (value) {
              case 'edit':
                await _openEditor(record);
              case 'rename':
                await _rename(record);
              case 'duplicate':
                await _duplicate(record);
              case 'active':
                await _setActive(record);
              case 'delete':
                await _delete(record);
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: 'edit',
              child: Text('Edit Layout'),
            ),
            const PopupMenuItem(
              value: 'rename',
              child: Text('Ganti Nama'),
            ),
            const PopupMenuItem(
              value: 'duplicate',
              child: Text('Duplikat'),
            ),
            if (!record.isActive)
              const PopupMenuItem(
                value: 'active',
                child: Text('Jadikan Aktif'),
              ),
            PopupMenuItem(
              value: 'delete',
              enabled: !record.isActive,
              child: Text(record.isActive ? 'Hapus (Aktif)' : 'Hapus'),
            ),
          ],
        ),
      ),
    );
  }
}