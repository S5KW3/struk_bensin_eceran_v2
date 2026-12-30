import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pubspec memakai versi beta 1.1.0-beta+4', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();

      expect(pubspec, contains('version: 1.1.0-beta+4'));
    });
}