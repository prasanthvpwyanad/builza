import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/app_user.dart';
import '../../data/models/cashbook_entry.dart';
import '../../data/models/company.dart';
import '../../data/models/due.dart';
import '../../data/models/project_document.dart';
import '../../data/models/project_work_item.dart';
import '../../data/models/customer_photo.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/customer_repository.dart';
import '../../data/repositories/cashbook_repository.dart';
import '../../data/repositories/dues_repository.dart';
import '../../data/repositories/project_documents_repository.dart';
import '../../data/repositories/projects_repository.dart';
import '../../data/demo/sample_projects.dart';
import '../utils/auth_errors.dart';

enum SessionStatus {
  loading,
  unauthenticated,
  authenticated,
  profileMissing,
  error,
}

class SessionController extends ChangeNotifier {
  SessionController({
    AuthRepository? repository,
    CashbookRepository? cashbook,
    DuesRepository? dues,
    ProjectsRepository? projects,
    ProjectDocumentsRepository? documents,
    CustomerRepository? customers,
  })  : _repository = repository ?? AuthRepository(),
        _cashbook = cashbook ?? CashbookRepository(),
        _dues = dues ?? DuesRepository(),
        _projects = projects ?? ProjectsRepository(),
        _documents = documents ?? ProjectDocumentsRepository(),
        _customers = customers ?? CustomerRepository();

  final AuthRepository _repository;
  final CashbookRepository _cashbook;
  final DuesRepository _dues;
  final ProjectsRepository _projects;
  final ProjectDocumentsRepository _documents;
  final CustomerRepository _customers;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<SampleProject>>? _projectsSub;
  StreamSubscription<AppUser?>? _accessSub;
  int _ops = 0;

  SessionStatus status = SessionStatus.loading;
  AppUser? user;
  Company? company;
  String? errorMessage;
  bool busy = false;

  bool get isAuthenticated => status == SessionStatus.authenticated && company != null;

  String? get authEmail => _repository.currentUser?.email;

  void start() {
    _authSub ??= _repository.authStateChanges().listen(_onAuthChanged);
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) {
    return _run(() => _repository.signIn(email: email, password: password));
  }

  Future<void> registerCompany({
    required String companyName,
    required String adminName,
    required String email,
    required String password,
    Uint8List? logoBytes,
    String? logoContentType,
  }) {
    return _run(() => _repository.registerCompany(
          companyName: companyName,
          adminName: adminName,
          email: email,
          password: password,
          logoBytes: logoBytes,
          logoContentType: logoContentType,
        ));
  }

  Future<void> registerCompanyForCurrentUser({
    required String companyName,
    required String adminName,
    Uint8List? logoBytes,
    String? logoContentType,
  }) {
    return _run(() => _repository.registerCompanyForCurrentUser(
          companyName: companyName,
          adminName: adminName,
          logoBytes: logoBytes,
          logoContentType: logoContentType,
        ));
  }

  Future<void> updateCompany({
    required String name,
    Uint8List? logoBytes,
    String? logoContentType,
  }) {
    return _run(() async {
      final current = company;
      if (current == null) {
        throw const AuthFailure('No company is loaded.');
      }
      await _repository.updateCompany(
        companyId: current.id,
        name: name,
        logoBytes: logoBytes,
        logoContentType: logoContentType,
      );
    });
  }

  Future<void> joinCompany({
    required String inviteCode,
    required String adminName,
    required String email,
    required String password,
  }) {
    return _run(() => _repository.joinCompany(
          inviteCode: inviteCode,
          adminName: adminName,
          email: email,
          password: password,
        ));
  }

  Future<void> joinCompanyForCurrentUser({
    required String inviteCode,
    required String adminName,
  }) {
    return _run(() => _repository.joinCompanyForCurrentUser(
          inviteCode: inviteCode,
          adminName: adminName,
        ));
  }

  Future<List<AppUser>> loadUsers() async {
    final companyId = company?.id;
    if (companyId == null) return const [];
    return _repository.loadCompanyUsers(companyId);
  }

  Future<void> addUser({
    required String name,
    required String email,
    required String password,
    required String role,
  }) {
    return _run(() async {
      final current = company;
      final actor = user;
      if (current == null || actor == null) {
        throw const AuthFailure('Sign in to add users.');
      }
      if (!actor.canManageUsers) {
        throw const AuthFailure('Only an administrator can add users.');
      }
      await _repository.createCompanyUser(
        companyId: current.id,
        name: name,
        email: email,
        password: password,
        role: role,
      );
    });
  }

