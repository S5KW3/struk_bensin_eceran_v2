import 'dart:convert';

import '../models/receipt_template.dart';
import 'receipt_template_repository.dart';

class TemplateImportEntry {
  const TemplateImportEntry({
    required this.name,
    required this.template,
  });

  final String name;
  final ReceiptTemplate template;
}

class TemplateImportParseResult {
  const TemplateImportParseResult({
    required this.entries,
    this.fatalError,
    this.errors = const [],
  });

  final List<TemplateImportEntry> entries;

  /// Pesan bila seluruh payload tidak bisa diproses.
  final String? fatalError;

  /// Masalah per item yang tidak menghalangi template lain diimpor.
  final List<String> errors;

  bool get hasFatalError => fatalError != null;
}

class TemplateImportSummary {
  const TemplateImportSummary({
    required this.importedNames,
    required this.skipped,
  });

  final List<String> importedNames;
  final List<String> skipped;

  int get importedCount => importedNames.length;
  int get skippedCount => skipped.length;
}

/// Serialisasi dan validasi template untuk ekspor/impor JSON.
///
/// Format ekspor adalah array objek:
/// ```json
/// [
///   {"name": "Template A", "template": {"paperWidth": 32, "elements": [...]}}
/// ]
/// ```
class TemplateJsonCodec {
  const TemplateJsonCodec();

  static String encode(List<ReceiptTemplateRecord> templates) {
    return jsonEncode([
      for (final record in templates)
        {
          'name': record.name,
          'template': record.template.toJson(),
        },
    ]);
  }

  static TemplateImportParseResult parse(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const TemplateImportParseResult(
        entries: [],
        fatalError: 'File JSON kosong.',
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (error) {
      return TemplateImportParseResult(
        entries: const [],
        fatalError: 'JSON tidak valid: ${templateErrorMessage(error)}',
      );
    }

    if (decoded is! List) {
      return const TemplateImportParseResult(
        entries: [],
        fatalError: 'Format JSON harus berupa array template.',
      );
    }

    final entries = <TemplateImportEntry>[];
    final errors = <String>[];

    for (var index = 0; index < decoded.length; index++) {
      final item = decoded[index];
      if (item is! Map) {
        errors.add('Item ${index + 1}: bukan object JSON.');
        continue;
      }

      final name = item['name'];
      if (name is! String || name.trim().isEmpty) {
        errors.add('Item ${index + 1}: nama template wajib diisi.');
        continue;
      }

      final templateJson = item['template'];
      if (templateJson is! Map) {
        errors.add(
          'Item ${index + 1} (${name.trim()}): field "template" harus object JSON.',
        );
        continue;
      }

      try {
        final template = ReceiptTemplate.fromJson(
          Map<String, dynamic>.from(templateJson),
        );
        entries.add(TemplateImportEntry(name: name.trim(), template: template));
      } catch (error) {
        errors.add(
          'Item ${index + 1} (${name.trim()}): ${templateErrorMessage(error)}',
        );
      }
    }

    if (entries.isEmpty) {
      final message = errors.isEmpty
          ? 'Array JSON tidak berisi template.'
          : 'Tidak ada template valid. ${errors.join(' ')}';
      return TemplateImportParseResult(
        entries: const [],
        fatalError: message,
        errors: errors,
      );
    }

    return TemplateImportParseResult(entries: entries, errors: errors);
  }
}

String templateErrorMessage(Object error) {
  if (error is FormatException) return error.message;
  return error.toString();
}

/// Mengimpor hasil [TemplateJsonCodec] ke [TemplateRepository].
///
/// Semua template diinsert sebagai non-aktif oleh repository. Nama yang
/// bentrok mendapat akhiran otomatis; yang masih bentrok mendapat angka.
class TemplateImporter {
  TemplateImporter(this._repository);

  final TemplateRepository _repository;

  Future<TemplateImportSummary> importText(String input) async {
    final parsed = TemplateJsonCodec.parse(input);
    if (parsed.fatalError != null) {
      throw FormatException(parsed.fatalError!);
    }
    if (parsed.entries.isEmpty) {
      throw const FormatException('Tidak ada template valid di file JSON.');
    }

    final existingNames = (await _repository.getAllTemplates())
        .map((record) => record.name.trim())
        .toSet();
    final importedNames = <String>[];
    final skipped = <String>[...parsed.errors];

    for (final entry in parsed.entries) {
      final name = _uniqueName(entry.name, existingNames);
      existingNames.add(name);
      try {
        await _repository.insertTemplate(name, entry.template);
        importedNames.add(name);
      } catch (error) {
        skipped.add('${entry.name}: ${templateErrorMessage(error)}');
      }
    }

    return TemplateImportSummary(
      importedNames: importedNames,
      skipped: skipped,
    );
  }

  static String _uniqueName(String base, Set<String> existingNames) {
    if (!existingNames.contains(base)) return base;

    var candidate = '$base (Imported)';
    if (!existingNames.contains(candidate)) return candidate;

    for (var index = 2; index < 10000; index++) {
      candidate = '$base (Imported $index)';
      if (!existingNames.contains(candidate)) return candidate;
    }

    // Tidak tercapai pada jumlah template realistis.
    return '$base (Imported) ${DateTime.now().microsecondsSinceEpoch}';
  }
}