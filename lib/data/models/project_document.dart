import 'dart:typed_data';

class ProjectDocument {
  const ProjectDocument({
    required this.id,
    required this.name,
    required this.kind,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
    this.storagePath = '',
    this.downloadUrl = '',
    this.storedIn = '',
  });

  final String id;
  final String name;
  final String kind;
  final String fileName;
  final String contentType;
  final int sizeBytes;
  final String storagePath;
  final String downloadUrl;
  final String storedIn;

  bool get isStoredWithProject => storedIn == 'project';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'kind': kind,
      'fileName': fileName,
      'contentType': contentType,
      'sizeBytes': sizeBytes,
      'storagePath': storagePath,
      'downloadUrl': downloadUrl,
      if (storedIn.isNotEmpty) 'storedIn': storedIn,
    };
  }

  static List<ProjectDocument> listFrom(dynamic value) {
    if (value is! List) return const [];
    final documents = <ProjectDocument>[];
    for (final item in value) {
      if (item is! Map) continue;
      final document = ProjectDocument.fromMap(Map<String, dynamic>.from(item));
      if (document.id.isEmpty) continue;
      if (document.downloadUrl.isEmpty && !document.isStoredWithProject) continue;
      documents.add(document);
    }
    return documents;
  }

  factory ProjectDocument.fromMap(Map<String, dynamic> data) {
    final fileName = (data['fileName'] as String? ?? data['name'] as String? ?? '').trim();
    return ProjectDocument(
      id: (data['id'] as String? ?? '').trim(),
      name: (data['name'] as String? ?? fileName).trim(),
      kind: (data['kind'] as String? ?? 'Other').trim(),
      fileName: fileName,
      contentType: (data['contentType'] as String? ?? 'application/octet-stream').trim(),
      sizeBytes: data['sizeBytes'] is num ? (data['sizeBytes'] as num).round() : 0,
      storagePath: (data['storagePath'] as String? ?? '').trim(),
      downloadUrl: (data['downloadUrl'] as String? ?? '').trim(),
      storedIn: (data['storedIn'] as String? ?? '').trim(),
    );
  }
}

/// A file chosen on this device, before it is stored for the project.
class ProjectFileUpload {
  const ProjectFileUpload({
    required this.kind,
    required this.fileName,
    required this.bytes,
    required this.contentType,
  });

  final String kind;
  final String fileName;
  final Uint8List bytes;
  final String contentType;
}