  Future<void> updateUserRole({
    required String uid,
    required String role,
  }) {
    return _run(() async {
      final current = company;
      final actor = user;
      if (current == null || actor == null) {
        throw const AuthFailure('Sign in to change privileges.');
      }
      if (!actor.canManageUsers) {
        throw const AuthFailure('Only an administrator can change privileges.');
      }
      await _repository.updateUserRole(
        companyId: current.id,
        uid: uid,
        role: role,
      );
    });
  }

  Stream<List<CashbookEntry>> watchCashbook() {
    final companyId = company?.id;
    if (companyId == null) return Stream.value(const []);
    return _cashbook.watch(companyId);
  }

  Future<void> addCashbookEntry({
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
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to save cashbook entries.');
    }
    if (amount <= 0) {
      throw const AuthFailure('Enter an amount greater than zero.');
    }
    if (projectId.isEmpty) {
      throw const AuthFailure('Select a project.');
    }
    if (category == 'Labour' && labourerName.trim().length < 2) {
      throw const AuthFailure('Enter the labourer name.');
    }
    await _cashbook.add(
      companyId: currentCompany.id,
      createdBy: currentUser.uid,
      createdByName: currentUser.displayName,
      isReceived: isReceived,
      amount: amount,
      projectId: projectId,
      projectName: projectName,
      category: category,
      paymentMode: paymentMode,
      description: description,
      labourerName: labourerName,
      date: date,
      bill: category == 'Material' ? bill : null,
    );
  }

  Future<void> updateCashbookEntry({
    required String entryId,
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
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to edit cashbook entries.');
    }
    if (!currentUser.canEditCashbook) {
      throw const AuthFailure('Only an admin or accounts manager can edit cashbook entries.');
    }
    if (amount <= 0) {
      throw const AuthFailure('Enter an amount greater than zero.');
    }
    if (projectId.isEmpty) {
      throw const AuthFailure('Select a project.');
    }
    if (category == 'Labour' && labourerName.trim().length < 2) {
      throw const AuthFailure('Enter the labourer name.');
    }
    await _cashbook.update(
      companyId: currentCompany.id,
      entryId: entryId,
      updatedBy: currentUser.uid,
      isReceived: isReceived,
      amount: amount,
      projectId: projectId,
      projectName: projectName,
      category: category,
      paymentMode: paymentMode,
      description: description,
      labourerName: labourerName,
      date: date,
      bill: category == 'Material' ? bill : null,
      removeBill: removeBill || category != 'Material',
    );
  }

