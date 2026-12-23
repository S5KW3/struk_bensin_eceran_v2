import 'package:flutter/material.dart';


/// Pemilih placeholder yang reusable untuk editor teks dan setiap kolom
/// multi-kolom.
///
/// Ketika chip diklik, placeholder disisipkan ke [controller]. Placeholder
/// tanggal/harga menampilkan popup pemilihan format.
class PlaceholderPicker extends StatelessWidget {
  const PlaceholderPicker({
    super.key,
    required this.controller,
    this.label = 'Placeholder tersedia:',
    this.helperText =
        'Untuk format tanggal dan jam, pisahkan dengan spasi. '
        'Contoh: {{dateTime|dd/MM/yyyy}} {{dateTime|HH:mm}}',
  });

  final TextEditingController controller;
  final String label;
  final String helperText;

  static const List<String> placeholders = [
      '{{storeName}}',
      '{{storeAddress}}',
      '{{storePhone}}',
      '{{dateTime}}',
      '{{receiptNo}}',
      '{{pump}}',
      '{{grade}}',
      '{{volume}}',
      '{{unitPrice}}',
      '{{amount}}',
      '{{total}}',
      '{{vehicle}}',
      '{{operator}}',
    ];

    static const List<String> aliasPlaceholders = [
      '{{table}}',
      '{{cashier}}',
      '{{customer}}',
    ];

    static const List<String> debtPlaceholders = [
          '{{customerName}}',
          '{{paymentStatus}}',
          '{{amountPaid|currency}}',
          '{{amountDue|currency}}',
          '{{cashReceived|currency}}',
          '{{change|currency}}',
          '{{paymentNote}}',
          '{{paymentNoteShort}}',
        ];

    static const String debtGroupLabel = 'Utang / Pembayaran';

  Future<void> _onPressed(BuildContext context, String placeholder) async {
    final key = placeholder.substring(2, placeholder.length - 2);

    if (key == 'dateTime') {
      final choice = await _chooseFormat(
        context,
        title: 'Format tanggal',
        choices: const [
          _FormatChoice('', 'Tanpa format'),
          _FormatChoice('dd/MM/yyyy', 'dd/MM/yyyy'),
          _FormatChoice('dd/MM/yy', 'dd/MM/yy'),
          _FormatChoice('HH:mm', 'HH:mm'),
          _FormatChoice('HH:mm:ss', 'HH:mm:ss'),
        ],
      );
      if (choice != null) {
        _insert(_formatPlaceholder(key, choice.format));
      }
      return;
    }

    if (const ['amount', 'unitPrice', 'total'].contains(key)) {
      final choice = await _chooseFormat(
        context,
        title: 'Format harga',
        choices: const [
          _FormatChoice('', 'Tanpa format'),
          _FormatChoice('currency', 'Rupiah (Rp)'),
        ],
      );
      if (choice != null) {
        _insert(_formatPlaceholder(key, choice.format));
      }
      return;
    }

    _insert(placeholder);
  }

  Future<_FormatChoice?> _chooseFormat(
    BuildContext context, {
    required String title,
    required List<_FormatChoice> choices,
  }) {
    return showDialog<_FormatChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final choice in choices)
                ListTile(
                  title: Text(choice.label),
                  onTap: () => Navigator.of(context).pop(choice),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
  }

  void _insert(String placeholder) {
    final text = controller.text;
    final selection = controller.selection;
    final offset = selection.isValid ? selection.start : text.length;
    controller.value = TextEditingValue(
      text: text.replaceRange(offset, offset, placeholder),
      selection: TextSelection.collapsed(offset: offset + placeholder.length),
    );
  }

  String _formatPlaceholder(String key, String format) => format.isEmpty
      ? '{{$key}}'
      : '{{$key|$format}}';

  @override
    Widget build(BuildContext context) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final placeholder in placeholders)
                ActionChip(
                  label: Text(placeholder),
                  onPressed: () => _onPressed(context, placeholder),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Alias',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final placeholder in aliasPlaceholders)
                ActionChip(
                  label: Text(placeholder),
                  onPressed: () => _onPressed(context, placeholder),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            debtGroupLabel,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final placeholder in debtPlaceholders)
                ActionChip(
                  label: Text(placeholder),
                  onPressed: () => _onPressed(context, placeholder),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(helperText, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
    }
  }

class _FormatChoice {
  const _FormatChoice(this.format, this.label);

  final String format;
  final String label;
}