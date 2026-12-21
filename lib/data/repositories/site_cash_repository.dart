import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/auth_errors.dart';
import '../models/cashbook_entry.dart';
import '../models/site_cash.dart';
import '../tenant_paths.dart';

class SiteCashRepository {
  SiteCashRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<List<SiteCashMove>> watchMoves(String companyId) {
    return TenantPaths.siteCash(_db, companyId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => SiteCashMove.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Stream<List<SiteCashBalance>> watchBalances(String companyId) {
    return TenantPaths.siteCashBalances(_db, companyId).snapshots().map(
          (snap) => snap.docs
              .map((doc) => SiteCashBalance.fromMap(doc.id, doc.data()))
              .toList()
            ..sort((a, b) => a.supervisorName
                .toLowerCase()
                .compareTo(b.supervisorName.toLowerCase())),
        );
  }

  Future<void> giveCash({
    required String companyId,
    required String createdBy,
    required String createdByName,
    required String supervisorId,
    required String supervisorName,
    required int amount,
    required String description,
    required DateTime date,
  }) async {
    try {
      final moveRef = TenantPaths.siteCash(_db, companyId).doc();
      final balanceRef =
          TenantPaths.siteCashBalances(_db, companyId).doc(supervisorId);
      await _db.runTransaction((tx) async {
        final balanceSnap = await tx.get(balanceRef);
        final current = _balanceOf(balanceSnap);
        tx.set(balanceRef, {
          'supervisorId': supervisorId,
          'supervisorName': supervisorName,
          'balance': current + amount,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(moveRef, {
          'type': 'give',
          'amount': amount,
          'supervisorId': supervisorId,
          'supervisorName': supervisorName,
          'projectId': '',
          'projectName': '',
          'category': '',
          'description': description.trim(),
          'labourerName': '',
          'vendorName': '',
          'cashbookEntryId': '',
          'createdBy': createdBy,
          'createdByName': createdByName,
          'createdAt': Timestamp.fromDate(_entryDate(date)),
        });
      });
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> returnCash({
    required String companyId,
    required String createdBy,
    required String createdByName,
    required String supervisorId,
    required String supervisorName,
    required int amount,
    required String description,
    required DateTime date,
  }) async {
    try {
      final moveRef = TenantPaths.siteCash(_db, companyId).doc();
      final balanceRef =
          TenantPaths.siteCashBalances(_db, companyId).doc(supervisorId);
      await _db.runTransaction((tx) async {
        final balanceSnap = await tx.get(balanceRef);
        final current = _balanceOf(balanceSnap);
        if (current < amount) {
          throw const AuthFailure(
              'That supervisor does not have enough site cash to return.');
        }
        tx.set(balanceRef, {
          'supervisorId': supervisorId,
          'supervisorName': supervisorName,
          'balance': current - amount,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(moveRef, {
          'type': 'return',
          'amount': amount,
          'supervisorId': supervisorId,
          'supervisorName': supervisorName,
          'projectId': '',
          'projectName': '',
          'category': '',
          'description': description.trim(),
          'labourerName': '',
          'vendorName': '',
          'cashbookEntryId': '',
          'createdBy': createdBy,
          'createdByName': createdByName,
          'createdAt': Timestamp.fromDate(_entryDate(date)),
        });
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> addExpense({
    required String companyId,
    required String createdBy,
    required String createdByName,
    required String supervisorId,
    required String supervisorName,
    required int amount,
    required String projectId,
    required String projectName,
    required String category,
    required String description,
    required String labourerName,
    required String vendorName,
    required DateTime date,
  }) async {
    try {
      final moveRef = TenantPaths.siteCash(_db, companyId).doc();
      final cashbookRef = TenantPaths.transactions(_db, companyId).doc();
      final balanceRef =
          TenantPaths.siteCashBalances(_db, companyId).doc(supervisorId);
      await _db.runTransaction((tx) async {
        final balanceSnap = await tx.get(balanceRef);
        final current = _balanceOf(balanceSnap);
        if (current < amount) {
          throw const AuthFailure(
              'That supervisor does not have enough site cash for this expense.');
        }
        tx.set(balanceRef, {
          'supervisorId': supervisorId,
          'supervisorName': supervisorName,
          'balance': current - amount,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(cashbookRef, {
          'type': 'paid',
          'amount': amount,
          'projectId': projectId,
          'projectName': projectName,
          'category': category,
          'paymentMode': 'Cash',
          'description': description.trim(),
          'labourerName': category == 'Labour' ? labourerName.trim() : '',
          'vendorName': cashbookNeedsVendor(received: false, category: category)
              ? vendorName.trim()
              : '',
          'siteCashId': moveRef.id,
          'supervisorName': supervisorName,
          'createdBy': createdBy,
          'createdByName': createdByName,
          'createdAt': Timestamp.fromDate(_entryDate(date)),
        });
        tx.set(moveRef, {
          'type': 'expense',
          'amount': amount,
          'supervisorId': supervisorId,
          'supervisorName': supervisorName,
          'projectId': projectId,
          'projectName': projectName,
          'category': category,
          'description': description.trim(),
          'labourerName': category == 'Labour' ? labourerName.trim() : '',
          'vendorName': cashbookNeedsVendor(received: false, category: category)
              ? vendorName.trim()
              : '',
          'cashbookEntryId': cashbookRef.id,
          'createdBy': createdBy,
          'createdByName': createdByName,
          'createdAt': Timestamp.fromDate(_entryDate(date)),
        });
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> deleteMove({
    required String companyId,
    required String moveId,
  }) async {
    try {
      final moveRef = TenantPaths.siteCash(_db, companyId).doc(moveId);
      await _db.runTransaction((tx) async {
        final moveSnap = await tx.get(moveRef);
        if (!moveSnap.exists) {
          throw const AuthFailure('That site cash entry could not be found.');
        }
        final move = SiteCashMove.fromMap(moveSnap.id, moveSnap.data()!);
        final balanceRef =
            TenantPaths.siteCashBalances(_db, companyId).doc(move.supervisorId);
        final balanceSnap = await tx.get(balanceRef);
        final current = _balanceOf(balanceSnap);
        final next =
            move.isGive ? current - move.amount : current + move.amount;
        if (next < 0) {
          throw const AuthFailure(
              'This cash was already used. Delete the later site expenses first.');
        }
        DocumentSnapshot<Map<String, dynamic>>? cashbookSnap;
        DocumentReference<Map<String, dynamic>>? cashbookRef;
        if (move.cashbookEntryId.isNotEmpty) {
          cashbookRef = TenantPaths.transactions(_db, companyId)
              .doc(move.cashbookEntryId);
          cashbookSnap = await tx.get(cashbookRef);
        }
        tx.set(balanceRef, {
          'supervisorId': move.supervisorId,
          'supervisorName': move.supervisorName,
          'balance': next,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.delete(moveRef);
        if (cashbookRef != null && cashbookSnap?.exists == true) {
          tx.delete(cashbookRef);
        }
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }
}

int _balanceOf(DocumentSnapshot<Map<String, dynamic>> snap) {
  return (snap.data()?['balance'] as num?)?.toInt() ?? 0;
}

DateTime _entryDate(DateTime date) => DateTime(date.year, date.month, date.day);
