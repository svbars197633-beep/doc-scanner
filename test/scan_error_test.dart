import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scandoc/services/scan_services.dart';

void main() {
  test('describeScanError includes the plugin code and message', () {
    const error = CunningDocumentScannerException(
      'Permission not granted',
      code: 'permission_denied',
    );

    expect(
      describeScanError(error),
      'permission_denied: Permission not granted',
    );
  });
}
