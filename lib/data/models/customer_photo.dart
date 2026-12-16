import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

class CustomerPhoto {
  CustomerPhoto({
    required this.id,
    required this.downloadUrl,
    required this.storagePath,
    required this.uploadedByName,
    this.contentType = 'image/jpeg',
    Uint8List? bytes,
    this.createdAt,
  }) : bytes = bytes ?? Uint8List(0);

  final String id;
  final String downloadUrl;
  final String storagePath;
  final String uploadedByName;
  final String contentType;
  final Uint8List bytes;
  final DateTime? createdAt;

  bool get hasImage => bytes.isNotEmpty || downloadUrl.isNotEmpty;

  factory CustomerPhoto.fromMap(String id, Map<String, dynamic> data) {
    final created = data['createdAt'];
    final image = data['image'];
    return CustomerPhoto(
      id: id,
      downloadUrl: (data['downloadUrl'] as String? ?? '').trim(),
      storagePath: (data['storagePath'] as String? ?? '').trim(),
      uploadedByName: (data['uploadedByName'] as String? ?? '').trim(),
      contentType: (data['contentType'] as String? ?? 'image/jpeg').trim(),
      bytes: image is Blob ? image.bytes : Uint8List(0),
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}
