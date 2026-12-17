import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/services/build_info.dart';

void main() {
  test('BuildInfo.format memakai version, buildNumber, short sha, dan tanggal',
      () {
    const info = BuildInfo(
      version: '1.0.0',
      buildNumber: '1',
      commit: 'abcdef1234567890',
      date: '2026-12-17',
    );

    expect(info.label, 'v1.0.0 (1) · abcdef1 · 2026-12-17');
  });

  test('BuildInfo.format memakai fallback lokal bila commit/date kosong',
      () {
    const info = BuildInfo(
      version: '2.0.0',
      buildNumber: '42',
      commit: '',
      date: '',
    );

    expect(info.label, 'v2.0.0 (42) · dev · local');
  });
}
