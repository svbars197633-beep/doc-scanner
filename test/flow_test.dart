import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:scandoc/app.dart';
import 'package:scandoc/data/document_store.dart';
import 'package:scandoc/data/pdf_export.dart';
import 'package:scandoc/services/scan_services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late DocumentStore store;
  late _FakeGallery gallery;
  late _FakeSharer sharer;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('scandoc_flow_');
    store = DocumentStore(Directory(p.join(temp.path, 'scans')));
    await store.load();
    gallery = _FakeGallery();
    sharer = _FakeSharer();
  });

  tearDown(() async {
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  testWidgets('gallery import creates a document and PDF export shares it', (
    tester,
  ) async {
    final pageA = await tester.runAsync(
      () => _writeSamplePage(temp, 'page_a.png', 'Договор'),
    );
    final pageB = await tester.runAsync(
      () => _writeSamplePage(temp, 'page_b.png', 'Приложение'),
    );
    expect(pageA, isNotNull);
    expect(pageB, isNotNull);
    gallery.paths = [pageA!, pageB!];

    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ScanDocApp(
        store: store,
        services: ScanServices(
          scanner: _FakeScanner(),
          gallery: gallery,
          sharer: sharer,
          camera: _FakeCamera(),
        ),
      ),
    );
    await _settle(tester);

    expect(find.text('Недавнее'), findsOneWidget);
    expect(find.textContaining('Пока нет документов'), findsOneWidget);

    await tester.tap(find.byKey(const Key('import-gallery')));
    await _waitFor(
      tester,
      () =>
          store.documents.isNotEmpty &&
          find.text(store.documents.single.name).evaluate().isNotEmpty,
    );

    expect(store.documents, hasLength(1));
    expect(store.documents.single.pageCount, 2);
    expect(find.text(store.documents.single.name), findsOneWidget);

    await _saveShot(tester, 'main_screen');

    await tester.tap(find.text(store.documents.single.name));
    await _settle(tester);
    expect(find.text('Страница 1'), findsOneWidget);
    expect(find.text('Страница 2'), findsOneWidget);
    await _saveShot(tester, 'document_view');

    await tester.tap(find.byKey(const Key('document-export')));
    await _settle(tester);
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('JPG'), findsOneWidget);
    await _saveShot(tester, 'export_sheet');

    await tester.tap(find.byKey(const Key('export-pdf')));
    await _waitFor(tester, () => sharer.shared.isNotEmpty);

    expect(sharer.shared, hasLength(1));
    final pdfPath = sharer.shared.single;
    expect(pdfPath.endsWith('.pdf'), isTrue);
    final pdfBytes = await tester.runAsync(() => File(pdfPath).readAsBytes());
    expect(pdfBytes, isNotNull);
    expect(String.fromCharCodes(pdfBytes!.take(5)), '%PDF-');
    expect(countPdfPages(pdfBytes), 2);
  });

  testWidgets('rename and delete ask before changing the list', (tester) async {
    final page = await tester.runAsync(
      () => _writeSamplePage(temp, 'page.png', 'Счёт'),
    );
    expect(page, isNotNull);
    final document = await tester.runAsync(
      () => store.createFromImages([page!]),
    );
    expect(document, isNotNull);

    await tester.pumpWidget(
      ScanDocApp(
        store: store,
        services: ScanServices(
          scanner: _FakeScanner(),
          gallery: gallery,
          sharer: sharer,
          camera: _FakeCamera(),
        ),
      ),
    );
    await _settle(tester);

    await tester.tap(find.byKey(Key('rename-${document!.id}')));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'Акт');
    await tester.tap(find.text('Сохранить'));
    await _waitFor(
      tester,
      () =>
          store.documents.single.name == 'Акт' &&
          find.byType(AlertDialog).evaluate().isEmpty &&
          find.text('Акт').evaluate().isNotEmpty,
    );
    expect(find.text('Акт'), findsOneWidget);

    await tester.tap(find.byKey(Key('delete-${document.id}')));
    await _settle(tester);
    expect(find.text('Удалить документ?'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await _settle(tester);
    expect(store.documents, hasLength(1));

    await tester.tap(find.byKey(Key('delete-${document.id}')));
    await _settle(tester);
    await tester.tap(find.text('Удалить'));
    await _waitFor(tester, () => store.documents.isEmpty);
    expect(store.documents, isEmpty);
  });

  testWidgets('camera scan failure falls back to a plain photo', (tester) async {
    final page = await tester.runAsync(
      () => _writeSamplePage(temp, 'camera.png', 'Камера'),
    );
    expect(page, isNotNull);
    final camera = _FakeCamera()..path = page;

    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ScanDocApp(
        store: store,
        services: ScanServices(
          scanner: _FailingScanner(),
          gallery: gallery,
          sharer: sharer,
          camera: camera,
        ),
      ),
    );
    await _settle(tester);

    await tester.tap(find.byKey(const Key('scan-camera')));
    await _waitFor(
      tester,
      () =>
          store.documents.isNotEmpty &&
          find.text(store.documents.single.name).evaluate().isNotEmpty,
    );

    expect(camera.calls, 1);
    expect(store.documents, hasLength(1));
    expect(store.documents.single.pageCount, 1);
  });

  testWidgets('scanner and camera errors are shown with their text', (
    tester,
  ) async {
    await tester.pumpWidget(
      ScanDocApp(
        store: store,
        services: ScanServices(
          scanner: _FailingScanner(),
          gallery: gallery,
          sharer: sharer,
          camera: _FailingCamera(),
        ),
      ),
    );
    await _settle(tester);

    await tester.tap(find.byKey(const Key('scan-camera')));
    await _waitFor(
      tester,
      () => find.textContaining('scanner failed').evaluate().isNotEmpty,
    );

    expect(find.textContaining('Exception: scanner failed'), findsOneWidget);
    expect(find.textContaining('Камера: Exception: camera failed'), findsOneWidget);
    expect(store.documents, isEmpty);
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _waitFor(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (done()) {
      await _settle(tester);
      return;
    }
  }
  fail('Условие не выполнилось вовремя');
}

Future<void> _saveShot(WidgetTester tester, String name) async {
  final dir = Directory('/tmp/scandoc-screens');
  await tester.runAsync(() async {
    await dir.create(recursive: true);
    final renderView = tester.binding.renderViews.single;
    final layer = renderView.debugLayer;
    if (layer is! OffsetLayer) {
      return;
    }
    final image = await layer.toImage(Offset.zero & renderView.size);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      return;
    }
    await File(p.join(dir.path, '$name.png')).writeAsBytes(
      data.buffer.asUint8List(),
    );
  });
}

