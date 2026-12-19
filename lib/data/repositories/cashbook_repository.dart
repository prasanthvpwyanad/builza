import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/auth_errors.dart';
import '../models/cashbook_entry.dart';
import '../tenant_paths.dart';

class CashbookRepository {
  CashbookRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const _partSize = 700 * 1024;

  Stream<List<CashbookEntry>> watch(String companyId) {
    return TenantPaths.transactions(_db, companyId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs.map((doc) => CashbookEntry.fromMap(doc.id, doc.data())).toList(),
        );
  }

  Future<String> add({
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
    required DateTime date,
    CashbookBillUpload? bill,
  }) async {
    final entryRef = TenantPaths.transactions(_db, companyId).doc();
    final storedBill = category == 'Material' ? bill : null;
    try {
      if (storedBill != null) {
        await _writeBillParts(companyId: companyId, entryId: entryRef.id, bill: storedBill);
      }
      await entryRef.set({
        'type': isReceived ? 'received' : 'paid',
        'amount': amount,
        'projectId': projectId,
        'projectName': projectName,
        'category': category,
        'paymentMode': paymentMode,
        'description': description.trim(),
        'labourerName': category == 'Labour' ? labourerName.trim() : '',
        'createdBy': createdBy,
        'createdByName': createdByName,
        'createdAt': Timestamp.fromDate(_entryDate(date)),
        ..._billFields(storedBill),
      });
      return entryRef.id;
    } catch (error) {
      if (storedBill != null) {
        try {
          await _deleteBillParts(companyId: companyId, entryId: entryRef.id);
        } catch (_) {}
      }
      if (error is AuthFailure) rethrow;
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
    required DateTime date,
    CashbookBillUpload? bill,
    bool removeBill = false,
  }) async {
    try {
      final entryRef = TenantPaths.transactions(_db, companyId).doc(entryId);
      final existing = await entryRef.get();
      final current = existing.data() ?? const <String, dynamic>{};
      final keepBill = category == 'Material' && bill == null && !removeBill;
      final nextBill = category == 'Material' ? bill : null;
      final clearBill = !keepBill && nextBill == null;
      final previousCount = (current['billPartCount'] as num?)?.toInt() ?? 0;

      if (nextBill != null) {
        await _writeBillParts(companyId: companyId, entryId: entryId, bill: nextBill);
        final nextCount = (nextBill.bytes.length / _partSize).ceil();
        await _deleteBillParts(companyId: companyId, entryId: entryId, fromPart: nextCount);
      } else if (clearBill && previousCount > 0) {
        await _deleteBillParts(companyId: companyId, entryId: entryId);
      }

      await entryRef.update({
        'type': isReceived ? 'received' : 'paid',
        'amount': amount,
        'projectId': projectId,
        'projectName': projectName,
        'category': category,
        'paymentMode': paymentMode,
        'description': description.trim(),
        'labourerName': category == 'Labour' ? labourerName.trim() : '',
        'updatedBy': updatedBy,
        'updatedAt': FieldValue.serverTimestamp(),
        'createdAt': Timestamp.fromDate(_entryDate(date)),
        if (keepBill) ...{
          'billFileName': current['billFileName'] ?? '',
          'billContentType': current['billContentType'] ?? '',
          'billSizeBytes': current['billSizeBytes'] ?? 0,
          'billPartCount': current['billPartCount'] ?? 0,
        } else
          ..._billFields(nextBill),
      });
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<Uint8List> loadBill({
    required String companyId,
    required String entryId,
  }) async {
    try {
      final entryRef = TenantPaths.transactions(_db, companyId).doc(entryId);
      final snap = await entryRef.get();
      final count = (snap.data()?['billPartCount'] as num?)?.toInt() ?? 0;
      if (!snap.exists || count <= 0) {
        throw const AuthFailure('That bill could not be opened.');
      }
      final bytes = BytesBuilder(copy: false);
      for (var part = 0; part < count; part++) {
        final piece = await entryRef.collection('billParts').doc('$part').get();
        final data = piece.data()?['bytes'];
        if (data is! Blob || data.bytes.isEmpty) {
          throw const AuthFailure('That bill could not be opened.');
        }
        bytes.add(data.bytes);
      }
      return bytes.toBytes();
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> delete({
    required String companyId,
    required String entryId,
  }) async {
    try {
      await _deleteBillParts(companyId: companyId, entryId: entryId);
      await TenantPaths.transactions(_db, companyId).doc(entryId).delete();
    } catch (error) {
      if (error is AuthFailure) rethrow;
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> _writeBillParts({
    required String companyId,
    required String entryId,
    required CashbookBillUpload bill,
  }) async {
    if (bill.bytes.isEmpty) {
      throw const AuthFailure('Could not read that bill.');
    }
    if (bill.bytes.length > maxCashbookBillBytes) {
      throw const AuthFailure('The bill must be under 15 MB.');
    }
    final partCount = (bill.bytes.length / _partSize).ceil();
    final entryRef = TenantPaths.transactions(_db, companyId).doc(entryId);
    final batch = _db.batch();
    for (var part = 0; part < partCount; part++) {
      final start = part * _partSize;
      final end = start + _partSize > bill.bytes.length ? bill.bytes.length : start + _partSize;
      batch.set(entryRef.collection('billParts').doc('$part'), {
        'bytes': Blob(Uint8List.sublistView(bill.bytes, start, end)),
      });
    }
    await batch.commit();
  }

  Future<void> _deleteBillParts({
    required String companyId,
    required String entryId,
    int fromPart = 0,
  }) async {
    final parts = await TenantPaths.transactions(_db, companyId).doc(entryId).collection('billParts').get();
    final stale = parts.docs.where((part) {
      final index = int.tryParse(part.id) ?? -1;
      return index >= fromPart;
    }).toList();
    if (stale.isEmpty) return;
    final batch = _db.batch();
    for (final part in stale) {
      batch.delete(part.reference);
    }
    await batch.commit();
  }
}

Map<String, dynamic> _billFields(CashbookBillUpload? bill) {
  if (bill == null) {
    return {
      'billFileName': '',
      'billContentType': '',
      'billSizeBytes': 0,
      'billPartCount': 0,
    };
  }
  const partSize = 700 * 1024;
  return {
    'billFileName': bill.fileName,
    'billContentType': bill.contentType,
    'billSizeBytes': bill.bytes.length,
    'billPartCount': (bill.bytes.length / partSize).ceil(),
  };
}

DateTime _entryDate(DateTime date) => DateTime(date.year, date.month, date.day);
