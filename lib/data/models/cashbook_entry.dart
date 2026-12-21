import 'package:cloud_firestore/cloud_firestore.dart';

class CashbookEntry {
  const CashbookEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.projectId,
    required this.projectName,
    required this.category,
    required this.paymentMode,
    required this.description,
    required this.createdBy,
    required this.createdByName,
    this.labourerName = '',
    this.vendorName = '',
    this.siteCashId = '',
    this.supervisorName = '',
    this.createdAt,
  });

  final String id;
  final String type;
  final int amount;
  final String projectId;
  final String projectName;
  final String category;
  final String paymentMode;
  final String description;
  final String createdBy;
  final String createdByName;
  final String labourerName;
  final String vendorName;
  final String siteCashId;
  final String supervisorName;
  final DateTime? createdAt;

  bool get isPaid => type == 'paid';

  bool get isSiteCashExpense => siteCashId.trim().isNotEmpty;

  String get title {
    final text = description.trim();
    if (text.isNotEmpty) return text;
    return isPaid
        ? category
        : (category == 'Advance' ? 'Client advance' : category);
  }

  factory CashbookEntry.fromMap(String id, Map<String, dynamic> data) {
    return CashbookEntry(
      id: id,
      type: data['type'] as String? ?? 'paid',
      amount: (data['amount'] as num?)?.toInt() ?? 0,
      projectId: data['projectId'] as String? ?? '',
      projectName: data['projectName'] as String? ?? '',
      category: data['category'] as String? ?? 'Other',
      paymentMode: data['paymentMode'] as String? ?? 'Cash',
      description: data['description'] as String? ?? '',
      createdBy: data['createdBy'] as String? ?? '',
      createdByName: data['createdByName'] as String? ?? '',
      labourerName: (data['labourerName'] as String? ?? '').trim(),
      vendorName: (data['vendorName'] as String? ?? '').trim(),
      siteCashId: (data['siteCashId'] as String? ?? '').trim(),
      supervisorName: (data['supervisorName'] as String? ?? '').trim(),
      createdAt: _readDate(data['createdAt']),
    );
  }
}

DateTime? _readDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

/// Names already used on Labour entries, without duplicates.
List<String> knownLabourerNames(Iterable<CashbookEntry> entries) {
  final seen = <String, String>{};
  for (final entry in entries) {
    if (entry.category != 'Labour') continue;
    final name = entry.labourerName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.length < 2) continue;
    seen.putIfAbsent(name.toLowerCase(), () => name);
  }
  final names = seen.values.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return names;
}

/// Paid material, transport, and other entries need the vendor or payee name.
bool cashbookNeedsVendor({required bool received, required String category}) {
  if (received) return false;
  return category == 'Material' ||
      category == 'Transport' ||
      category == 'Other';
}

/// Vendor names already used on cashbook entries, without duplicates.
List<String> knownCashbookVendorNames(Iterable<CashbookEntry> entries) {
  final seen = <String, String>{};
  for (final entry in entries) {
    final name = entry.vendorName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.length < 2) continue;
    seen.putIfAbsent(name.toLowerCase(), () => name);
  }
  final names = seen.values.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return names;
}

/// Unique labourer names from cashbook entries and the permanent labour list.
List<String> mergeLabourerNames(Iterable<String> names) {
  final seen = <String, String>{};
  for (final raw in names) {
    final name = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.length < 2) continue;
    seen.putIfAbsent(name.toLowerCase(), () => name);
  }
  final merged = seen.values.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return merged;
}

/// Keeps the existing spelling when the typed name matches one already stored.
String matchLabourerName(String typed, Iterable<String> known) {
  final name = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
  for (final existing in known) {
    if (existing.toLowerCase() == name.toLowerCase()) return existing;
  }
  return name;
}
