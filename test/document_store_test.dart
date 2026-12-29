import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:scandoc/data/document_store.dart';
import 'package:scandoc/format.dart';

import 'png_fixture.dart';

void main() {
  late Directory temp;
  late DocumentStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('scandoc_store_');
    store = DocumentStore(Directory(p.join(temp.path, 'scans')));
    await store.load();
  });

  tearDown(() async {
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  Future<String> writePage(String name) async {
    final file = File(p.join(temp.path, name));
    await file.writeAsBytes(pngBytes);
    return file.path;
  }

  test('creates a document and lists newest first', () async {
    final first = await writePage('a.png');
    final second = await writePage('b.png');
    final older = await store.createFromImages(
      [first],
      now: DateTime(2026, 12, 28, 10),
    );
    final newer = await store.createFromImages(
      [second, first],
      now: DateTime(2026, 12, 29, 11),
    );

    expect(store.documents.map((item) => item.id), [newer.id, older.id]);
    expect(newer.pageCount, 2);
    expect(newer.name, 'Скан_29_12_2026');
    expect(older.name, 'Скан_28_12_2026');
    expect(File(store.pagePath(newer, 0)).existsSync(), isTrue);
    expect(File(store.thumbnailPath(newer)).existsSync(), isTrue);
  });

  test('reload keeps documents, rename and delete persist', () async {
    final page = await writePage('page.png');
    final created = await store.createFromImages(
      [page],
      now: DateTime(2026, 12, 29, 9),
    );

    await store.rename(created.id, 'Договор');
    final reloaded = DocumentStore(store.root);
    await reloaded.load();
    expect(reloaded.documents.single.name, 'Договор');

    await reloaded.delete(created.id);
    final afterDelete = DocumentStore(store.root);
    await afterDelete.load();
    expect(afterDelete.documents, isEmpty);
    expect(Directory(store.documentDir(created.id)).existsSync(), isFalse);
  });

  test('same-day names get a numeric suffix', () async {
    final page = await writePage('page.png');
    final day = DateTime(2026, 12, 29, 8);
    final first = await store.createFromImages([page], now: day);
    final second = await store.createFromImages([page], now: day);
    final third = await store.createFromImages([page], now: day);

    expect(first.name, 'Скан_29_12_2026');
    expect(second.name, 'Скан_29_12_2026(2)');
    expect(third.name, 'Скан_29_12_2026(3)');
  });

  test('deletePage removes one page and deletes the document with the last page', () async {
    final a = await writePage('a.png');
    final b = await writePage('b.png');
    final document = await store.createFromImages([a, b]);

    final updated = await store.deletePage(document.id, 0);
    expect(updated, isNotNull);
    expect(updated!.pageCount, 1);
    expect(File(store.pagePath(updated, 0)).existsSync(), isTrue);

    final removed = await store.deletePage(document.id, 0);
    expect(removed, isNull);
    expect(store.documents, isEmpty);
  });

  test('rename rejects an empty name', () async {
    final page = await writePage('page.png');
    final document = await store.createFromImages([page]);
    expect(() => store.rename(document.id, '   '), throwsArgumentError);
  });

  test('nextDocumentName and page labels', () {
    expect(
      nextDocumentName(DateTime(2026, 1, 5), const []),
      'Скан_05_01_2026',
    );
    expect(pageCountLabel(1), '1 страница');
    expect(pageCountLabel(2), '2 страницы');
    expect(pageCountLabel(5), '5 страниц');
    expect(pageCountLabel(21), '21 страница');
  });
}
