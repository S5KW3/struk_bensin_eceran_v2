import 'package:flutter/material.dart';

class CheckoutActions extends StatelessWidget {
  const CheckoutActions({
    super.key,
    required this.enabled,
    required this.busy,
    required this.onPreview,
    required this.onSave,
    required this.onPrint,
  });

  final bool enabled;
  final bool busy;
  final VoidCallback onPreview;
  final VoidCallback onSave;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context) {
    final canPress = enabled && !busy;
    return Row(
      children: [
        Expanded(
          flex: 6,
          child: SizedBox(
            height: 44,
            child: OutlinedButton(
              key: const Key('preview'),
              onPressed: canPress ? onPreview : null,
              child: const Text('Preview', overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 7,
          child: SizedBox(
            height: 44,
            child: OutlinedButton(
              key: const Key('save-only'),
              onPressed: canPress ? onSave : null,
              child: const Text(
                'Simpan saja',
                style: TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 5,
          child: SizedBox(
            height: 44,
            child: FilledButton(
              key: const Key('print'),
              onPressed: canPress ? onPrint : null,
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Cetak', style: TextStyle(fontSize: 12)),
            ),
          ),
        ),
      ],
    );
  }
}
