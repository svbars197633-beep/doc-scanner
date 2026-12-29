import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import '../data/document_store.dart';
import '../data/export_dir.dart';
import '../data/pdf_export.dart';
import '../format.dart';
import '../models/scan_document.dart';
import '../services/scan_services.dart';

class DocumentScreen extends StatefulWidget {
  const DocumentScreen({
    super.key,
    required this.store,
    required this.services,
    required this.documentId,
  });

  final DocumentStore store;
  final ScanServices services;
  final String documentId;

  @override
  State<DocumentScreen> createState() => _DocumentScreenState();
}

class _DocumentScreenState extends State<DocumentScreen> {
  bool _busy = false;

  ScanDocument? get _document => widget.store.byId(widget.documentId);

  Future<void> _deletePage(int index) async {
    final document = _document;
    if (document == null) {
      return;
    }
    final lastPage = document.pageCount == 1;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(lastPage ? 'Удалить документ?' : 'Удалить страницу?'),
          content: Text(
            lastPage
                ? 'Это последняя страница. Документ «${document.name}» будет удалён.'
                : 'Страница ${index + 1} будет удалена.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Удалить'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }
    final updated = await widget.store.deletePage(document.id, index);
    if (!mounted) {
      return;
    }
    if (updated == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {});
  }

  Future<void> _export({required bool asPdf}) async {
    final document = _document;
    if (document == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final paths = asPdf ? [await _writePdf(document)] : await _jpgPaths(document);
      try {
        await widget.services.sharer.shareFiles(paths, title: document.name);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Не удалось открыть меню «Поделиться»')),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              asPdf
                  ? 'Не удалось экспортировать PDF'
                  : 'Не удалось экспортировать JPG',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<String> _writePdf(ScanDocument document) async {
    final pages = <Uint8List>[];
    for (var i = 0; i < document.pageCount; i++) {
      pages.add(await File(widget.store.pagePath(document, i)).readAsBytes());
    }
    final bytes = await buildPdf(pages);
    final temp = await exportTempDirectory();
    final file = File(p.join(temp.path, '${safeFileName(document.name)}.pdf'));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<List<String>> _jpgPaths(ScanDocument document) async {
    final temp = await exportTempDirectory();
    final dir = Directory(p.join(temp.path, 'export_${document.id}'));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await dir.create(recursive: true);

    final paths = <String>[];
    final base = safeFileName(document.name);
    for (var i = 0; i < document.pageCount; i++) {
      final source = File(widget.store.pagePath(document, i));
      final ext = p.extension(source.path).toLowerCase();
      final suffix = document.pageCount == 1 ? '' : '_${i + 1}';
      final target = File(p.join(dir.path, '$base$suffix$ext'));
      await source.copy(target.path);
      paths.add(target.path);
    }
    return paths;
  }

  Future<void> _openExportSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Экспорт',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              ListTile(
                key: const Key('export-pdf'),
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: const Text('PDF'),
                subtitle: const Text('Все страницы одним файлом'),
                onTap: () => Navigator.pop(context, 'pdf'),
              ),
              ListTile(
                key: const Key('export-jpg'),
                leading: const Icon(Icons.image_outlined),
                title: const Text('JPG'),
                subtitle: const Text('Каждая страница отдельным файлом'),
                onTap: () => Navigator.pop(context, 'jpg'),
              ),
            ],
          ),
        );
      },
    );
    if (choice == 'pdf') {
      await _export(asPdf: true);
    } else if (choice == 'jpg') {
      await _export(asPdf: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final document = _document;
    if (document == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Документ')),
        body: const Center(child: Text('Документ удалён')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(document.name),
        actions: [
          IconButton(
            key: const Key('document-export'),
            tooltip: 'Экспорт',
            onPressed: _busy ? null : _openExportSheet,
            icon: const Icon(Icons.ios_share),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: document.pageCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final path = widget.store.pagePath(document, index);
          return Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Image.file(
                  File(path),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox(
                    height: 180,
                    child: Center(child: Text('Не удалось открыть страницу')),
                  ),
                ),
                ListTile(
                  title: Text('Страница ${index + 1}'),
                  trailing: IconButton(
                    key: Key('delete-page-$index'),
                    tooltip: 'Удалить страницу',
                    onPressed: () => _deletePage(index),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
