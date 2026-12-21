import 'package:cloud_firestore/cloud_firestore.dart';

class PermanentLabour {
  const PermanentLabour({
    required this.id,
    required this.name,
    required this.mobile,
    required this.address,
    this.createdByName = '',
    this.createdAt,
  });

  final String id;
  final String name;
  final String mobile;
  final String address;
  final String createdByName;
  final DateTime? createdAt;

  factory PermanentLabour.fromMap(String id, Map<String, dynamic> data) {
    return PermanentLabour(
      id: id,
      name: (data['name'] as String? ?? '').trim(),
      mobile: (data['mobile'] as String? ?? '').trim(),
      address: (data['address'] as String? ?? '').trim(),
      createdByName: data['createdByName'] as String? ?? '',
      createdAt: _readDate(data['createdAt']),
    );
  }
}

String labourNameKey(String name) => name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

String digitsOnly(String value) => value.replaceAll(RegExp(r'\D'), '');

DateTime? _readDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}
