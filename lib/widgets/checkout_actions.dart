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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: canPress ? onPreview : null,
            child: const Text('Preview'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: canPress ? onSave : null,
            child: const Text('Simpan saja'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: canPress ? onPrint : null,
            child: busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Cetak'),
          ),
        ),
      ],
    );
  }
}