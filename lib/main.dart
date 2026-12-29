import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'data/document_store.dart';
import 'services/scan_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final documents = await _documentsDirectory();
  final store = DocumentStore(Directory(p.join(documents.path, 'scans')));
  await store.load();
  runApp(ScanDocApp(store: store, services: ScanServices.plugins()));
}

Future<Directory> _documentsDirectory() async {
  try {
    return await getApplicationDocumentsDirectory();
  } catch (_) {
    final home = Platform.environment['HOME'];
    final dir = Directory(
      p.join(home ?? Directory.systemTemp.path, '.scandoc'),
    );
    await dir.create(recursive: true);
    return dir;
  }
}
