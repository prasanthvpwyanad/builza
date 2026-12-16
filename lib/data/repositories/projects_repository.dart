import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/auth_errors.dart';
import '../demo/sample_projects.dart';
import '../models/project_document.dart';
import '../models/project_work_item.dart';
import '../tenant_paths.dart';

class ProjectsRepository {
  ProjectsRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const seedId = '__seed';
  static const purgeId = '__demo_purged';
  static const demoProjectIds = {
    'amrutha-wayanad',
    'phino-wayanad',
    'sanjana-punnol',
  };
  static const demoProjectNames = {
    'amrutha wayanad',
    'phino wayanad',
    'sanjana punnol',
    'sulthan',
  };

  Stream<List<SampleProject>> watch(String companyId) {
    return TenantPaths.projects(_db, companyId).snapshots().map(_readProjects);
  }

  Stream<List<SampleProject>> watchForCustomer({
    required String companyId,
    required String uid,
    List<String> projectIds = const [],
  }) {
    final ids = projectIds.map((id) => id.trim()).where((id) => id.isNotEmpty).toSet().toList();
    if (ids.isNotEmpty) return _watchProjectDocs(companyId, ids);
    if (uid.isEmpty) return Stream.value(const []);
    return TenantPaths.projects(_db, companyId)
        .where('customerUids', arrayContains: uid)
        .snapshots()
        .map(_readProjects);
  }

  /// Document reads, so a customer can open the sites stored on their profile.
  Stream<List<SampleProject>> _watchProjectDocs(String companyId, List<String> ids) {
    final projects = TenantPaths.projects(_db, companyId);
    return Stream<List<SampleProject>>.multi((controller) {
      final found = <String, SampleProject?>{};
      final subs = <StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>[];
      for (final id in ids) {
        subs.add(projects.doc(id).snapshots().listen((doc) {
          final data = doc.data();
          found[id] = doc.exists && data != null ? SampleProject.fromMap(doc.id, data) : null;
          final list = [
            for (final projectId in ids)
              if (found[projectId] != null) found[projectId]!,
          ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
          controller.add(list);
        }, onError: controller.addError));
      }
      controller.onCancel = () {
        for (final sub in subs) {
          sub.cancel();
        }
      };
    });
  }

  Future<List<SampleProject>> load(String companyId) async {
    final snap = await TenantPaths.projects(_db, companyId).get();
    return _readProjects(snap);
  }

  List<SampleProject> _readProjects(QuerySnapshot<Map<String, dynamic>> snap) {
    final projects = snap.docs
        .where((doc) => doc.id != seedId && doc.id != purgeId)
        .map((doc) => SampleProject.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return projects;
  }

  /// Removes baked-in demo projects and never writes them again.
  Future<void> purgeDemoProjects(String companyId) async {
    final projects = TenantPaths.projects(_db, companyId);
    final snap = await projects.get();
    final alreadyPurged = snap.docs.any((doc) => doc.id == purgeId);
    final batch = _db.batch();
    for (final doc in snap.docs) {
      if (doc.id == seedId || doc.id == purgeId) continue;
      final name = (doc.data()['name'] as String? ?? '').trim().toLowerCase();
      final isDemoId = demoProjectIds.contains(doc.id);
      final isDemoName = !alreadyPurged && demoProjectNames.contains(name);
      if (isDemoId || isDemoName) {
        batch.delete(doc.reference);
      }
    }
    batch.set(projects.doc(seedId), {
      'seeded': true,
      'projects': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(projects.doc(purgeId), {
      'purged': true,
      'purgedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> add({
    required String companyId,
    required SampleProject project,
  }) async {
    try {
      await TenantPaths.projects(_db, companyId).doc(project.id).set({
        ...project.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> update({
    required String companyId,
    required SampleProject project,
  }) async {
    try {
      final data = project.toMap();
      data['nextVisit'] = project.nextVisit == null ? FieldValue.delete() : formatIsoDate(project.nextVisit!);
      data['updatedAt'] = FieldValue.serverTimestamp();
      await TenantPaths.projects(_db, companyId).doc(project.id).set(data, SetOptions(merge: true));
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> saveNextVisit({
    required String companyId,
    required String projectId,
    required DateTime? nextVisit,
  }) async {
    try {
      await TenantPaths.projects(_db, companyId).doc(projectId).set({
        'nextVisit': nextVisit == null ? FieldValue.delete() : formatIsoDate(nextVisit),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> saveWorkItems({
    required String companyId,
    required String projectId,
    required List<ProjectWorkItem> workItems,
    required String status,
  }) async {
    try {
      await TenantPaths.projects(_db, companyId).doc(projectId).set({
        'workItems': [for (final item in workItems) item.toMap()],
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> saveDocuments({
    required String companyId,
    required String projectId,
    required List<ProjectDocument> documents,
  }) async {
    try {
      await TenantPaths.projects(_db, companyId).doc(projectId).set({
        'documents': [for (final document in documents) document.toMap()],
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }

  Future<void> delete({
    required String companyId,
    required String projectId,
  }) async {
    if (projectId == seedId || projectId == purgeId) {
      throw const AuthFailure('That project cannot be deleted.');
    }
    try {
      await TenantPaths.projects(_db, companyId).doc(projectId).delete();
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }
}
