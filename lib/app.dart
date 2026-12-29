import 'package:material_ui/material_ui.dart';

import 'data/document_store.dart';
import 'screens/home_screen.dart';
import 'services/scan_services.dart';

class ScanDocApp extends StatelessWidget {
  const ScanDocApp({
    super.key,
    required this.store,
    required this.services,
  });

  final DocumentStore store;
  final ScanServices services;

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF0F766E);
    return MaterialApp(
      title: 'СканДок',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        scaffoldBackgroundColor: const Color(0xFFF6F7F8),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF16302E),
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        useMaterial3: true,
      ),
      home: HomeScreen(store: store, services: services),
    );
  }
}
