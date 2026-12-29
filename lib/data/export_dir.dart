import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<Directory> exportTempDirectory() async {
  try {
    return await getTemporaryDirectory();
  } catch (_) {
    return Directory.systemTemp;
  }
}
