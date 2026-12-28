import 'package:flutter/material.dart';

import 'screens/compact_home_screen.dart';
import 'services/store_logo_store.dart';

void main() {
  runApp(const StrukBensinApp());
}

class StrukBensinApp extends StatelessWidget {
  const StrukBensinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Struk Bensin Eceran',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6E4F)),
        useMaterial3: true,
      ),
      home: const CompactHomeScreen(
              storeLogoStore: SharedPreferencesStoreLogoStore(),
            ),
    );
  }
}
