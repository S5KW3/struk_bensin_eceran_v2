import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../data/database_helper.dart';
import '../models/multi_column.dart';
import '../models/receipt_template.dart';
import '../models/template_editor_state.dart';
import '../services/logo_image_store.dart';
import '../services/receipt_template_repository.dart';
import '../services/store_logo_store.dart';
import '../widgets/image_element_editor_sheet.dart';
import '../widgets/multi_column_editor_sheet.dart';
import '../widgets/signature_line_editor_sheet.dart';
import '../widgets/template_element_editor_sheet.dart';
import 'preview_screen.dart';

/// Editor template aktif (single template MVP).
///
/// Elemen text/divider/spacer/qrcode/image bisa ditambah dan diedit. Image
/// disimpan otomatis ke folder dokumen aplikasi. Barcode tetap dimuat bila
/// ada di database, tetapi tidak dapat diedit dan akan menggagalkan validasi
/// simpan.
class TemplateEditorScreen extends StatefulWidget {
  const TemplateEditorScreen({
    super.key,
    this.database,
        this.imageStore,
        this.storeLogoStore,
        this.templateId,
      });

      /// Database yang sudah terbuka. Jika tidak diberikan, pakai singleton
      /// [DatabaseHelper] seperti halaman pengaturan lain.
      final Future<Database>? database;

      /// Penyimpan gambar; bisa diganti di widget test.
      final LogoImageStore? imageStore;

      /// Penyimpan logo toko; bisa diganti di widget test.
      final StoreLogoStore? storeLogoStore;

  /// Jika diisi, editor membuka dan menyimpan template dengan id ini.
  /// Jika null, editor membuka template aktif seperti sebelumnya.
  final int? templateId;

  @override
  State<TemplateEditorScreen> createState() => _TemplateEditorScreenState();
}

class _TemplateEditorScreenState extends State<TemplateEditorScreen> {
  late Future<Database> _databaseSource;
  late final LogoImageStore _imageStore;
  ReceiptTemplateRepository? _repository;
  TemplateEditorState? _state;
    String? _templateName;
    String? _savedSignature;
  bool _loading = true;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _databaseSource = widget.database ?? DatabaseHelper.instance.database;
    _imageStore = widget.imageStore ?? AppLogoImageStore();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final database = await _databaseSource;
            final repository = ReceiptTemplateRepository(database);
            final records = await repository.getAllTemplates();

            ReceiptTemplateRecord? record;
            if (widget.templateId != null) {
              for (final candidate in records) {
                if (candidate.id == widget.templateId) {
                  record = candidate;
                  break;
                }
              }
              if (record == null) {
                if (!mounted) return;
                setState(() {
                  _loading = false;
                  _error = 'Template tidak ditemukan.';
                });
                return;
              }
            } else {
              for (final candidate in records) {
                if (candidate.isActive) {
                  record = candidate;
                  break;
                }
              }
              if (record == null) {
                if (!mounted) return;
                setState(() {
                  _loading = false;
                  _error = 'Template aktif tidak ditemukan. Aktifkan template dulu.';
                });
                return;
              }
            }

