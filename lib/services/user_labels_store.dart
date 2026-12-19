import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_labels.dart';

/// Pembaca/penulis label struk di SharedPreferences.
class UserLabelsStore {
  const UserLabelsStore();

  static const String _pumpKey = 'label_pump';
  static const String _operatorKey = 'label_operator';
  static const String _vehicleKey = 'label_vehicle';

  Future<UserLabels> load() async {
    final prefs = await SharedPreferences.getInstance();
    return UserLabels(
      pump: _read(prefs, _pumpKey, UserLabels.pumpDefault),
      operator: _read(prefs, _operatorKey, UserLabels.operatorDefault),
      vehicle: _read(prefs, _vehicleKey, UserLabels.vehicleDefault),
    );
  }

  Future<void> save(UserLabels labels) async {
    final prefs = await SharedPreferences.getInstance();
    final results = await Future.wait<bool>([
      prefs.setString(_pumpKey, labels.pump.trim()),
      prefs.setString(_operatorKey, labels.operator.trim()),
      prefs.setString(_vehicleKey, labels.vehicle.trim()),
    ]);
    if (results.any((saved) => !saved)) {
      throw StateError('Gagal menyimpan label struk.');
    }
  }

  String _read(
    SharedPreferences prefs,
    String key,
    String fallback,
  ) {
    final value = prefs.getString(key)?.trim() ?? '';
    return value.isEmpty ? fallback : value;
  }
}