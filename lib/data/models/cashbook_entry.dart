import 'dart:typed_data';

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
    this.billFileName = '',
    this.billContentType = '',
    this.billSizeBytes = 0,
    this.billPartCount = 0,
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
  final String billFileName;
  final String billContentType;
  final int billSizeBytes;
  final int billPartCount;
  final DateTime? createdAt;

  bool get isPaid => type == 'paid';

  bool get hasBill => billFileName.trim().isNotEmpty && billPartCount > 0;

  String get title {
    final text = description.trim();
    if (text.isNotEmpty) return text;
    return isPaid ? category : (category == 'Advance' ? 'Client advance' : category);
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
      billFileName: (data['billFileName'] as String? ?? '').trim(),
      billContentType: (data['billContentType'] as String? ?? '').trim(),
      billSizeBytes: data['billSizeBytes'] is num ? (data['billSizeBytes'] as num).round() : 0,
      billPartCount: data['billPartCount'] is num ? (data['billPartCount'] as num).round() : 0,
      createdAt: _readDate(data['createdAt']),
    );
  }
}

/// A bill chosen on this device, before it is stored with a Material entry.
class CashbookBillUpload {
  const CashbookBillUpload({
    required this.fileName,
    required this.bytes,
    required this.contentType,
  });

  final String fileName;
  final Uint8List bytes;
  final String contentType;
}

const int maxCashbookBillBytes = 15 * 1024 * 1024;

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

/// Keeps the existing spelling when the typed name matches one already stored.
String matchLabourerName(String typed, Iterable<String> known) {
  final name = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
  for (final existing in known) {
    if (existing.toLowerCase() == name.toLowerCase()) return existing;
  }
  return name;
}
