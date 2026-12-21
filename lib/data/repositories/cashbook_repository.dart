import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/auth_errors.dart';
import '../models/cashbook_entry.dart';
import '../tenant_paths.dart';

class CashbookRepository {
  CashbookRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<List<CashbookEntry>> watch(String companyId) {
    return TenantPaths.transactions(_db, companyId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => CashbookEntry.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Future<void> add({
    required String companyId,
    required String createdBy,
    required String createdByName,
    required bool isReceived,
    required int amount,
    required String projectId,
    required String projectName,
    required String category,
    required String paymentMode,
    required String description,
    required String labourerName,
    required String vendorName,
    required DateTime date,
  }) async {
    try {
      await TenantPaths.transactions(_db, companyId).add({
        'type': isReceived ? 'received' : 'paid',
        'amount': amount,
        'projectId': projectId,
        'projectName': projectName,
        'category': category,
        'paymentMode': paymentMode,
        'description': description.trim(),
        'labourerName': category == 'Labour' ? labourerName.trim() : '',
        'vendorName':
            cashbookNeedsVendor(received: isReceived, category: category)
                ? vendorName.trim()
                : '',
        'siteCashId': '',
        'supervisorName': '',
        'createdBy': createdBy,
        'createdByName': createdByName,
        'createdAt': Timestamp.fromDate(_entryDate(date)),
      });
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> update({
    required String companyId,
    required String entryId,
    required String updatedBy,
    required bool isReceived,
    required int amount,
    required String projectId,
    required String projectName,
    required String category,
    required String paymentMode,
    required String description,
    required String labourerName,
    required String vendorName,
    required DateTime date,
  }) async {
    try {
      await TenantPaths.transactions(_db, companyId).doc(entryId).update({
        'type': isReceived ? 'received' : 'paid',
        'amount': amount,
        'projectId': projectId,
        'projectName': projectName,
        'category': category,
        'paymentMode': paymentMode,
        'description': description.trim(),
        'labourerName': category == 'Labour' ? labourerName.trim() : '',
        'vendorName':
            cashbookNeedsVendor(received: isReceived, category: category)
                ? vendorName.trim()
                : '',
        'updatedBy': updatedBy,
        'updatedAt': FieldValue.serverTimestamp(),
        'createdAt': Timestamp.fromDate(_entryDate(date)),
      });
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<CashbookEntry?> get({
    required String companyId,
    required String entryId,
  }) async {
    try {
      final snap =
          await TenantPaths.transactions(_db, companyId).doc(entryId).get();
      if (!snap.exists || snap.data() == null) return null;
      return CashbookEntry.fromMap(snap.id, snap.data()!);
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> delete({
    required String companyId,
    required String entryId,
  }) async {
    try {
      await TenantPaths.transactions(_db, companyId).doc(entryId).delete();
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }
}

DateTime _entryDate(DateTime date) => DateTime(date.year, date.month, date.day);