Future<String> _writeSamplePage(Directory dir, String name, String title) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 600, 840),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  canvas.drawRect(
    const Rect.fromLTWH(24, 24, 552, 792),
    Paint()
      ..color = const Color(0xFFE5E7EB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );
  final titlePainter = TextPainter(
    text: TextSpan(
      text: title,
      style: const TextStyle(
        color: Color(0xFF111827),
        fontSize: 36,
        fontWeight: FontWeight.w700,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: 520);
  titlePainter.paint(canvas, const Offset(48, 64));

  final linePaint = Paint()..color = const Color(0xFFD1D5DB);
  for (var i = 0; i < 12; i++) {
    canvas.drawRect(Rect.fromLTWH(48, 150 + i * 42, 500, 10), linePaint);
  }

  final image = await recorder.endRecording().toImage(600, 840);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(p.join(dir.path, name));
  await file.writeAsBytes(data!.buffer.asUint8List());
  return file.path;
}

class _FakeScanner implements DocumentScanner {
  @override
  Future<List<String>?> scan() async => null;
}

class _FailingScanner implements DocumentScanner {
  @override
  Future<List<String>?> scan() async {
    throw Exception('scanner failed');
  }
}

class _FakeCamera implements CameraCapture {
  String? path;
  int calls = 0;

  @override
  Future<String?> takePhoto() async {
    calls += 1;
    return path;
  }
}

class _FailingCamera implements CameraCapture {
  @override
  Future<String?> takePhoto() async {
    throw Exception('camera failed');
  }
}

class _FakeGallery implements GalleryPicker {
  List<String> paths = const [];

  @override
  Future<List<String>> pickImages() async => paths;

  @override
  Future<List<String>> recoverLostImages() async => const [];
}

class _FakeSharer implements FileSharer {
  final List<String> shared = [];

  @override
  Future<void> shareFiles(List<String> paths, {String? title}) async {
    shared.addAll(paths);
  }
}
