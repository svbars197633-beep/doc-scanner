import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (!mounted) {
      return;
    }
    setState(() {
      _version = info.version;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: ListView(
        children: [
          const ListTile(
            leading: Icon(Icons.phone_android),
            title: Text('Хранение'),
            subtitle: Text(
              'Все документы хранятся только на этом устройстве. '
              'Нет аккаунтов, облака, аналитики и рекламы.',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.document_scanner_outlined),
            title: Text('Сканирование камерой'),
            subtitle: Text(
              'Автопоиск краёв и выравнивание страницы выполняет '
              'сканер Google ML Kit. Для него нужны сервисы Google Play. '
              'При первом запуске Play может скачать модуль сканера. '
              'Если сканер ML Kit не открывается, приложение снимает '
              'страницу обычной камерой.',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Версия'),
            subtitle: Text(_version.isEmpty ? '…' : _version),
          ),
        ],
      ),
    );
  }
}
