import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.companyId,
    required this.email,
    required this.displayName,
    required this.role,
    required this.adminSlot,
    this.projectIds = const [],
    this.createdAt,
  });

  final String uid;
  final String companyId;
  final String email;
  final String displayName;
  final String role;
  final int adminSlot;
  final List<String> projectIds;
  final DateTime? createdAt;

  bool get isAdmin => role == UserPrivileges.admin;

  bool get isAccountsManager => role == UserPrivileges.accountsManager;

  bool get isSupervisor => role == UserPrivileges.supervisor;

  bool get canEditCashbook => isAdmin || isAccountsManager;

  bool get canManageProjects => isAdmin || isAccountsManager;

  bool get canManageUsers => isAdmin;

  bool get canEditStock => isAdmin;

  bool get canManageSiteCash => isAdmin || isAccountsManager;

  bool get canRecordSiteExpense => isSupervisor || canManageSiteCash;

  bool get isCustomer => role == UserPrivileges.customer;

  String get roleLabel => UserPrivileges.label(role);

  String get firstName {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? 'there' : parts.first;
  }

  factory AppUser.fromMap(String uid, Map<String, dynamic> data) {
    return AppUser(
      uid: uid,
      companyId: data['companyId'] as String? ?? '',
      email: data['email'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      role: data['role'] as String? ?? 'admin',
      adminSlot: (data['adminSlot'] as num?)?.toInt() ?? 1,
      projectIds: [
        for (final id in (data['projectIds'] as List?) ?? const [])
          if (id is String && id.trim().isNotEmpty) id.trim(),
      ],
      createdAt: _readDate(data['createdAt']),
    );
  }
}

class UserPrivileges {
  const UserPrivileges._();

  static const admin = 'admin';
  static const accountsManager = 'accounts_manager';
  static const supervisor = 'supervisor';
  static const member = 'member';
  static const customer = 'customer';

  static const values = [member, supervisor, accountsManager, admin];

  static bool isKnown(String role) => values.contains(role);

  static String label(String role) {
    switch (role) {
      case admin:
        return 'Admin';
      case accountsManager:
        return 'Accounts manager';
      case supervisor:
        return 'Supervisor';
      case customer:
        return 'Customer';
      default:
        return 'User';
    }
  }
}

DateTime? _readDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}
