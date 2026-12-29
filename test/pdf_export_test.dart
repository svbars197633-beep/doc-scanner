import 'package:flutter_test/flutter_test.dart';
import 'package:scandoc/data/pdf_export.dart';

import 'png_fixture.dart';

void main() {
  test('buildPdf writes a PDF with one page per image', () async {
    final pdf = await buildPdf([pngBytes, pngBytes]);

    expect(pdf.length, greaterThan(100));
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(countPdfPages(pdf), 2);
  });

  test('buildPdf rejects an empty page list', () async {
    expect(() => buildPdf(const []), throwsArgumentError);
  });
}
