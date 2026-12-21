import 'package:cloud_firestore/cloud_firestore.dart';

class SiteCashMove {
  const SiteCashMove({
    required this.id,
    required this.type,
    required this.amount,
    required this.supervisorId,
    required this.supervisorName,
    required this.createdBy,
    required this.createdByName,
    this.projectId = '',
    this.projectName = '',
    this.category = '',
    this.description = '',
    this.labourerName = '',
    this.vendorName = '',
    this.cashbookEntryId = '',
    this.createdAt,
  });

  final String id;
  final String type;
  final int amount;
  final String supervisorId;
  final String supervisorName;
  final String projectId;
  final String projectName;
  final String category;
  final String description;
  final String labourerName;
  final String vendorName;
  final String cashbookEntryId;
  final String createdBy;
  final String createdByName;
  final DateTime? createdAt;

  bool get isGive => type == 'give';
  bool get isExpense => type == 'expense';
  bool get isReturn => type == 'return';

  String get title {
    final text = description.trim();
    if (text.isNotEmpty) return text;
    if (isGive) return 'Cash given';
    if (isReturn) return 'Cash returned';
    return category.trim().isEmpty ? 'Site expense' : category;
  }

  factory SiteCashMove.fromMap(String id, Map<String, dynamic> data) {
    return SiteCashMove(
      id: id,
      type: data['type'] as String? ?? 'give',
      amount: (data['amount'] as num?)?.toInt() ?? 0,
      supervisorId: data['supervisorId'] as String? ?? '',
      supervisorName: data['supervisorName'] as String? ?? '',
      projectId: data['projectId'] as String? ?? '',
      projectName: data['projectName'] as String? ?? '',
      category: data['category'] as String? ?? '',
      description: data['description'] as String? ?? '',
      labourerName: (data['labourerName'] as String? ?? '').trim(),
      vendorName: (data['vendorName'] as String? ?? '').trim(),
      cashbookEntryId: data['cashbookEntryId'] as String? ?? '',
      createdBy: data['createdBy'] as String? ?? '',
      createdByName: data['createdByName'] as String? ?? '',
      createdAt: _readDate(data['createdAt']),
    );
  }
}

class SiteCashBalance {
  const SiteCashBalance({
    required this.supervisorId,
    required this.supervisorName,
    required this.balance,
  });

  final String supervisorId;
  final String supervisorName;
  final int balance;

  factory SiteCashBalance.fromMap(String id, Map<String, dynamic> data) {
    return SiteCashBalance(
      supervisorId: data['supervisorId'] as String? ?? id,
      supervisorName: data['supervisorName'] as String? ?? '',
      balance: (data['balance'] as num?)?.toInt() ?? 0,
    );
  }
}

int siteCashBalanceFor(Iterable<SiteCashMove> moves, String supervisorId) {
  var balance = 0;
  for (final move in moves) {
    if (move.supervisorId != supervisorId) continue;
    if (move.isGive) {
      balance += move.amount;
    } else {
      balance -= move.amount;
    }
  }
  return balance;
}

int totalSiteCash(Iterable<SiteCashBalance> balances) {
  return balances.fold<int>(0, (total, item) => total + item.balance);
}

DateTime? _readDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}
