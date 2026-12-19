import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:struk_bensin_eceran/models/user_labels.dart';
import 'package:struk_bensin_eceran/services/user_labels_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UserLabels', () {
    test('nilai default label kasir umum', () {
      const labels = UserLabels();
      expect(labels.pump, 'Pompa/Meja');
      expect(labels.operator, 'Operator/Kasir');
      expect(labels.vehicle, 'Nopol/Pembeli');
    });

    test('map menyimpan dan memakai nilai kustom', () {
      const labels = UserLabels(
        pump: 'Meja Kasir',
        operator: 'Kasir',
        vehicle: 'Pembeli',
      );
      expect(labels.toMap(), {
        'label_pump': 'Meja Kasir',
        'label_operator': 'Kasir',
        'label_vehicle': 'Pembeli',
      });
      expect(UserLabels.fromMap(labels.toMap()), labels);
    });

    test('nilai kosong memakai default', () {
      final labels = UserLabels.fromMap(<String, String>{
        'label_pump': '   ',
        'label_operator': 'Kasir',
        'label_vehicle': '',
      });
      expect(labels.pump, 'Pompa/Meja');
      expect(labels.operator, 'Kasir');
      expect(labels.vehicle, 'Nopol/Pembeli');
    });
  });

  group('UserLabelsStore', () {
    test('memakai default saat SharedPreferences kosong', () async {
      SharedPreferences.setMockInitialValues(<String, String>{});
      final labels = await const UserLabelsStore().load();
      expect(labels, const UserLabels());
    });

    test('menyimpan dan memuat label kustom', () async {
      SharedPreferences.setMockInitialValues(<String, String>{});
      const store = UserLabelsStore();
      const custom = UserLabels(
        pump: 'Meja Kasir',
        operator: 'Kasir',
        vehicle: 'Pembeli',
      );
      await store.save(custom);
      expect(await store.load(), custom);
    });

    test('nilai kosong di SharedPreferences jatuh ke default', () async {
      SharedPreferences.setMockInitialValues(<String, String>{
        'label_pump': '',
        'label_operator': 'Kasir',
        'label_vehicle': '   ',
      });
      final labels = await const UserLabelsStore().load();
      expect(labels.pump, 'Pompa/Meja');
      expect(labels.operator, 'Kasir');
      expect(labels.vehicle, 'Nopol/Pembeli');
    });
  });
}