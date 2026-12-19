/// Label field struk yang bisa dikonfigurasi kasir umum.
///
/// Nilai default mengikuti label kanonik yang sudah dipakai app:
/// Pompa/Meja, Operator/Kasir, dan Nopol/Pembeli.
class UserLabels {
  const UserLabels({
    this.pump = pumpDefault,
    this.operator = operatorDefault,
    this.vehicle = vehicleDefault,
  });

  static const String pumpDefault = 'Pompa/Meja';
  static const String operatorDefault = 'Operator/Kasir';
  static const String vehicleDefault = 'Nopol/Pembeli';

  final String pump;
  final String operator;
  final String vehicle;

  UserLabels copyWith({
    String? pump,
    String? operator,
    String? vehicle,
  }) {
    return UserLabels(
      pump: pump ?? this.pump,
      operator: operator ?? this.operator,
      vehicle: vehicle ?? this.vehicle,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is UserLabels &&
        other.pump == pump &&
        other.operator == operator &&
        other.vehicle == vehicle;
  }

  @override
  int get hashCode => Object.hash(pump, operator, vehicle);

  Map<String, String> toMap() {
    return {
      'label_pump': pump,
      'label_operator': operator,
      'label_vehicle': vehicle,
    };
  }

  factory UserLabels.fromMap(Map<String, String> map) {
    return UserLabels(
      pump: _clean(map['label_pump'], pumpDefault),
      operator: _clean(map['label_operator'], operatorDefault),
      vehicle: _clean(map['label_vehicle'], vehicleDefault),
    );
  }

  static String _clean(String? value, String fallback) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? fallback : trimmed;
  }
}