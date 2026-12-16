import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/utils/auth_errors.dart';
import '../../core/utils/join_code.dart';
import '../../core/utils/validators.dart';
import '../models/app_user.dart';
import '../models/customer_photo.dart';
import '../tenant_paths.dart';

class CustomerRepository {
  CustomerRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> _codes() => _db.collection('customerCodes');

  CollectionReference<Map<String, dynamic>> _photos(String companyId, String projectId) =>
      TenantPaths.projects(_db, companyId).doc(projectId).collection('photos');

  Future<String> createInvite({
    required String companyId,
    required String projectId,
    required String createdBy,
  }) async {
    final code = generateJoinCode();
    try {
      await _codes().doc(code).set({
        'companyId': companyId,
        'projectId': projectId,
        'createdBy': createdBy,
        'used': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
    return code;
  }

  Future<void> removeFromProject({
    required String companyId,
    required String projectId,
    required String customerUid,
  }) async {
    if (companyId.isEmpty || projectId.isEmpty || customerUid.isEmpty) {
      throw const AuthFailure('Could not remove that customer.');
    }
    final userRef = TenantPaths.user(_db, customerUid);
    final projectRef = TenantPaths.projects(_db, companyId).doc(projectId);
    try {
      await _db.runTransaction((tx) async {
        final userSnap = await tx.get(userRef);
        if (!userSnap.exists) throw const AuthFailure('That customer could not be found.');
        final data = userSnap.data() ?? {};
        if (data['role'] != UserPrivileges.customer) {
          throw const AuthFailure('That person is not a customer.');
        }
        final remaining = [
          for (final id in (data['projectIds'] as List?) ?? const [])
            if (id is String && id.trim().isNotEmpty && id.trim() != projectId) id.trim(),
        ];
        tx.update(userRef, {'projectIds': remaining});
        tx.update(projectRef, {
          'customerUids': FieldValue.arrayRemove([customerUid]),
        });
      });
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> join({
    required String name,
    required String email,
    required String password,
    required String code,
  }) async {
    final displayName = name.trim();
    final nameError = validatePersonName(displayName);
    if (nameError != null) throw AuthFailure(nameError);
    final emailError = validateEmail(email);
    if (emailError != null) throw AuthFailure(emailError);
    if (password.length < 8) throw const AuthFailure('Password must be at least 8 characters.');
    final referral = normalizeJoinCode(code);
    if (!isValidJoinCode(referral)) {
      throw const AuthFailure('Enter the 8-character referral code.');
    }

    UserCredential? credential;
    try {
      credential = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      final created = credential.user;
      if (created == null) throw const AuthFailure('Could not create the customer account.');
      await created.updateDisplayName(displayName);
      await _db.runTransaction((tx) async {
        final codeRef = _codes().doc(referral);
        final snap = await tx.get(codeRef);
        if (!snap.exists) throw const AuthFailure('That referral code was not found.');
        final data = snap.data() ?? {};
        if (data['used'] == true) throw const AuthFailure('That referral code has already been used.');
        final companyId = (data['companyId'] as String? ?? '').trim();
        final projectId = (data['projectId'] as String? ?? '').trim();
        if (companyId.isEmpty || projectId.isEmpty) {
          throw const AuthFailure('That referral code is not linked to a project.');
        }
        tx.update(codeRef, {
          'used': true,
          'usedBy': created.uid,
          'usedAt': FieldValue.serverTimestamp(),
        });
        tx.set(TenantPaths.user(_db, created.uid), {
          'companyId': companyId,
          'email': email.trim().toLowerCase(),
          'displayName': displayName,
          'role': UserPrivileges.customer,
          'projectIds': [projectId],
          'referralCode': referral,
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.update(TenantPaths.projects(_db, companyId).doc(projectId), {
          'customerUids': FieldValue.arrayUnion([created.uid]),
        });
      });
    } catch (error) {
      final created = credential?.user;
      if (created != null) {
        try {
          await created.delete();
        } catch (_) {}
      }
      if (error is AuthFailure) rethrow;
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Stream<List<CustomerPhoto>> watchPhotos({
    required String companyId,
    required String projectId,
  }) {
    return _photos(companyId, projectId).snapshots().map((snap) {
      final photos = snap.docs
          .map((doc) => CustomerPhoto.fromMap(doc.id, doc.data()))
          .where((photo) => photo.hasImage)
          .toList();
      photos.sort((a, b) {
        final ad = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return photos;
    });
  }

  Future<void> addPhoto({
    required String companyId,
    required String projectId,
    required String uploadedBy,
    required String uploadedByName,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    if (bytes.isEmpty) throw const AuthFailure('Could not read that image.');
    if (bytes.length > 800 * 1024) {
      throw const AuthFailure('That photo is too large. Choose a smaller one.');
    }
    if (!contentType.startsWith('image/')) throw const AuthFailure('Choose a photo.');
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    try {
      await _photos(companyId, projectId).doc(id).set({
        'image': Blob(bytes),
        'contentType': contentType,
        'fileName': fileName.trim().isEmpty ? 'photo.jpg' : fileName.trim(),
        'uploadedBy': uploadedBy,
        'uploadedByName': uploadedByName.trim().isEmpty ? 'Customer' : uploadedByName.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw AuthFailure(describeFirebaseError(error));
    }
  }
}