            final selected = record;
            final state = TemplateEditorState(
              activeTemplateId: selected.id,
              template: selected.template,
            );
            if (!mounted) return;
            setState(() {
              _repository = repository;
              _state = state;
              _templateName = selected.name;
              _savedSignature = _signature(state);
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

  String _signature(TemplateEditorState state) =>
        jsonEncode(state.currentTemplate.toJson());

    String get _appBarTitle {
      final name = _templateName;
      if (widget.templateId == null || name == null || name.isEmpty) {
        return 'Edit Template';
      }
      return 'Edit: $name';
    }

  bool get _hasUnsavedChanges {
    final state = _state;
    final saved = _savedSignature;
    if (state == null || saved == null) return false;
    return _signature(state) != saved;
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

  Future<bool> _save() async {
    final state = _state;
    if (state == null || _saving) return false;

    final validation = _validateForSave(state);
    if (validation != null) {
      _showMessage(validation, error: true);
      return false;
    }

    final repository = _repository;
    if (repository == null) return false;

    setState(() => _saving = true);
    try {
      await repository.updateTemplate(state.activeTemplateId, state.currentTemplate);
      if (!mounted) return false;
      setState(() {
        _savedSignature = _signature(state);
        _saving = false;
      });
      _showMessage('Template disimpan.');
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(() => _saving = false);
      _showMessage('Gagal menyimpan template: $error', error: true);
      return false;
    }
  }

  String? _validateForSave(TemplateEditorState state) {
    if (state.isEmpty) {
      return 'Template masih kosong. Tambahkan minimal satu elemen.';
    }

    for (var index = 0; index < state.elementCount; index++) {
      final element = state.elements[index];
      final label = 'Elemen ke-${index + 1}';

      if (element is TextElement) {
        if (element.content.trim().isEmpty) {
          return '$label (text) tidak boleh kosong.';
        }
      } else if (element is DividerElement) {
        // Divider kosong berarti garis penuh sesuai parser.
      } else if (element is SpacerElement) {
        final lines = int.tryParse(element.content.trim());
        if (lines == null || lines < 0) {
          return '$label (spacer) harus berisi angka >= 0.';
        }
      } else if (element is QrCodeElement) {
        if (element.content.trim().isEmpty) {
          return '$label (QR) tidak boleh kosong.';
        }
      } else if (element is ImageElement) {
                    if (element.path.trim().isEmpty) {
                      return '$label (image) path gambar tidak boleh kosong.';
                    }
                  } else if (element is StoreLogoElement) {
                    // Logo dibaca dari preferensi Toko, bukan path di template.
                  } else if (element is MultiColumnElement) {
              if (element.columns.length != 2 && element.columns.length != 3) {
                return '$label (row) harus 2 atau 3 kolom.';
              }
              if (element.columns.any((column) => column.text.trim().isEmpty)) {
                return '$label (row) kolom tidak boleh kosong.';
              }
            } else if (element is SignatureLineElement) {
                          if (element.label.trim().isEmpty) {
                            return '$label (signature) label tidak boleh kosong.';
                          }
                          if (element.width <= 0) {
                            return '$label (signature) panjang garis harus lebih dari 0.';
                          }
                        } else if (element is BarcodeElement) {
                          return 'Elemen barcode tidak didukung oleh editor.';
                        }
          }
          return null;
        }

  void _addElement(TemplateElementType type) {
      final state = _state;
      if (state == null) return;
      if (state.isFull) {
        _showMessage('Maksimum 50 elemen.');
        return;
      }
      if (!state.addElement(type)) return;
      setState(() {});
    }

    Future<void> _addImageFromPicker() async {
        final state = _state;
        if (state == null || state.isFull) return;
        try {
          final element = await _imageStore.pickImage();
          if (!mounted || element == null || !identical(_state, state)) return;
          if (!state.addElement(TemplateElementType.image)) return;
          final index = state.elementCount - 1;
          if (!state.updateElement(index, element)) return;
          setState(() {});
        } catch (error) {
          if (mounted) _showMessage('Gagal menyimpan gambar: $error', error: true);
        }
      }

      Future<void> _openMultiColumnEditor({required int columnCount}) async {
        final state = _state;
        if (state == null || state.isFull) return;

        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (context) => SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            child: MultiColumnEditorSheet(
              columnCount: columnCount,
              onSaved: (columns) {
                final current = _state;
                if (current == null || current.isFull) return;
                final element = MultiColumnElement(columns);
                final type = columnCount == 2
                    ? TemplateElementType.row2
                    : TemplateElementType.row3;
                if (!current.addElement(type)) return;
                final index = current.elementCount - 1;
                if (!current.updateElement(index, element)) return;
                setState(() {});
              },
            ),
          ),
        );
      }

  void _removeElement(int index) {
    final state = _state;
    if (state == null) return;
    if (!state.removeElement(index)) return;
    setState(() {});
  }

  void _moveElement(int index, int delta) {
    final state = _state;
    if (state == null) return;
    final moved = delta < 0 ? state.moveUp(index) : state.moveDown(index);
    if (!moved) return;
    setState(() {});
  }

  Future<void> _openAddSheet() async {
    final state = _state;
    if (state == null) return;
    if (state.isFull) {
      _showMessage('Maksimum 50 elemen.');
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tambah Elemen',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount =
                      constraints.maxWidth >= 380 ? 2 : 1;
                  final options = <({
                    IconData icon,
                    String title,
                    String subtitle,
                    VoidCallback action,
                  })>[
                    (
                      icon: Icons.text_fields,
                      title: 'Baris 1 kolom',
                      subtitle: 'Teks atau placeholder',
                      action: () => _addElement(TemplateElementType.text),
                    ),
                    (
                      icon: Icons.horizontal_rule,
                      title: 'Divider',
                      subtitle: 'Garis pembatas',
                      action: () => _addElement(TemplateElementType.divider),
                    ),
                    (
                      icon: Icons.drag_handle,
                      title: 'Spacer',
                      subtitle: 'Jeda baris',
                      action: () => _addElement(TemplateElementType.spacer),
                    ),
                    (
                                          icon: Icons.qr_code_2,
                                          title: 'QR Code',
                                          subtitle: 'Payload QR',
                                          action: () => _addElement(TemplateElementType.qrcode),
                                        ),
                                        (
                                          icon: Icons.storefront,
                                          title: 'Logo Toko',
                                          subtitle: 'Logo dari layar Toko',
                                          action: () => _addElement(TemplateElementType.storeLogo),
                                        ),
                    (
                                          icon: Icons.image,
                                          title: 'Gambar / Logo',
                                          subtitle: 'Pilih dari galeri, disimpan otomatis',
                                          action: () => _addImageFromPicker(),
                                        ),
                                        (
                                          icon: Icons.edit_note,
                                          title: 'Tanda Tangan',
                                          subtitle: 'Area tanda tangan utang/piutang',
                                          action: () => _addElement(TemplateElementType.signatureLine),
                                        ),
                                        (
                                          icon: Icons.view_column,
                                          title: 'Baris 2 kolom berdampingan',
                      subtitle: 'Teks atau placeholder',
                      action: () =>
                          _openMultiColumnEditor(columnCount: 2),
                    ),
                    (
                      icon: Icons.view_column,
                      title: 'Baris 3 kolom berdampingan',
                      subtitle: 'Teks atau placeholder',
                      action: () =>
                          _openMultiColumnEditor(columnCount: 3),
                    ),
                  ];

                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 8,
                      mainAxisExtent: 76,
                    ),
                    itemCount: options.length +
                        (crossAxisCount == 2 ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= options.length) {
                        return const SizedBox.shrink();
                      }
                      final option = options[index];
                      return InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          option.action();
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(option.icon),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      option.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          Theme.of(context).textTheme.titleSmall,
                                    ),
                                    Text(
                                      option.subtitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _editElement(int index) {
    final state = _state;
    if (state == null) return;
    final element = state.elements[index];

            if (element is SignatureLineElement) {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (context) => SingleChildScrollView(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                  ),
                  child: SignatureLineEditorSheet(
                    element: element,
                    onSaved: (updated) {
                      final current = _state;
                      if (current == null) return;
                      if (!current.updateElement(index, updated)) return;
                      setState(() {});
                    },
                  ),
                ),
              );
              return;
            }

            if (element is MultiColumnElement) {
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (context) => SingleChildScrollView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: MultiColumnEditorSheet(
                columnCount: element.columns.length,
                initialColumns: element.columns,
                onSaved: (columns) {
                  final current = _state;
                  if (current == null) return;
                  if (!current.updateElement(
                    index,
                    MultiColumnElement(
                      columns,
                      bold: element.bold,
                      size: element.size,
                    ),
                  )) {
                    return;
                  }
                  setState(() {});
                },
              ),
            ),
          );
          return;
        }

            if (element is ImageElement) {
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (context) => SingleChildScrollView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: ImageElementEditorSheet(
                element: element,
                imageStore: _imageStore,
                onSaved: (updated) {
                  final current = _state;
                  if (current == null) return;
                  if (!current.updateElement(index, updated)) return;
                  setState(() {});
                },
              ),
            ),
          );
          return;
        }

        showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: TemplateElementEditorSheet(
          element: element,
          onSaved: (updated) {
            final current = _state;
            if (current == null) return;
            if (!current.updateElement(index, updated)) return;
            setState(() {});
          },
        ),
      ),
    );
  }

  Future<void> _openPreview() async {
      final state = _state;
      if (state == null) return;
      final hasLogoElement = state.currentTemplate.elements
          .any((element) => element is StoreLogoElement);
      final logoPath = hasLogoElement && widget.storeLogoStore != null
          ? await widget.storeLogoStore!.load()
          : null;
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PreviewScreen(
            template: state.currentTemplate,
            storeLogoPath: logoPath,
          ),
        ),
      );
    }

          Future<void> _handleBack() async {
    if (_saving) return;

    if (!_hasUnsavedChanges) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: const Text('Simpan perubahan dulu, buang, atau batal.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'batal'),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'buang'),
            child: const Text('Buang'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'simpan'),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (!mounted || choice == null) return;
    if (choice == 'buang') {
      Navigator.of(context).pop();
      return;
    }
    if (choice == 'simpan') {
      final saved = await _save();
      if (saved && mounted) Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(_appBarTitle)),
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

    final state = _state;
    if (state == null) {
      return const Scaffold(
        body: Center(child: Text('Template belum dimuat.')),
      );
    }

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_appBarTitle),
          actions: [
            IconButton(
              onPressed: _saving ? null : _openPreview,
              icon: const Icon(Icons.visibility),
              tooltip: 'Preview',
            ),
            IconButton(
              onPressed: _saving ? null : () { _save(); },
              icon: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              tooltip: 'Simpan',
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            if (state.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Template kosong. Tambahkan elemen untuk memulai.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            for (var index = 0; index < state.elementCount; index++)
              _buildElementTile(state, index),
            const SizedBox(height: 8),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _openAddSheet,
          icon: const Icon(Icons.add),
          label: Text(state.isFull ? 'Maks 50' : 'Tambah'),
        ),
      ),
    );
  }

  Widget _buildElementTile(
    TemplateEditorState state,
    int index,
  ) {
    final element = state.elements[index];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => _editElement(index),
                leading: element is ImageElement
                    ? SizedBox(
                        width: 56,
                        height: 56,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(element.path),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.image),
                          ),
                        ),
                      )
                    : CircleAvatar(
                        child: Icon(_iconFor(element)),
                      ),
        title: Text(_titleFor(element)),
        subtitle: Text(_metaFor(element)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: index == 0
                  ? null
                  : () => _moveElement(index, -1),
              icon: const Icon(Icons.arrow_upward),
              tooltip: 'Naik',
            ),
            IconButton(
              onPressed: index == state.elementCount - 1
                  ? null
                  : () => _moveElement(index, 1),
              icon: const Icon(Icons.arrow_downward),
              tooltip: 'Turun',
            ),
            IconButton(
              onPressed: () => _removeElement(index),
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Hapus',
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(ReceiptElement element) {
    if (element is TextElement) return Icons.text_fields;
    if (element is DividerElement) return Icons.horizontal_rule;
    if (element is SpacerElement) return Icons.drag_handle;
    if (element is QrCodeElement) return Icons.qr_code_2;
    if (element is ImageElement) return Icons.image;
    if (element is StoreLogoElement) return Icons.storefront;
        if (element is SignatureLineElement) return Icons.edit_note;
            if (element is MultiColumnElement) return Icons.view_column;
        return Icons.qr_code_2;
  }

  String _titleFor(ReceiptElement element) {
    final content = element.content;
    final snippet = _snippet(content);
    if (element is TextElement) {
      return 'Text: ${content.trim().isEmpty ? '(kosong)' : snippet}';
    }
    if (element is DividerElement) {
      return 'Divider: ${content.trim().isEmpty ? 'garis penuh' : snippet}';
    }
    if (element is SpacerElement) {
      final lines = content.trim().isEmpty ? '1' : snippet;
      return 'Spacer: $lines baris';
    }
    if (element is QrCodeElement) {
          return 'QR: ${content.trim().isEmpty ? '(kosong)' : snippet}';
        }
        if (element is ImageElement) {
                                  final name = p.basename(element.path);
                                  final label = name.isEmpty ? element.path : name;
                                  return 'Gambar: ${_snippet(label)}';
                                }
                                if (element is StoreLogoElement) {
                                  final width = element.width == null
                                      ? 'default'
                                      : '${element.width}px';
                                  return 'Logo Toko ($width)';
                                }
                        if (element is SignatureLineElement) {
                          final subtitle = element.subtitle?.trim();
                          return 'Signature: ${element.label}'
                              '${subtitle == null || subtitle.isEmpty ? '' : ' • $subtitle'}';
                        }
                        if (element is MultiColumnElement) {
                  final summary = element.columns
                      .map((column) => _snippet(column.text))
                      .join(' | ');
                  return 'Row: ${element.columns.length} Kolom • $summary';
                }
                return '${element.type}: $snippet';
              }

              String _metaFor(ReceiptElement element) {
        final align = switch (element.align) {
          ReceiptAlign.left => 'Kiri',
          ReceiptAlign.center => 'Tengah',
          ReceiptAlign.right => 'Kanan',
        };
        final size = switch (element.size) {
          TextSize.normal => 'Normal',
          TextSize.wide => 'Wide',
          TextSize.big => 'Big',
        };
        final style = element.bold ? 'Tebal' : 'Normal';
        if (element is ImageElement) {
                                  final width = element.width == null ? 'auto' : '${element.width}px';
                                  return '$align • $style • Lebar $width';
                                }
                                if (element is StoreLogoElement) {
                                  final width = element.width == null
                                      ? 'default'
                                      : '${element.width}px';
                                  return '$align • $style • Lebar $width';
                                }
                        if (element is SignatureLineElement) {
                          final subtitle = element.subtitle?.trim();
                          final mode =
                              element.showOnlyWhenUnpaid ? 'Hanya belum lunas' : 'Selalu';
                          return '$align • $mode • Lebar ${element.width}'
                              '${subtitle == null || subtitle.isEmpty ? '' : ' • $subtitle'}';
                        }
                        if (element is MultiColumnElement) {
                  final columns = element.columns
                      .map((column) {
                        final columnAlign = switch (column.align) {
                          ReceiptAlign.left => 'Kiri',
                          ReceiptAlign.center => 'Tengah',
                          ReceiptAlign.right => 'Kanan',
                        };
                        return '$columnAlign • bobot ${column.weight.toStringAsFixed(1)}';
                      })
                      .join(' | ');
                  return columns;
                }
                return '$align • $style • $size';
      }

  String _snippet(String content) {
    final flat = content.replaceAll('\n', ' ⏎ ').trim();
    if (flat.length <= 48) return flat;
    return '${flat.substring(0, 48)}…';
  }
}