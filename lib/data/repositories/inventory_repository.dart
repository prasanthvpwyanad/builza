import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/auth_errors.dart';
import '../models/material_stock.dart';
import '../tenant_paths.dart';

class InventoryRepository {
  InventoryRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<List<MaterialStock>> watchStock(String companyId) {
    return TenantPaths.materialStock(_db, companyId).snapshots().map(
          (snap) => snap.docs
              .map((doc) => MaterialStock.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Stream<List<MaterialMove>> watchMoves(String companyId) {
    return TenantPaths.materialMoves(_db, companyId)
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => MaterialMove.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Stream<List<DailyWork>> watchDailyWorks(String companyId) {
    return TenantPaths.dailyWorks(_db, companyId)
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => DailyWork.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Future<void> addPurchase({
    required String companyId,
    required String createdBy,
    required String createdByName,
    required String projectId,
    required String projectName,
    required String materialName,
    required String unit,
    required double quantity,
    required int amount,
    required String note,
    required String vendorName,
    required String vendorPhone,
    required String vendorPlace,
    required DateTime date,
  }) async {
    final stockRef = TenantPaths.materialStock(_db, companyId)
        .doc(stockDocId(projectId, materialName, unit));
    final moveRef = TenantPaths.materialMoves(_db, companyId).doc();
    try {
      await _db.runTransaction((tx) async {
        final current = await tx.get(stockRef);
        final existing = (current.data()?['quantity'] as num?)?.toDouble() ?? 0;
        tx.set(stockRef, {
          'projectId': projectId,
          'projectName': projectName,
          'materialName': materialName.trim(),
          'unit': unit.trim(),
          'quantity': existing + quantity,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(moveRef, {
          'type': 'purchase',
          'projectId': projectId,
          'projectName': projectName,
          'materialName': materialName.trim(),
          'unit': unit.trim(),
          'quantity': quantity,
          'amount': amount,
          'note': note.trim(),
          'vendorName': vendorName.trim(),
          'vendorPhone': vendorPhone.trim(),
          'vendorPlace': vendorPlace.trim(),
          'createdBy': createdBy,
          'createdByName': createdByName,
          'date': Timestamp.fromDate(_day(date)),
        });
      });
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> addDailyWork({
    required String companyId,
    required String createdBy,
    required String createdByName,
    required String projectId,
    required String projectName,
    required String workNote,
    required List<DailyWorkMaterial> materials,
    required List<DailyWorkLabour> labours,
    required DateTime date,
  }) async {
    final workRef = TenantPaths.dailyWorks(_db, companyId).doc();
    try {
      await _db.runTransaction((tx) async {
        final stockRefs = [
          for (final item in materials)
            TenantPaths.materialStock(_db, companyId)
                .doc(stockDocId(projectId, item.materialName, item.unit)),
        ];
        final snaps = <DocumentSnapshot<Map<String, dynamic>>>[];
        for (final ref in stockRefs) {
          snaps.add(await tx.get(ref));
        }
        for (var i = 0; i < materials.length; i++) {
          final available =
              (snaps[i].data()?['quantity'] as num?)?.toDouble() ?? 0;
          if (available + 0.0001 < materials[i].quantity) {
            throw AuthFailure(
              'Not enough ${materials[i].materialName} on $projectName. Stock is ${formatQuantity(available)} ${materials[i].unit}.',
            );
          }
        }
        for (var i = 0; i < materials.length; i++) {
          final item = materials[i];
          final available =
              (snaps[i].data()?['quantity'] as num?)?.toDouble() ?? 0;
          tx.set(stockRefs[i], {
            'projectId': projectId,
            'projectName': projectName,
            'materialName': item.materialName.trim(),
            'unit': item.unit.trim(),
            'quantity': available - item.quantity,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          final moveRef = TenantPaths.materialMoves(_db, companyId).doc();
          tx.set(moveRef, {
            'type': 'usage',
            'projectId': projectId,
            'projectName': projectName,
            'materialName': item.materialName.trim(),
            'unit': item.unit.trim(),
            'quantity': item.quantity,
            'dailyWorkId': workRef.id,
            'note': workNote.trim(),
            'createdBy': createdBy,
            'createdByName': createdByName,
            'date': Timestamp.fromDate(_day(date)),
          });
        }
        tx.set(workRef, {
          'projectId': projectId,
          'projectName': projectName,
          'workNote': workNote.trim(),
          'materials': [for (final item in materials) item.toMap()],
          'labours': [for (final item in labours) item.toMap()],
          'createdBy': createdBy,
          'createdByName': createdByName,
          'date': Timestamp.fromDate(_day(date)),
        });
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> transfer({
    required String companyId,
    required String createdBy,
    required String createdByName,
    required String fromProjectId,
    required String fromProjectName,
    required String toProjectId,
    required String toProjectName,
    required String materialName,
    required String unit,
    required double quantity,
    required String note,
    required DateTime date,
  }) async {
    final fromRef = TenantPaths.materialStock(_db, companyId)
        .doc(stockDocId(fromProjectId, materialName, unit));
    final toRef = TenantPaths.materialStock(_db, companyId)
        .doc(stockDocId(toProjectId, materialName, unit));
    final moveRef = TenantPaths.materialMoves(_db, companyId).doc();
    try {
      await _db.runTransaction((tx) async {
        final fromSnap = await tx.get(fromRef);
        final toSnap = await tx.get(toRef);
        final available =
            (fromSnap.data()?['quantity'] as num?)?.toDouble() ?? 0;
        if (available + 0.0001 < quantity) {
          throw AuthFailure(
            'Not enough $materialName on $fromProjectName. Stock is ${formatQuantity(available)} $unit.',
          );
        }
        final destination =
            (toSnap.data()?['quantity'] as num?)?.toDouble() ?? 0;
        tx.set(fromRef, {
          'projectId': fromProjectId,
          'projectName': fromProjectName,
          'materialName': materialName.trim(),
          'unit': unit.trim(),
          'quantity': available - quantity,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(toRef, {
          'projectId': toProjectId,
          'projectName': toProjectName,
          'materialName': materialName.trim(),
          'unit': unit.trim(),
          'quantity': destination + quantity,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(moveRef, {
          'type': 'transfer',
          'projectId': fromProjectId,
          'projectName': fromProjectName,
          'fromProjectId': fromProjectId,
          'fromProjectName': fromProjectName,
          'toProjectId': toProjectId,
          'toProjectName': toProjectName,
          'materialName': materialName.trim(),
          'unit': unit.trim(),
          'quantity': quantity,
          'note': note.trim(),
          'createdBy': createdBy,
          'createdByName': createdByName,
          'date': Timestamp.fromDate(_day(date)),
        });
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> updatePurchase({
    required String companyId,
    required String moveId,
    required String updatedBy,
    required String projectId,
    required String projectName,
    required String materialName,
    required String unit,
    required double quantity,
    required int amount,
    required String note,
    required String vendorName,
    required String vendorPhone,
    required String vendorPlace,
    required DateTime date,
  }) async {
    final moveRef = TenantPaths.materialMoves(_db, companyId).doc(moveId);
    try {
      await _db.runTransaction((tx) async {
        final moveSnap = await tx.get(moveRef);
        final old = _purchaseFrom(moveSnap);
        final lines = <String, _StockChange>{};
        _addStockChange(
          lines,
          companyId: companyId,
          projectId: old.projectId,
          projectName: old.projectName,
          materialName: old.materialName,
          unit: old.unit,
          delta: -old.quantity,
        );
        _addStockChange(
          lines,
          companyId: companyId,
          projectId: projectId,
          projectName: projectName,
          materialName: materialName,
          unit: unit,
          delta: quantity,
        );
        await _applyStockChanges(tx, lines);
        tx.update(moveRef, {
          'projectId': projectId,
          'projectName': projectName,
          'materialName': materialName.trim(),
          'unit': unit.trim(),
          'quantity': quantity,
          'amount': amount,
          'note': note.trim(),
          'vendorName': vendorName.trim(),
          'vendorPhone': vendorPhone.trim(),
          'vendorPlace': vendorPlace.trim(),
          'date': Timestamp.fromDate(_day(date)),
          'updatedBy': updatedBy,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> deletePurchase({
    required String companyId,
    required String moveId,
  }) async {
    final moveRef = TenantPaths.materialMoves(_db, companyId).doc(moveId);
    try {
      await _db.runTransaction((tx) async {
        final moveSnap = await tx.get(moveRef);
        final old = _purchaseFrom(moveSnap);
        final lines = <String, _StockChange>{};
        _addStockChange(
          lines,
          companyId: companyId,
          projectId: old.projectId,
          projectName: old.projectName,
          materialName: old.materialName,
          unit: old.unit,
          delta: -old.quantity,
        );
        await _applyStockChanges(tx, lines);
        tx.delete(moveRef);
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> updateDailyWork({
    required String companyId,
    required String workId,
    required String updatedBy,
    required String createdByName,
    required String projectId,
    required String projectName,
    required String workNote,
    required List<DailyWorkMaterial> materials,
    required List<DailyWorkLabour> labours,
    required DateTime date,
  }) async {
    final workRef = TenantPaths.dailyWorks(_db, companyId).doc(workId);
    final usageRefs = await _usageMoveRefs(companyId, workId);
    try {
      await _db.runTransaction((tx) async {
        final workSnap = await tx.get(workRef);
        final old = _dailyWorkFrom(workSnap);
        final lines = <String, _StockChange>{};
        for (final item in old.materials) {
          _addStockChange(
            lines,
            companyId: companyId,
            projectId: old.projectId,
            projectName: old.projectName,
            materialName: item.materialName,
            unit: item.unit,
            delta: item.quantity,
          );
        }
        for (final item in materials) {
          _addStockChange(
            lines,
            companyId: companyId,
            projectId: projectId,
            projectName: projectName,
            materialName: item.materialName,
            unit: item.unit,
            delta: -item.quantity,
          );
        }
        await _applyStockChanges(tx, lines);
        for (final ref in usageRefs) {
          tx.delete(ref);
        }
        for (final item in materials) {
          final moveRef = TenantPaths.materialMoves(_db, companyId).doc();
          tx.set(moveRef, {
            'type': 'usage',
            'projectId': projectId,
            'projectName': projectName,
            'materialName': item.materialName.trim(),
            'unit': item.unit.trim(),
            'quantity': item.quantity,
            'dailyWorkId': workId,
            'note': workNote.trim(),
            'createdBy': updatedBy,
            'createdByName': createdByName,
            'date': Timestamp.fromDate(_day(date)),
          });
        }
        tx.update(workRef, {
          'projectId': projectId,
          'projectName': projectName,
          'workNote': workNote.trim(),
          'materials': [for (final item in materials) item.toMap()],
          'labours': [for (final item in labours) item.toMap()],
          'date': Timestamp.fromDate(_day(date)),
          'updatedBy': updatedBy,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> deleteDailyWork({
    required String companyId,
    required String workId,
  }) async {
    final workRef = TenantPaths.dailyWorks(_db, companyId).doc(workId);
    final usageRefs = await _usageMoveRefs(companyId, workId);
    try {
      await _db.runTransaction((tx) async {
        final workSnap = await tx.get(workRef);
        final old = _dailyWorkFrom(workSnap);
        final lines = <String, _StockChange>{};
        for (final item in old.materials) {
          _addStockChange(
            lines,
            companyId: companyId,
            projectId: old.projectId,
            projectName: old.projectName,
            materialName: item.materialName,
            unit: item.unit,
            delta: item.quantity,
          );
        }
        await _applyStockChanges(tx, lines);
        for (final ref in usageRefs) {
          tx.delete(ref);
        }
        tx.delete(workRef);
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> updateTransfer({
    required String companyId,
    required String moveId,
    required String updatedBy,
    required String fromProjectId,
    required String fromProjectName,
    required String toProjectId,
    required String toProjectName,
    required String materialName,
    required String unit,
    required double quantity,
    required String note,
    required DateTime date,
  }) async {
    final moveRef = TenantPaths.materialMoves(_db, companyId).doc(moveId);
    try {
      await _db.runTransaction((tx) async {
        final moveSnap = await tx.get(moveRef);
        final old = _transferFrom(moveSnap);
        final lines = <String, _StockChange>{};
        _addStockChange(
          lines,
          companyId: companyId,
          projectId: old.fromProjectId,
          projectName: old.fromProjectName,
          materialName: old.materialName,
          unit: old.unit,
          delta: old.quantity,
        );
        _addStockChange(
          lines,
          companyId: companyId,
          projectId: old.toProjectId,
          projectName: old.toProjectName,
          materialName: old.materialName,
          unit: old.unit,
          delta: -old.quantity,
        );
        _addStockChange(
          lines,
          companyId: companyId,
          projectId: fromProjectId,
          projectName: fromProjectName,
          materialName: materialName,
          unit: unit,
          delta: -quantity,
        );
        _addStockChange(
          lines,
          companyId: companyId,
          projectId: toProjectId,
          projectName: toProjectName,
          materialName: materialName,
          unit: unit,
          delta: quantity,
        );
        await _applyStockChanges(tx, lines);
        tx.update(moveRef, {
          'projectId': fromProjectId,
          'projectName': fromProjectName,
          'fromProjectId': fromProjectId,
          'fromProjectName': fromProjectName,
          'toProjectId': toProjectId,
          'toProjectName': toProjectName,
          'materialName': materialName.trim(),
          'unit': unit.trim(),
          'quantity': quantity,
          'note': note.trim(),
          'date': Timestamp.fromDate(_day(date)),
          'updatedBy': updatedBy,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> deleteTransfer({
    required String companyId,
    required String moveId,
  }) async {
    final moveRef = TenantPaths.materialMoves(_db, companyId).doc(moveId);
    try {
      await _db.runTransaction((tx) async {
        final moveSnap = await tx.get(moveRef);
        final old = _transferFrom(moveSnap);
        final lines = <String, _StockChange>{};
        _addStockChange(
          lines,
          companyId: companyId,
          projectId: old.fromProjectId,
          projectName: old.fromProjectName,
          materialName: old.materialName,
          unit: old.unit,
          delta: old.quantity,
        );
        _addStockChange(
          lines,
          companyId: companyId,
          projectId: old.toProjectId,
          projectName: old.toProjectName,
          materialName: old.materialName,
          unit: old.unit,
          delta: -old.quantity,
        );
        await _applyStockChanges(tx, lines);
        tx.delete(moveRef);
      });
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<List<DocumentReference<Map<String, dynamic>>>> _usageMoveRefs(
      String companyId, String dailyWorkId) async {
    final snap = await TenantPaths.materialMoves(_db, companyId)
        .where('dailyWorkId', isEqualTo: dailyWorkId)
        .get();
    return [for (final doc in snap.docs) doc.reference];
  }

  MaterialMove _purchaseFrom(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (!snap.exists || snap.data() == null) {
      throw const AuthFailure('That purchase could not be found.');
    }
    final move = MaterialMove.fromMap(snap.id, snap.data()!);
    if (!move.isPurchase)
      throw const AuthFailure('That purchase could not be found.');
    return move;
  }

  MaterialMove _transferFrom(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (!snap.exists || snap.data() == null) {
      throw const AuthFailure('That transfer could not be found.');
    }
    final move = MaterialMove.fromMap(snap.id, snap.data()!);
    if (!move.isTransfer)
      throw const AuthFailure('That transfer could not be found.');
    return move;
  }

  DailyWork _dailyWorkFrom(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (!snap.exists || snap.data() == null) {
      throw const AuthFailure('That daily work could not be found.');
    }
    return DailyWork.fromMap(snap.id, snap.data()!);
  }

  void _addStockChange(
    Map<String, _StockChange> lines, {
    required String companyId,
    required String projectId,
    required String projectName,
    required String materialName,
    required String unit,
    required double delta,
  }) {
    final id = stockDocId(projectId, materialName, unit);
    final current = lines[id];
    if (current == null) {
      lines[id] = _StockChange(
        ref: TenantPaths.materialStock(_db, companyId).doc(id),
        projectId: projectId,
        projectName: projectName,
        materialName: materialName.trim(),
        unit: unit.trim(),
        delta: delta,
      );
      return;
    }
    current.delta += delta;
  }

  Future<void> _applyStockChanges(
      Transaction tx, Map<String, _StockChange> lines) async {
    final snaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
    for (final line in lines.values) {
      snaps[line.ref.id] = await tx.get(line.ref);
    }
    for (final line in lines.values) {
      if (line.delta.abs() < 0.0001) continue;
      final available =
          (snaps[line.ref.id]?.data()?['quantity'] as num?)?.toDouble() ?? 0;
      final next = available + line.delta;
      if (next < -0.0001) {
        throw AuthFailure(
          'Not enough ${line.materialName} on ${line.projectName}. Stock is ${formatQuantity(available)} ${line.unit}.',
        );
      }
      tx.set(line.ref, {
        'projectId': line.projectId,
        'projectName': line.projectName,
        'materialName': line.materialName,
        'unit': line.unit,
        'quantity': next < 0 ? 0 : next,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }
}

class _StockChange {
  _StockChange({
    required this.ref,
    required this.projectId,
    required this.projectName,
    required this.materialName,
    required this.unit,
    required this.delta,
  });

  final DocumentReference<Map<String, dynamic>> ref;
  final String projectId;
  final String projectName;
  final String materialName;
  final String unit;
  double delta;
}

DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);
