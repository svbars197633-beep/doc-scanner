class ScanDocument {
  const ScanDocument({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.pageFiles,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<String> pageFiles;

  int get pageCount => pageFiles.length;

  ScanDocument copyWith({
    String? name,
    DateTime? updatedAt,
    List<String>? pageFiles,
  }) {
    return ScanDocument(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      pageFiles: pageFiles ?? this.pageFiles,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'name': name,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'pageFiles': pageFiles,
    };
  }

  factory ScanDocument.fromJson(Map<String, Object?> json) {
    final pages = (json['pageFiles'] as List<dynamic>? ?? const [])
        .map((item) => item as String)
        .toList();
    return ScanDocument(
      id: json['id'] as String,
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      pageFiles: pages,
    );
  }
}