  Future<Uint8List> loadCashbookBill({required String entryId}) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to open the bill.');
    }
    if (currentUser.isCustomer) {
      throw const AuthFailure('Customers cannot open cashbook bills.');
    }
    if (entryId.isEmpty) {
      throw const AuthFailure('That bill could not be opened.');
    }
    return _cashbook.loadBill(companyId: currentCompany.id, entryId: entryId);
  }

  Future<void> deleteCashbookEntry({required String entryId}) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to delete cashbook entries.');
    }
    if (!currentUser.canEditCashbook) {
      throw const AuthFailure('Only an admin or accounts manager can delete cashbook entries.');
    }
    if (entryId.isEmpty) {
      throw const AuthFailure('That cashbook entry could not be found.');
    }
    await _cashbook.delete(companyId: currentCompany.id, entryId: entryId);
  }

  Stream<List<Due>> watchDues() {
    final companyId = company?.id;
    if (companyId == null) return Stream.value(const []);
    return _dues.watch(companyId);
  }

  Future<void> addDue({
    required String party,
    required int amount,
    required String projectId,
    required String projectName,
    required String note,
    required String kind,
  }) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to save dues.');
    }
    if (amount <= 0) {
      throw const AuthFailure('Enter an amount greater than zero.');
    }
    if (party.trim().length < 2) {
      throw const AuthFailure('Enter the party name.');
    }
    await _dues.add(
      companyId: currentCompany.id,
      createdBy: currentUser.uid,
      createdByName: currentUser.displayName,
      party: party,
      amount: amount,
      projectId: projectId,
      projectName: projectName,
      note: note,
      kind: kind,
    );
  }

  Future<void> updateDue({
    required String dueId,
    required String party,
    required int amount,
    required String projectId,
    required String projectName,
    required String note,
    required String kind,
    required String status,
  }) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to edit dues.');
    }
    if (status != 'settled' && amount <= 0) {
      throw const AuthFailure('Enter an amount greater than zero.');
    }
    await _dues.update(
      companyId: currentCompany.id,
      dueId: dueId,
      updatedBy: currentUser.uid,
      party: party,
      amount: amount,
      projectId: projectId,
      projectName: projectName,
      note: note,
      kind: kind,
      status: status,
    );
  }

  Future<void> saveProject(SampleProject project) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to add a project.');
    }
    if (!currentUser.canManageProjects) {
      throw const AuthFailure('Only an admin or accounts manager can add projects.');
    }
    await _projects.add(companyId: currentCompany.id, project: project);
  }

  Future<void> updateProject(SampleProject project) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to edit a project.');
    }
    if (!currentUser.canManageProjects) {
      throw const AuthFailure('Only an admin or accounts manager can edit projects.');
    }
    await _projects.update(companyId: currentCompany.id, project: project);
    replaceProject(project);
  }

  Future<void> updateProjectWorkItems({
    required SampleProject project,
    required List<ProjectWorkItem> workItems,
  }) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to update work items.');
    }
    if (!currentUser.canManageProjects) {
      throw const AuthFailure('Only an admin or accounts manager can update work items.');
    }
    final updated = project.withWorkItems(workItems);
    await _projects.saveWorkItems(
      companyId: currentCompany.id,
      projectId: project.id,
      workItems: updated.workItems,
      status: updated.status,
    );
    replaceProject(updated);
  }

  Future<void> updateNextVisit({
    required SampleProject project,
    required DateTime? nextVisit,
  }) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to save the next visit.');
    }
    if (!currentUser.canManageProjects) {
      throw const AuthFailure('Only an admin or accounts manager can change the next visit.');
    }
    await _projects.saveNextVisit(
      companyId: currentCompany.id,
      projectId: project.id,
      nextVisit: nextVisit,
    );
    replaceProject(project.withNextVisit(nextVisit));
  }

  Future<void> attachProjectDocuments({
    required SampleProject project,
    required List<ProjectFileUpload> files,
  }) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to upload documents.');
    }
    if (!currentUser.canManageProjects) {
      throw const AuthFailure('Only an admin or accounts manager can upload documents.');
    }
    if (files.isEmpty) return;
    final uploaded = <ProjectDocument>[];
    Object? failure;
    for (var index = 0; index < files.length; index++) {
      try {
        uploaded.add(
          await _documents.upload(
            companyId: currentCompany.id,
            projectId: project.id,
            file: files[index],
            index: index,
          ),
        );
      } catch (error) {
        failure = error;
        break;
      }
    }
    if (uploaded.isNotEmpty) {
      final documents = [...project.documents, ...uploaded];
      await _projects.saveDocuments(
        companyId: currentCompany.id,
        projectId: project.id,
        documents: documents,
      );
      replaceProject(project.withDocuments(documents));
    }
    if (failure != null) {
      if (failure is AuthFailure) throw failure;
      throw AuthFailure(describeFirebaseError(failure));
    }
  }

  Future<void> removeProjectDocument({
    required SampleProject project,
    required ProjectDocument document,
  }) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to remove documents.');
    }
    if (!currentUser.canManageProjects) {
      throw const AuthFailure('Only an admin or accounts manager can remove documents.');
    }
    await _documents.deleteStored(
      companyId: currentCompany.id,
      projectId: project.id,
      document: document,
    );
    final documents = [
      for (final item in project.documents)
        if (item.id != document.id) item,
    ];
    await _projects.saveDocuments(
      companyId: currentCompany.id,
      projectId: project.id,
      documents: documents,
    );
    replaceProject(project.withDocuments(documents));
  }

  Future<Uint8List> loadProjectDocument({
    required String projectId,
    required String documentId,
  }) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to open documents.');
    }
    if (currentUser.isCustomer && !currentUser.projectIds.contains(projectId)) {
      throw const AuthFailure('This site is not linked to your account.');
    }
    return _documents.loadBytes(
      companyId: currentCompany.id,
      projectId: projectId,
      documentId: documentId,
    );
  }

  Future<void> removeProject(String projectId) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to delete a project.');
    }
    SampleProject? existing;
    for (final item in activeProjects.value) {
      if (item.id == projectId) existing = item;
    }
    if (existing != null) {
      for (final document in existing.documents) {
        try {
          await _documents.deleteStored(
            companyId: currentCompany.id,
            projectId: projectId,
            document: document,
          );
        } catch (_) {}
      }
    }
    await _projects.delete(companyId: currentCompany.id, projectId: projectId);
  }

  Future<String> createCustomerInvite(SampleProject project) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to invite a customer.');
    }
    if (!currentUser.canManageProjects) {
      throw const AuthFailure('Only an admin or accounts manager can invite customers.');
    }
    return _customers.createInvite(
      companyId: currentCompany.id,
      projectId: project.id,
      createdBy: currentUser.uid,
    );
  }

  Future<void> removeCustomer({
    required String projectId,
    required String customerUid,
  }) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to remove a customer.');
    }
    if (!currentUser.canManageProjects) {
      throw const AuthFailure('Only an admin or accounts manager can remove customers.');
    }
    await _customers.removeFromProject(
      companyId: currentCompany.id,
      projectId: projectId,
      customerUid: customerUid,
    );
  }

  Future<void> joinAsCustomer({
    required String name,
    required String email,
    required String password,
    required String code,
  }) {
    return _run(() => _customers.join(name: name, email: email, password: password, code: code));
  }

  Stream<List<CustomerPhoto>> watchCustomerPhotos(String projectId) {
    final companyId = company?.id;
    if (companyId == null || projectId.isEmpty) return Stream.value(const []);
    return _customers.watchPhotos(companyId: companyId, projectId: projectId);
  }

  Future<void> addCustomerPhoto({
    required String projectId,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to add a photo.');
    }
    final allowed = currentUser.isCustomer || currentUser.canManageProjects;
    if (!allowed) throw const AuthFailure('You cannot add photos on this project.');
    if (currentUser.isCustomer && !currentUser.projectIds.contains(projectId)) {
      throw const AuthFailure('This site is not linked to your account.');
    }
    await _customers.addPhoto(
      companyId: currentCompany.id,
      projectId: projectId,
      uploadedBy: currentUser.uid,
      uploadedByName: currentUser.displayName,
      fileName: fileName,
      bytes: bytes,
      contentType: contentType,
    );
  }

  Future<void> signOut() => _repository.signOut();

  Future<void> retry() => _refresh(_repository.currentUser);

  Future<T> _run<T>(Future<T> Function() action) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    _ops++;
    try {
      final result = await action();
      await _refresh(_repository.currentUser);
      return result;
    } catch (error) {
      errorMessage = describeFirebaseError(error);
      notifyListeners();
      throw AuthFailure(errorMessage!);
    } finally {
      _ops--;
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _onAuthChanged(User? firebaseUser) async {
    if (_ops > 0) return;
    await _refresh(firebaseUser);
  }

  Future<void> _refresh(User? firebaseUser) async {
    if (firebaseUser == null) {
      await _projectsSub?.cancel();
      await _accessSub?.cancel();
      _projectsSub = null;
      _accessSub = null;
      activeProjects.value = <SampleProject>[];
      user = null;
      company = null;
      status = SessionStatus.unauthenticated;
      notifyListeners();
      return;
    }

    status = SessionStatus.loading;
    notifyListeners();

    try {
      final profile = await _repository.loadProfile(firebaseUser.uid);
      if (profile == null || profile.companyId.isEmpty) {
        user = null;
        company = null;
        status = SessionStatus.profileMissing;
        notifyListeners();
        return;
      }
      final loadedCompany = await _repository.loadCompany(profile.companyId);
      if (loadedCompany == null) {
        user = profile;
        company = null;
        status = SessionStatus.profileMissing;
        notifyListeners();
        return;
      }
      user = profile;
      company = loadedCompany;
      await _bindProjects(loadedCompany.id);
      await _watchCustomerAccess(profile);
      status = SessionStatus.authenticated;
      errorMessage = null;
      notifyListeners();
    } catch (error) {
      errorMessage = describeFirebaseError(error);
      status = SessionStatus.error;
      notifyListeners();
    }
  }

  Future<void> _bindProjects(String companyId) async {
    await _projectsSub?.cancel();
    final customer = user?.isCustomer ?? false;
    if (!customer) {
      try {
        await _projects.purgeDemoProjects(companyId);
        activeProjects.value = await _projects.load(companyId);
      } catch (_) {
        activeProjects.value = const [];
      }
      _projectsSub = _projects.watch(companyId).listen((projects) {
        activeProjects.value = projects;
      });
      return;
    }
    final uid = user?.uid ?? '';
    _projectsSub = _projects.watchForCustomer(
      companyId: companyId,
      uid: uid,
      projectIds: user?.projectIds ?? const [],
    ).listen((projects) {
      activeProjects.value = projects;
    }, onError: (error) {
      activeProjects.value = const [];
      errorMessage = describeFirebaseError(error);
      notifyListeners();
    });
  }

  Future<void> _watchCustomerAccess(AppUser profile) async {
    await _accessSub?.cancel();
    _accessSub = null;
    if (!profile.isCustomer) return;
    _accessSub = _repository.watchProfile(profile.uid).listen((next) {
      if (next == null || user == null) return;
      if (_sameIds(next.projectIds, user!.projectIds)) return;
      user = next;
      notifyListeners();
      _bindProjects(next.companyId);
    });
  }

  bool _sameIds(List<String> left, List<String> right) {
    if (left.length != right.length) return false;
    final values = left.toSet();
    return right.every(values.contains);
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _projectsSub?.cancel();
    _accessSub?.cancel();
    super.dispose();
  }
}
