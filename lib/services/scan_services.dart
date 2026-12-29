import 'dart:io';

import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

abstract class DocumentScanner {
  Future<List<String>?> scan();
}

abstract class CameraCapture {
  Future<String?> takePhoto();
}

/// Short text for the on-screen error, including the plugin code when there is one.
String describeScanError(Object error) {
  if (error is CunningDocumentScannerException) {
    final code = error.code;
    if (code == null || code.isEmpty) {
      return error.message;
    }
    return '$code: ${error.message}';
  }
  return error.toString();
}

abstract class GalleryPicker {
  Future<List<String>> pickImages();

  Future<List<String>> recoverLostImages();
}

abstract class FileSharer {
  Future<void> shareFiles(List<String> paths, {String? title});
}

class PluginDocumentScanner implements DocumentScanner {
  @override
  Future<List<String>?> scan() async {
    final result = await CunningDocumentScanner.scanDocuments(
      scannerSource: ScannerSource.camera,
    );
    if (result == null || result.images.isEmpty) {
      return null;
    }
    return result.images;
  }
}

class PluginCameraCapture implements CameraCapture {
  PluginCameraCapture({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<String?> takePhoto() async {
    final file = await _picker.pickImage(source: ImageSource.camera);
    return file?.path;
  }
}

class PluginGalleryPicker implements GalleryPicker {
  PluginGalleryPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<List<String>> pickImages() async {
    final files = await _picker.pickMultiImage();
    return files.map((file) => file.path).toList();
  }

  @override
  Future<List<String>> recoverLostImages() async {
    if (!Platform.isAndroid) {
      return const [];
    }
    final lost = await _picker.retrieveLostData();
    if (lost.isEmpty) {
      return const [];
    }
    final files = lost.files;
    if (files != null && files.isNotEmpty) {
      return files.map((file) => file.path).toList();
    }
    final file = lost.file;
    if (file != null) {
      return [file.path];
    }
    return const [];
  }
}

class PluginFileSharer implements FileSharer {
  @override
  Future<void> shareFiles(List<String> paths, {String? title}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: paths.map(XFile.new).toList(),
        title: title,
      ),
    );
  }
}

class ScanServices {
  const ScanServices({
    required this.scanner,
    required this.gallery,
    required this.sharer,
    required this.camera,
  });

  final DocumentScanner scanner;
  final GalleryPicker gallery;
  final FileSharer sharer;
  final CameraCapture camera;

  factory ScanServices.plugins() {
    return ScanServices(
      scanner: PluginDocumentScanner(),
      gallery: PluginGalleryPicker(),
      sharer: PluginFileSharer(),
      camera: PluginCameraCapture(),
    );
  }
}
