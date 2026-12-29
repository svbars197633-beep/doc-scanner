import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../format.dart';
import '../models/scan_document.dart';

class DocumentStore {
  DocumentStore(this.root);

  final Directory root;
  final List<ScanDocument> _documents = [];

  List<ScanDocument> get documents => List.unmodifiable(_documents);

  File get _indexFile => File(p.join(root.path, 'index.json'));

  Future<void> load() async {
    await root.create(recursive: true);
    _documents.clear();
    if (!await _indexFile.exists()) {
      return;
    }
    final raw = jsonDecode(await _indexFile.readAsString());
    if (raw is! Map<String, dynamic>) {
      return;
    }
    final items = raw['documents'];
    if (items is! List) {
      return;
    }
    for (final item in items) {
      if (item is Map<String, dynamic>) {
        _documents.add(ScanDocument.fromJson(item));
      }
    }
    _sortNewestFirst();
  }

  ScanDocument? byId(String id) {
    for (final document in _documents) {
      if (document.id == id) {
        return document;
      }
    }
    return null;
  }

  String documentDir(String id) => p.join(root.path, id);

  String pagePath(ScanDocument document, int index) {
    return p.join(documentDir(document.id), document.pageFiles[index]);
  }

  String thumbnailPath(ScanDocument document) => pagePath(document, 0);

  Future<ScanDocument> createFromImages(
    List<String> sourcePaths, {
    DateTime? now,
  }) async {
    if (sourcePaths.isEmpty) {
      throw ArgumentError('Нужна хотя бы одна страница');
    }
    await root.create(recursive: true);
    final createdAt = now ?? DateTime.now();
    final id = createdAt.microsecondsSinceEpoch.toString();
    final dir = Directory(documentDir(id));
    await dir.create(recursive: true);

    final pageFiles = <String>[];
    for (var i = 0; i < sourcePaths.length; i++) {
      final source = File(sourcePaths[i]);
      if (!await source.exists()) {
        await dir.delete(recursive: true);
        throw StateError('Файл страницы не найден: ${sourcePaths[i]}');
      }
      final fileName = _pageFileName(i, sourcePaths[i]);
      await source.copy(p.join(dir.path, fileName));
      pageFiles.add(fileName);
    }

    final document = ScanDocument(
      id: id,
      name: nextDocumentName(createdAt, _documents.map((item) => item.name)),
      createdAt: createdAt,
      updatedAt: createdAt,
      pageFiles: pageFiles,
    );
    _documents.add(document);
    _sortNewestFirst();
    await _saveIndex();
    return document;
  }

  Future<ScanDocument> rename(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Название не может быть пустым');
    }
    final index = _indexOf(id);
    final updated = _documents[index].copyWith(
      name: trimmed,
      updatedAt: DateTime.now(),
    );
    _documents[index] = updated;
    await _saveIndex();
    return updated;
  }

  Future<void> delete(String id) async {
    final index = _indexOf(id);
    _documents.removeAt(index);
    final dir = Directory(documentDir(id));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await _saveIndex();
  }

  /// Deletes one page. If it was the last page, the whole document is removed.
  /// Returns the updated document, or null when the document was removed.
  Future<ScanDocument?> deletePage(String id, int pageIndex) async {
    final index = _indexOf(id);
    final document = _documents[index];
    if (pageIndex < 0 || pageIndex >= document.pageFiles.length) {
      throw RangeError.index(pageIndex, document.pageFiles, 'pageIndex');
    }
    if (document.pageFiles.length == 1) {
      await delete(id);
      return null;
    }

    final fileName = document.pageFiles[pageIndex];
    final file = File(p.join(documentDir(id), fileName));
    if (await file.exists()) {
      await file.delete();
    }
    final pages = [...document.pageFiles]..removeAt(pageIndex);
    final updated = document.copyWith(
      pageFiles: pages,
      updatedAt: DateTime.now(),
    );
    _documents[index] = updated;
    await _saveIndex();
    return updated;
  }

  int _indexOf(String id) {
    final index = _documents.indexWhere((item) => item.id == id);
    if (index < 0) {
      throw StateError('Документ не найден');
    }
    return index;
  }

  void _sortNewestFirst() {
    _documents.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<void> _saveIndex() async {
    final payload = {
      'documents': _documents.map((item) => item.toJson()).toList(),
    };
    final temp = File('${_indexFile.path}.tmp');
    await temp.writeAsString(const JsonEncoder.withIndent('  ').convert(payload));
    await temp.rename(_indexFile.path);
  }

  String _pageFileName(int index, String sourcePath) {
    final ext = p.extension(sourcePath).toLowerCase();
    const allowed = {'.jpg', '.jpeg', '.png', '.webp', '.bmp', '.gif'};
    final safeExt = allowed.contains(ext) ? ext : '.jpg';
    return '${(index + 1).toString().padLeft(4, '0')}$safeExt';
  }
}
