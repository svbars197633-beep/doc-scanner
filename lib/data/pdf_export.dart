import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Builds a PDF with one page per image. Page size follows the image pixels.
Future<Uint8List> buildPdf(List<Uint8List> pages) async {
  if (pages.isEmpty) {
    throw ArgumentError('Нужна хотя бы одна страница');
  }

  final document = pw.Document();
  for (final bytes in pages) {
    final image = pw.MemoryImage(bytes);
    final width = (image.width ?? PdfPageFormat.a4.width).toDouble();
    final height = (image.height ?? PdfPageFormat.a4.height).toDouble();
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(width, height),
        margin: pw.EdgeInsets.zero,
        build: (context) => pw.Image(image, fit: pw.BoxFit.fill),
      ),
    );
  }
  return document.save();
}

int countPdfPages(Uint8List bytes) {
  final text = String.fromCharCodes(bytes);
  return RegExp(r'/Type\s*/Page(?!s)').allMatches(text).length;
}
