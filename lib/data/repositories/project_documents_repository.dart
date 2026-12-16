import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../core/utils/auth_errors.dart';
import '../models/project_document.dart';
import '../tenant_paths.dart';

class ProjectDocumentsRepository {
  ProjectDocumentsRepository({
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  static const _partSize = 700 * 1024;

  CollectionReference<Map<String, dynamic>> _files(String companyId, String projectId) =>
      TenantPaths.projects(_db, companyId).doc(projectId).collection('files');

  Future<ProjectDocument> upload({
    required String companyId,
    required String projectId,
    required ProjectFileUpload file,
    required int index,
  }) async {
    if (file.bytes.isEmpty) {
      throw const AuthFailure('Could not read that file.');
    }
    if (file.bytes.length > maxProjectDocumentBytes) {
      throw const AuthFailure('Each file must be under 15 MB.');
    }
    final id = '${DateTime.now().microsecondsSinceEpoch}-$index';
    final fileRef = _files(companyId, projectId).doc(id);
    final partCount = (file.bytes.length / _partSize).ceil();
    try {
      final batch = _db.batch();
      batch.set(fileRef, {
        'fileName': file.fileName,
        'contentType': file.contentType,
        'sizeBytes': file.bytes.length,
        'partCount': partCount,
      });
      for (var part = 0; part < partCount; part++) {
        final start = part * _partSize;
        final end = start + _partSize > file.bytes.length ? file.bytes.length : start + _partSize;
        batch.set(fileRef.collection('parts').doc('$part'), {
          'bytes': Blob(Uint8List.sublistView(file.bytes, start, end)),
        });
      }
      await batch.commit();
      return ProjectDocument(
        id: id,
        name: file.fileName,
        kind: file.kind,
        fileName: file.fileName,
        contentType: file.contentType,
        sizeBytes: file.bytes.length,
        storedIn: 'project',
      );
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<Uint8List> loadBytes({
    required String companyId,
    required String projectId,
    required String documentId,
  }) async {
    try {
      final fileRef = _files(companyId, projectId).doc(documentId);
      final snap = await fileRef.get();
      final count = (snap.data()?['partCount'] as num?)?.toInt() ?? 0;
      if (!snap.exists || count <= 0) {
        throw const AuthFailure('That document could not be opened.');
      }
      final bytes = BytesBuilder(copy: false);
      for (var part = 0; part < count; part++) {
        final piece = await fileRef.collection('parts').doc('$part').get();
        final data = piece.data()?['bytes'];
        if (data is! Blob || data.bytes.isEmpty) {
          throw const AuthFailure('That document could not be opened.');
        }
        bytes.add(data.bytes);
      }
      return bytes.toBytes();
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> deleteStored({
    required String companyId,
    required String projectId,
    required ProjectDocument document,
  }) async {
    if (document.isStoredWithProject) {
      try {
        final fileRef = _files(companyId, projectId).doc(document.id);
        final parts = await fileRef.collection('parts').get();
        final batch = _db.batch();
        for (final part in parts.docs) {
          batch.delete(part.reference);
        }
        batch.delete(fileRef);
        await batch.commit();
      } catch (error) {
        if (error is AuthFailure) rethrow;
        throw AuthFailure(describeFirebaseError(error));
      }
      return;
    }
    await deleteFile(document.storagePath);
  }

  Future<void> deleteFile(String storagePath) async {
    final path = storagePath.trim();
    if (!path.startsWith('companies/')) return;
    try {
      await _storage.ref(path).delete();
    } on FirebaseException catch (error) {
      if (error.code == 'object-not-found') return;
      throw AuthFailure(describeFirebaseError(error));
    }
  }
}

const int maxProjectDocumentBytes = 15 * 1024 * 1024;
