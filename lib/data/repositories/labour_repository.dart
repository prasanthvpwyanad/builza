import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/auth_errors.dart';
import '../models/permanent_labour.dart';
import '../tenant_paths.dart';

class LabourRepository {
  LabourRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<List<PermanentLabour>> watch(String companyId) {
    return TenantPaths.labours(_db, companyId).orderBy('name').snapshots().map(
          (snap) => snap.docs.map((doc) => PermanentLabour.fromMap(doc.id, doc.data())).toList(),
        );
  }

  Future<void> add({
    required String companyId,
    required String createdBy,
    required String createdByName,
    required String name,
    required String mobile,
    required String address,
  }) async {
    try {
      await TenantPaths.labours(_db, companyId).add({
        'name': name.trim(),
        'mobile': mobile.trim(),
        'address': address.trim(),
        'createdBy': createdBy,
        'createdByName': createdByName,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> update({
    required String companyId,
    required String labourId,
    required String updatedBy,
    required String name,
    required String mobile,
    required String address,
  }) async {
    try {
      await TenantPaths.labours(_db, companyId).doc(labourId).update({
        'name': name.trim(),
        'mobile': mobile.trim(),
        'address': address.trim(),
        'updatedBy': updatedBy,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> delete({
    required String companyId,
    required String labourId,
  }) async {
    try {
      await TenantPaths.labours(_db, companyId).doc(labourId).delete();
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }
}
