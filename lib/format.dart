String formatDate(DateTime value) {
  final local = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.day)}.${two(local.month)}.${local.year}';
}

String pageCountLabel(int count) {
  final mod10 = count % 10;
  final mod100 = count % 100;
  if (mod10 == 1 && mod100 != 11) {
    return '$count страница';
  }
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    return '$count страницы';
  }
  return '$count страниц';
}

String nextDocumentName(DateTime now, Iterable<String> existingNames) {
  final local = now.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  final base = 'Скан_${two(local.day)}_${two(local.month)}_${local.year}';
  final taken = existingNames.toSet();
  if (!taken.contains(base)) {
    return base;
  }
  var index = 2;
  while (taken.contains('$base($index)')) {
    index++;
  }
  return '$base($index)';
}

String safeFileName(String name) {
  final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  return cleaned.isEmpty ? 'document' : cleaned;
}
