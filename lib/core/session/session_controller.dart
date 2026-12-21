import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/app_user.dart';
import '../../data/models/cashbook_entry.dart';
import '../../data/models/company.dart';
import '../../data/models/due.dart';
import '../../data/models/material_stock.dart';
import '../../data/models/permanent_labour.dart';
import '../../data/models/site_cash.dart';
import '../../data/models/project_document.dart';
import '../../data/models/project_work_item.dart';
import '../../data/models/customer_photo.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/customer_repository.dart';
import '../../data/repositories/cashbook_repository.dart';
import '../../data/repositories/dues_repository.dart';
import '../../data/repositories/inventory_repository.dart';
import '../../data/repositories/labour_repository.dart';
import '../../data/repositories/site_cash_repository.dart';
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
    InventoryRepository? inventory,
    LabourRepository? labours,
    SiteCashRepository? siteCash,
  })  : _repository = repository ?? AuthRepository(),
        _cashbook = cashbook ?? CashbookRepository(),
        _dues = dues ?? DuesRepository(),
        _projects = projects ?? ProjectsRepository(),
        _documents = documents ?? ProjectDocumentsRepository(),
        _customers = customers ?? CustomerRepository(),
        _inventory = inventory ?? InventoryRepository(),
        _labours = labours ?? LabourRepository(),
        _siteCash = siteCash ?? SiteCashRepository();

  final AuthRepository _repository;
  final CashbookRepository _cashbook;
  final DuesRepository _dues;
  final ProjectsRepository _projects;
  final ProjectDocumentsRepository _documents;
  final CustomerRepository _customers;
  final InventoryRepository _inventory;
  final LabourRepository _labours;
  final SiteCashRepository _siteCash;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<SampleProject>>? _projectsSub;
  StreamSubscription<AppUser?>? _accessSub;
  int _ops = 0;

  SessionStatus status = SessionStatus.loading;
  AppUser? user;
  Company? company;
  String? errorMessage;
  bool busy = false;

  bool get isAuthenticated =>
      status == SessionStatus.authenticated && company != null;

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
    required String vendorName,
    required DateTime date,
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
    if (cashbookNeedsVendor(received: isReceived, category: category) &&
        vendorName.trim().length < 2) {
      throw const AuthFailure('Enter the vendor name.');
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
      vendorName: vendorName,
      date: date,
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
    required String vendorName,
    required DateTime date,
  }) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to edit cashbook entries.');
    }
    if (!currentUser.canEditCashbook) {
      throw const AuthFailure(
          'Only an admin or accounts manager can edit cashbook entries.');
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
    if (cashbookNeedsVendor(received: isReceived, category: category) &&
        vendorName.trim().length < 2) {
      throw const AuthFailure('Enter the vendor name.');
    }
    final existing =
        await _cashbook.get(companyId: currentCompany.id, entryId: entryId);
    if (existing?.isSiteCashExpense == true) {
      throw const AuthFailure(
          'This expense was paid from supervisor site cash. Delete it from Site cash.');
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
      vendorName: vendorName,
      date: date,
    );
  }

  Future<void> deleteCashbookEntry({required String entryId}) async {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw const AuthFailure('Sign in to delete cashbook entries.');
    }
    if (!currentUser.canEditCashbook) {
      throw const AuthFailure(
          'Only an admin or accounts manager can delete cashbook entries.');
    }
    if (entryId.isEmpty) {
      throw const AuthFailure('That cashbook entry could not be found.');
    }
    final existing =
        await _cashbook.get(companyId: currentCompany.id, entryId: entryId);
    if (existing?.isSiteCashExpense == true) {
      throw const AuthFailure(
          'This expense was paid from supervisor site cash. Delete it from Site cash.');
    }
    await _cashbook.delete(companyId: currentCompany.id, entryId: entryId);
  }

  Stream<List<SiteCashMove>> watchSiteCashMoves() {
    final companyId = company?.id;
    if (companyId == null) return Stream.value(const []);
    return _siteCash.watchMoves(companyId);
  }

  Stream<List<SiteCashBalance>> watchSiteCashBalances() {
    final companyId = company?.id;
    if (companyId == null) return Stream.value(const []);
    return _siteCash.watchBalances(companyId);
  }

  Future<void> giveSiteCash({
    required String supervisorId,
    required String supervisorName,
    required int amount,
    required String description,
    required DateTime date,
  }) async {
    final current = _requireSiteCashManager('Sign in to give site cash.');
    if (supervisorId.isEmpty || supervisorName.trim().length < 2) {
      throw const AuthFailure('Choose a supervisor.');
    }
    if (amount <= 0) {
      throw const AuthFailure('Enter an amount greater than zero.');
    }
    await _siteCash.giveCash(
      companyId: current.companyId,
      createdBy: current.uid,
      createdByName: current.displayName,
      supervisorId: supervisorId,
      supervisorName: supervisorName.trim(),
      amount: amount,
      description: description,
      date: date,
    );
  }

  Future<void> returnSiteCash({
    required String supervisorId,
    required String supervisorName,
    required int amount,
    required String description,
    required DateTime date,
  }) async {
    final current = _requireSiteCashManager('Sign in to record returned cash.');
    if (supervisorId.isEmpty || supervisorName.trim().length < 2) {
      throw const AuthFailure('Choose a supervisor.');
    }
    if (amount <= 0) {
      throw const AuthFailure('Enter an amount greater than zero.');
    }
    await _siteCash.returnCash(
      companyId: current.companyId,
      createdBy: current.uid,
      createdByName: current.displayName,
      supervisorId: supervisorId,
      supervisorName: supervisorName.trim(),
      amount: amount,
      description: description,
      date: date,
    );
  }

  Future<void> addSiteCashExpense({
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
    final current = _requireStaff('Sign in to save a site expense.');
    if (!current.canRecordSiteExpense) {
      throw const AuthFailure(
          'Only a supervisor, admin, or accounts manager can record a site expense.');
    }
    if (current.isSupervisor && current.uid != supervisorId) {
      throw const AuthFailure(
          'A supervisor can record only their own site cash.');
    }
    if (supervisorId.isEmpty || supervisorName.trim().length < 2) {
      throw const AuthFailure('Choose a supervisor.');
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
    if (cashbookNeedsVendor(received: false, category: category) &&
        vendorName.trim().length < 2) {
      throw const AuthFailure('Enter the vendor name.');
    }
    await _siteCash.addExpense(
      companyId: current.companyId,
      createdBy: current.uid,
      createdByName: current.displayName,
      supervisorId: supervisorId,
      supervisorName: supervisorName.trim(),
      amount: amount,
      projectId: projectId,
      projectName: projectName,
      category: category,
      description: description,
      labourerName: labourerName,
      vendorName: vendorName,
      date: date,
    );
  }

  Future<void> deleteSiteCashMove({required String moveId}) async {
    final current = _requireStaff('Sign in to delete a site cash entry.');
    if (!current.isAdmin) {
      throw const AuthFailure('Only an admin can delete a site cash entry.');
    }
    if (moveId.isEmpty) {
      throw const AuthFailure('That site cash entry could not be found.');
    }
    await _siteCash.deleteMove(companyId: current.companyId, moveId: moveId);
  }

  AppUser _requireSiteCashManager(String signInMessage) {
    final current = _requireStaff(signInMessage);
    if (!current.canManageSiteCash) {
      throw const AuthFailure(
          'Only an admin or accounts manager can give or receive site cash.');
    }
    return current;
  }

  Stream<List<MaterialStock>> watchMaterialStock() {
    final companyId = company?.id;
    if (companyId == null) return Stream.value(const []);
    return _inventory.watchStock(companyId);
  }

  Stream<List<MaterialMove>> watchMaterialMoves() {
    final companyId = company?.id;
    if (companyId == null) return Stream.value(const []);
    return _inventory.watchMoves(companyId);
  }

  Stream<List<DailyWork>> watchDailyWorks() {
    final companyId = company?.id;
    if (companyId == null) return Stream.value(const []);
    return _inventory.watchDailyWorks(companyId);
  }

  Future<void> addMaterialPurchase({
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
    final current = _requireStaff('Sign in to save material purchases.');
    _requireMaterial(materialName, unit, quantity);
    if (projectId.isEmpty) throw const AuthFailure('Select a project.');
    if (vendorName.trim().length < 2)
      throw const AuthFailure('Enter the vendor name.');
    await _inventory.addPurchase(
      companyId: current.companyId,
      createdBy: current.uid,
      createdByName: current.displayName,
      projectId: projectId,
      projectName: projectName,
      materialName: materialName,
      unit: unit,
      quantity: quantity,
      amount: amount < 0 ? 0 : amount,
      note: note,
      vendorName: vendorName,
      vendorPhone: vendorPhone,
      vendorPlace: vendorPlace,
      date: date,
    );
  }

  Future<void> addDailyWork({
    required String projectId,
    required String projectName,
    required String workNote,
    required List<DailyWorkMaterial> materials,
    required List<DailyWorkLabour> labours,
    required DateTime date,
  }) async {
    final current = _requireStaff('Sign in to save daily work.');
    if (projectId.isEmpty) throw const AuthFailure('Select a project.');
    if (workNote.trim().length < 2)
      throw const AuthFailure('Enter the daily work.');
    if (materials.isEmpty)
      throw const AuthFailure('Add the materials used today.');
    for (final item in materials) {
      _requireMaterial(item.materialName, item.unit, item.quantity);
    }
    _requireDailyWorkLabours(labours);
    await _inventory.addDailyWork(
      companyId: current.companyId,
      createdBy: current.uid,
      createdByName: current.displayName,
      projectId: projectId,
      projectName: projectName,
      workNote: workNote,
      materials: materials,
      labours: labours,
      date: date,
    );
  }

  Future<void> transferMaterial({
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
    final current = _requireStaff('Sign in to transfer materials.');
    _requireMaterial(materialName, unit, quantity);
    if (fromProjectId.isEmpty || toProjectId.isEmpty) {
      throw const AuthFailure('Select both projects.');
    }
    if (fromProjectId == toProjectId) {
      throw const AuthFailure(
          'Choose a different project to receive the material.');
    }
    await _inventory.transfer(
      companyId: current.companyId,
      createdBy: current.uid,
      createdByName: current.displayName,
      fromProjectId: fromProjectId,
      fromProjectName: fromProjectName,
      toProjectId: toProjectId,
      toProjectName: toProjectName,
      materialName: materialName,
      unit: unit,
      quantity: quantity,
      note: note,
      date: date,
    );
  }

  Future<void> updateMaterialPurchase({
    required String moveId,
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
    final current = _requireStockAdmin('Only an admin can edit a purchase.');
    _requireMaterial(materialName, unit, quantity);
    if (moveId.isEmpty)
      throw const AuthFailure('That purchase could not be found.');
    if (projectId.isEmpty) throw const AuthFailure('Select a project.');
    if (vendorName.trim().length < 2)
      throw const AuthFailure('Enter the vendor name.');
    await _inventory.updatePurchase(
      companyId: current.companyId,
      moveId: moveId,
      updatedBy: current.uid,
      projectId: projectId,
      projectName: projectName,
      materialName: materialName,
      unit: unit,
      quantity: quantity,
      amount: amount < 0 ? 0 : amount,
      note: note,
      vendorName: vendorName,
      vendorPhone: vendorPhone,
      vendorPlace: vendorPlace,
      date: date,
    );
  }

  Future<void> deleteMaterialPurchase({required String moveId}) async {
    final current = _requireStockAdmin('Only an admin can delete a purchase.');
    if (moveId.isEmpty)
      throw const AuthFailure('That purchase could not be found.');
    await _inventory.deletePurchase(
        companyId: current.companyId, moveId: moveId);
  }

  Future<void> updateDailyWork({
    required String workId,
    required String projectId,
    required String projectName,
    required String workNote,
    required List<DailyWorkMaterial> materials,
    required List<DailyWorkLabour> labours,
    required DateTime date,
  }) async {
    final current = _requireStockAdmin('Only an admin can edit daily work.');
    if (workId.isEmpty)
      throw const AuthFailure('That daily work could not be found.');
    if (projectId.isEmpty) throw const AuthFailure('Select a project.');
    if (workNote.trim().length < 2)
      throw const AuthFailure('Enter the daily work.');
    if (materials.isEmpty)
      throw const AuthFailure('Add the materials used today.');
    for (final item in materials) {
      _requireMaterial(item.materialName, item.unit, item.quantity);
    }
    _requireDailyWorkLabours(labours);
    await _inventory.updateDailyWork(
      companyId: current.companyId,
      workId: workId,
      updatedBy: current.uid,
      createdByName: current.displayName,
      projectId: projectId,
      projectName: projectName,
      workNote: workNote,
      materials: materials,
      labours: labours,
      date: date,
    );
  }

  Future<void> deleteDailyWork({required String workId}) async {
    final current = _requireStockAdmin('Only an admin can delete daily work.');
    if (workId.isEmpty)
      throw const AuthFailure('That daily work could not be found.');
    await _inventory.deleteDailyWork(
        companyId: current.companyId, workId: workId);
  }

  Future<void> updateMaterialTransfer({
    required String moveId,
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
    final current = _requireStockAdmin('Only an admin can edit a transfer.');
    _requireMaterial(materialName, unit, quantity);
    if (moveId.isEmpty)
      throw const AuthFailure('That transfer could not be found.');
    if (fromProjectId.isEmpty || toProjectId.isEmpty) {
      throw const AuthFailure('Select both projects.');
    }
    if (fromProjectId == toProjectId) {
      throw const AuthFailure(
          'Choose a different project to receive the material.');
    }
    await _inventory.updateTransfer(
      companyId: current.companyId,
      moveId: moveId,
      updatedBy: current.uid,
      fromProjectId: fromProjectId,
      fromProjectName: fromProjectName,
      toProjectId: toProjectId,
      toProjectName: toProjectName,
      materialName: materialName,
      unit: unit,
      quantity: quantity,
      note: note,
      date: date,
    );
  }

  Future<void> deleteMaterialTransfer({required String moveId}) async {
    final current = _requireStockAdmin('Only an admin can delete a transfer.');
    if (moveId.isEmpty)
      throw const AuthFailure('That transfer could not be found.');
    await _inventory.deleteTransfer(
        companyId: current.companyId, moveId: moveId);
  }

  AppUser _requireStockAdmin(String message) {
    final current = _requireStaff(message);
    if (!current.canEditStock) throw AuthFailure(message);
    return current;
  }

  AppUser _requireStaff(String signInMessage) {
    final currentCompany = company;
    final currentUser = user;
    if (currentCompany == null || currentUser == null) {
      throw AuthFailure(signInMessage);
    }
    if (currentUser.isCustomer) {
      throw const AuthFailure('Only company staff can do this.');
    }
    return currentUser;
  }

  void _requireMaterial(String materialName, String unit, double quantity) {
    if (materialName.trim().length < 2) {
      throw const AuthFailure('Enter the material name.');
    }
    if (unit.trim().isEmpty) {
      throw const AuthFailure('Enter the unit.');
    }
    if (quantity <= 0) {
      throw const AuthFailure('Enter a quantity greater than zero.');
    }
  }

  void _requireDailyWorkLabours(List<DailyWorkLabour> labours) {
    if (labours.isEmpty) {
      throw const AuthFailure('Add the labours who worked today.');
    }
    final seen = <String>{};
    for (final labour in labours) {
      if (labour.name.trim().length < 2) {
        throw const AuthFailure('Enter each labour name.');
      }
      if (labour.isPermanent && labour.labourId.trim().isEmpty) {
        throw const AuthFailure(
            'Choose each permanent labour from the saved list.');
      }
      final key = labourNameKey(labour.name);
      if (!seen.add(key)) {
        throw const AuthFailure(
            'Each labour can be added only once on a daily work.');
      }
    }
  }

  Stream<List<PermanentLabour>> watchPermanentLabours() {
    final companyId = company?.id;
    if (companyId == null) return Stream.value(const []);
    return _labours.watch(companyId);
  }

  Future<void> addPermanentLabour({
    required String name,
    required String mobile,
    required String address,
  }) async {
    final current = _requireStaff('Sign in to save permanent labours.');
    await _requireLabourDetails(name: name, mobile: mobile, address: address);
    await _labours.add(
      companyId: current.companyId,
      createdBy: current.uid,
      createdByName: current.displayName,
      name: name,
      mobile: mobile,
      address: address,
    );
  }

  Future<void> updatePermanentLabour({
    required String labourId,
    required String name,
    required String mobile,
    required String address,
  }) async {
    final current = _requireStaff('Sign in to update permanent labours.');
    if (labourId.isEmpty)
      throw const AuthFailure('That labour could not be found.');
    await _requireLabourDetails(
        name: name, mobile: mobile, address: address, labourId: labourId);
    await _labours.update(
      companyId: current.companyId,
      labourId: labourId,
      updatedBy: current.uid,
      name: name,
      mobile: mobile,
      address: address,
    );
  }

  Future<void> deletePermanentLabour({required String labourId}) async {
    final current = _requireStaff('Sign in to remove a permanent labour.');
    if (labourId.isEmpty)
      throw const AuthFailure('That labour could not be found.');
    await _labours.delete(companyId: current.companyId, labourId: labourId);
  }

  Future<void> _requireLabourDetails({
    required String name,
    required String mobile,
    required String address,
    String labourId = '',
  }) async {
    if (name.trim().length < 2)
      throw const AuthFailure('Enter the labour name.');
    if (digitsOnly(mobile).length < 8)
      throw const AuthFailure('Enter the mobile number.');
    if (address.trim().length < 3)
      throw const AuthFailure('Enter the address.');
    final existing = await watchPermanentLabours().first;
    final key = labourNameKey(name);
    final duplicate = existing.any(
        (labour) => labour.id != labourId && labourNameKey(labour.name) == key);
    if (duplicate)
      throw const AuthFailure('That labour name is already saved.');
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
      throw const AuthFailure(
          'Only an admin or accounts manager can add projects.');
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
      throw const AuthFailure(
          'Only an admin or accounts manager can edit projects.');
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
      throw const AuthFailure(
          'Only an admin or accounts manager can update work items.');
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
      throw const AuthFailure(
          'Only an admin or accounts manager can change the next visit.');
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
      throw const AuthFailure(
          'Only an admin or accounts manager can upload documents.');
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
      throw const AuthFailure(
          'Only an admin or accounts manager can remove documents.');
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
      throw const AuthFailure(
          'Only an admin or accounts manager can invite customers.');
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
      throw const AuthFailure(
          'Only an admin or accounts manager can remove customers.');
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
    return _run(() => _customers.join(
        name: name, email: email, password: password, code: code));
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
    if (!allowed)
      throw const AuthFailure('You cannot add photos on this project.');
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
    _projectsSub = _projects
        .watchForCustomer(
      companyId: companyId,
      uid: uid,
      projectIds: user?.projectIds ?? const [],
    )
        .listen((projects) {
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
