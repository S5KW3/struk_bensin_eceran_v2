import 'package:flutter/material.dart';

import '../models/user_labels.dart';

/// Tiga field label struk untuk halaman Pengaturan.
class LabelSettingsFields extends StatefulWidget {
  const LabelSettingsFields({
    super.key,
    required this.initialLabels,
    required this.onChanged,
  });

  final UserLabels initialLabels;
  final ValueChanged<UserLabels> onChanged;

  @override
  State<LabelSettingsFields> createState() => _LabelSettingsFieldsState();
}

class _LabelSettingsFieldsState extends State<LabelSettingsFields> {
  late final TextEditingController _pumpController;
  late final TextEditingController _operatorController;
  late final TextEditingController _vehicleController;

  @override
  void initState() {
    super.initState();
    _pumpController = TextEditingController(text: widget.initialLabels.pump);
    _operatorController =
        TextEditingController(text: widget.initialLabels.operator);
    _vehicleController =
        TextEditingController(text: widget.initialLabels.vehicle);
  }

  @override
  void didUpdateWidget(covariant LabelSettingsFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialLabels != widget.initialLabels) {
      _pumpController.text = widget.initialLabels.pump;
      _operatorController.text = widget.initialLabels.operator;
      _vehicleController.text = widget.initialLabels.vehicle;
    }
  }

  @override
  void dispose() {
    _pumpController.dispose();
    _operatorController.dispose();
    _vehicleController.dispose();
    super.dispose();
  }

  UserLabels _current() {
    return UserLabels(
      pump: _pumpController.text.trim(),
      operator: _operatorController.text.trim(),
      vehicle: _vehicleController.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Label untuk kasir umum, misalnya Meja Kasir, Kasir, dan '
          'Pembeli. Header CSV tetap memakai nama kolom kanonik.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        _field(
          label: 'Label Pompa/Meja',
          controller: _pumpController,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Label pompa wajib diisi';
            }
            return null;
          },
          onChanged: _emit,
        ),
        const SizedBox(height: 12),
        _field(
          label: 'Label Operator/Kasir',
          controller: _operatorController,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Label operator wajib diisi';
            }
            return null;
          },
          onChanged: _emit,
        ),
        const SizedBox(height: 12),
        _field(
          label: 'Label Nopol/Pembeli',
          controller: _vehicleController,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Label kendaraan wajib diisi';
            }
            return null;
          },
          onChanged: _emit,
        ),
      ],
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String? Function(String?) validator,
    required ValueChanged<String> onChanged,
  }) {
    return TextFormField(
      controller: controller,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator: validator,
      onChanged: onChanged,
    );
  }

  void _emit(String _) => widget.onChanged(_current());
}