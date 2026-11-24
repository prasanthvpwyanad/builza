import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/auth_errors.dart';
import '../demo/sample_projects.dart';
import '../tenant_paths.dart';

class ProjectsRepository {
  ProjectsRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const seedId = '__seed';

  Stream<List<SampleProject>> watch(String companyId) {
    return TenantPaths.projects(_db, companyId).snapshots().map(_readProjects);
  }

  Future<List<SampleProject>> load(String companyId) async {
    final snap = await TenantPaths.projects(_db, companyId).get();
    return _readProjects(snap);
  }

  List<SampleProject> _readProjects(QuerySnapshot<Map<String, dynamic>> snap) {
    final projects = snap.docs
        .where((doc) => doc.id != seedId)
        .map((doc) => SampleProject.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return projects;
  }

  /// Writes the starter projects once. Later deletes stay deleted, including after reinstall.
  Future<void> ensureSeeded(String companyId) async {
    final projects = TenantPaths.projects(_db, companyId);
    await _db.runTransaction((tx) async {
      final seed = await tx.get(projects.doc(seedId));
      if (seed.exists) return;
      tx.set(projects.doc(seedId), {
        'seeded': true,
        'seededAt': FieldValue.serverTimestamp(),
      });
      for (final project in sampleProjects) {
        tx.set(projects.doc(project.id), project.toMap());
      }
    });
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

  Future<void> delete({
    required String companyId,
    required String projectId,
  }) async {
    if (projectId == seedId) {
      throw const AuthFailure('That project cannot be deleted.');
    }
    try {
      await TenantPaths.projects(_db, companyId).doc(projectId).delete();
    } catch (error) {
      throw AuthFailure(describeFirebaseError(error));
    }
  }
}
