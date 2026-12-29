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
import 'document_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.services,
  });

  final DocumentStore store;
  final ScanServices services;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _recoverLostGalleryImport();
  }

  Future<void> _recoverLostGalleryImport() async {
    try {
      final paths = await widget.services.gallery.recoverLostImages();
      if (paths.isEmpty || !mounted) {
        return;
      }
      await _savePages(paths);
    } catch (_) {
      // Recovery is best-effort: a failed restore should not block the list.
    }
  }

  Future<void> _scanWithCamera() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final paths = await widget.services.scanner.scan();
      if (paths == null || paths.isEmpty) {
        return;
      }
      await _savePages(paths);
    } catch (scanError) {
      await _captureWithCamera(scanError);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _captureWithCamera(Object scanError) async {
    try {
      final path = await widget.services.camera.takePhoto();
      if (path == null || path.isEmpty) {
        return;
      }
      await _savePages([path]);
    } catch (cameraError) {
      _showMessage(
        'Не удалось открыть сканер. ${describeScanError(scanError)}. '
        'Камера: ${describeScanError(cameraError)}',
        long: true,
      );
    }
  }

  Future<void> _importFromGallery() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final paths = await widget.services.gallery.pickImages();
      if (paths.isEmpty) {
        return;
      }
      await _savePages(paths);
    } catch (_) {
      _showMessage('Не удалось выбрать изображения');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _savePages(List<String> paths) async {
    try {
      await widget.store.createFromImages(paths);
      if (mounted) {
        setState(() {});
      }
    } catch (_) {
      _showMessage('Не удалось сохранить документ');
    }
  }

  Future<void> _rename(ScanDocument document) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _RenameDialog(initialName: document.name),
    );
    if (name == null) {
      return;
    }
    try {
      await widget.store.rename(document.id, name);
      if (mounted) {
        setState(() {});
      }
    } catch (_) {
      _showMessage('Название не может быть пустым');
    }
  }

  Future<void> _delete(ScanDocument document) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Удалить документ?'),
          content: Text('«${document.name}» будет удалён с устройства.'),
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
    await widget.store.delete(document.id);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _share(ScanDocument document) async {
    try {
      final pages = <Uint8List>[];
      for (var i = 0; i < document.pageCount; i++) {
        pages.add(await File(widget.store.pagePath(document, i)).readAsBytes());
      }
      final bytes = await buildPdf(pages);
      final temp = await exportTempDirectory();
      final file = File(p.join(temp.path, '${safeFileName(document.name)}.pdf'));
      await file.writeAsBytes(bytes, flush: true);
      try {
        await widget.services.sharer.shareFiles(
          [file.path],
          title: document.name,
        );
      } catch (_) {
        _showMessage('Не удалось открыть меню «Поделиться»');
      }
    } catch (_) {
      _showMessage('Не удалось подготовить PDF');
    }
  }

  void _showMessage(String text, {bool long = false}) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        duration: Duration(seconds: long ? 12 : 4),
      ),
    );
  }

  Future<void> _openDocument(ScanDocument document) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => DocumentScreen(
          store: widget.store,
          services: widget.services,
          documentId: document.id,
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final documents = widget.store.documents;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'СканДок',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F766E),
            fontSize: 24,
          ),
        ),
        actions: [
          IconButton(
            key: const Key('open-settings'),
            tooltip: 'Настройки',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => const SettingsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Text(
              'Недавнее',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: documents.isEmpty
                ? const _EmptyState()
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
                    itemCount: documents.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final document = documents[index];
                      return _DocumentTile(
                        document: document,
                        thumbnailPath: widget.store.thumbnailPath(document),
                        onOpen: () => _openDocument(document),
                        onRename: () => _rename(document),
                        onShare: () => _share(document),
                        onDelete: () => _delete(document),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: _ScanActions(
        busy: _busy,
        onGallery: _importFromGallery,
        onCamera: _scanWithCamera,
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Переименовать'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Название'),
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          'Пока нет документов.\nСнимите страницу камерой или импортируйте фото из галереи.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, height: 1.4, color: Color(0xFF5C6B6A)),
        ),
      ),
    );
  }
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.document,
    required this.thumbnailPath,
    required this.onOpen,
    required this.onRename,
    required this.onShare,
    required this.onDelete,
  });

  final ScanDocument document;
  final String thumbnailPath;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: [
            _Thumbnail(path: thumbnailPath, pageCount: document.pageCount),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    document.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatDate(document.createdAt),
                    style: const TextStyle(color: Color(0xFF6B7C8A)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pageCountLabel(document.pageCount),
                    style: const TextStyle(
                      color: Color(0xFF6B7C8A),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: Key('rename-${document.id}'),
              tooltip: 'Переименовать',
              onPressed: onRename,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              key: Key('share-${document.id}'),
              tooltip: 'Поделиться',
              onPressed: onShare,
              icon: const Icon(Icons.share_outlined),
            ),
            IconButton(
              key: Key('delete-${document.id}'),
              tooltip: 'Удалить',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.path, required this.pageCount});

  final String path;
  final int pageCount;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 80,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.file(
                File(path),
                fit: BoxFit.cover,
                cacheWidth: 160,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: Color(0xFFE6EEED),
                  child: Icon(Icons.description_outlined),
                ),
              ),
            ),
          ),
          Positioned(
            right: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xCC334155),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$pageCount',
                style: const TextStyle(color: Colors.white, fontSize: 11),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanActions extends StatelessWidget {
  const _ScanActions({
    required this.busy,
    required this.onGallery,
    required this.onCamera,
  });

  final bool busy;
  final VoidCallback onGallery;
  final VoidCallback onCamera;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF0F766E),
      elevation: 4,
      borderRadius: BorderRadius.circular(32),
      child: SizedBox(
        height: 56,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('import-gallery'),
              tooltip: 'Импорт из галереи',
              onPressed: busy ? null : onGallery,
              color: Colors.white,
              icon: const Icon(Icons.photo_outlined),
            ),
            Container(width: 1, height: 28, color: Colors.white24),
            IconButton(
              key: const Key('scan-camera'),
              tooltip: 'Сканировать',
              onPressed: busy ? null : onCamera,
              color: Colors.white,
              icon: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.photo_camera_outlined),
            ),
          ],
        ),
      ),
    );
  }
}
