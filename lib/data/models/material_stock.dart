import 'package:cloud_firestore/cloud_firestore.dart';

class MaterialStock {
  const MaterialStock({
    required this.id,
    required this.projectId,
    required this.projectName,
    required this.materialName,
    required this.unit,
    required this.quantity,
  });

  final String id;
  final String projectId;
  final String projectName;
  final String materialName;
  final String unit;
  final double quantity;

  factory MaterialStock.fromMap(String id, Map<String, dynamic> data) {
    return MaterialStock(
      id: id,
      projectId: data['projectId'] as String? ?? '',
      projectName: data['projectName'] as String? ?? '',
      materialName: data['materialName'] as String? ?? '',
      unit: data['unit'] as String? ?? '',
      quantity: (data['quantity'] as num?)?.toDouble() ?? 0,
    );
  }
}

class MaterialMove {
  const MaterialMove({
    required this.id,
    required this.type,
    required this.materialName,
    required this.unit,
    required this.quantity,
    required this.projectId,
    required this.projectName,
    this.fromProjectId = '',
    this.fromProjectName = '',
    this.toProjectId = '',
    this.toProjectName = '',
    this.note = '',
    this.amount = 0,
    this.dailyWorkId = '',
    this.createdByName = '',
    this.vendorName = '',
    this.vendorPhone = '',
    this.vendorPlace = '',
    this.date,
  });

  final String id;
  final String type;
  final String materialName;
  final String unit;
  final double quantity;
  final String projectId;
  final String projectName;
  final String fromProjectId;
  final String fromProjectName;
  final String toProjectId;
  final String toProjectName;
  final String note;
  final int amount;
  final String dailyWorkId;
  final String createdByName;
  final String vendorName;
  final String vendorPhone;
  final String vendorPlace;
  final DateTime? date;

  bool get isPurchase => type == 'purchase';
  bool get isUsage => type == 'usage';
  bool get isTransfer => type == 'transfer';

  factory MaterialMove.fromMap(String id, Map<String, dynamic> data) {
    return MaterialMove(
      id: id,
      type: data['type'] as String? ?? '',
      materialName: data['materialName'] as String? ?? '',
      unit: data['unit'] as String? ?? '',
      quantity: (data['quantity'] as num?)?.toDouble() ?? 0,
      projectId: data['projectId'] as String? ?? '',
      projectName: data['projectName'] as String? ?? '',
      fromProjectId: data['fromProjectId'] as String? ?? '',
      fromProjectName: data['fromProjectName'] as String? ?? '',
      toProjectId: data['toProjectId'] as String? ?? '',
      toProjectName: data['toProjectName'] as String? ?? '',
      note: data['note'] as String? ?? '',
      amount: (data['amount'] as num?)?.toInt() ?? 0,
      dailyWorkId: data['dailyWorkId'] as String? ?? '',
      createdByName: data['createdByName'] as String? ?? '',
      vendorName: (data['vendorName'] as String? ?? '').trim(),
      vendorPhone: (data['vendorPhone'] as String? ?? '').trim(),
      vendorPlace: (data['vendorPlace'] as String? ?? '').trim(),
      date: _readDate(data['date']),
    );
  }
}

class DailyWorkMaterial {
  const DailyWorkMaterial({
    required this.materialName,
    required this.unit,
    required this.quantity,
  });

  final String materialName;
  final String unit;
  final double quantity;

  Map<String, dynamic> toMap() => {
        'materialName': materialName,
        'unit': unit,
        'quantity': quantity,
      };

  factory DailyWorkMaterial.fromMap(Map<String, dynamic> data) {
    return DailyWorkMaterial(
      materialName: data['materialName'] as String? ?? '',
      unit: data['unit'] as String? ?? '',
      quantity: (data['quantity'] as num?)?.toDouble() ?? 0,
    );
  }
}

class DailyWorkLabour {
  const DailyWorkLabour({
    required this.name,
    required this.kind,
    this.labourId = '',
    this.mobile = '',
  });

  final String name;
  final String kind;
  final String labourId;
  final String mobile;

  bool get isPermanent => kind == 'permanent';

  Map<String, dynamic> toMap() => {
        'name': name.trim(),
        'kind': isPermanent ? 'permanent' : 'temporary',
        'labourId': isPermanent ? labourId.trim() : '',
        'mobile': mobile.trim(),
      };

  factory DailyWorkLabour.fromMap(Map<String, dynamic> data) {
    final kind = (data['kind'] as String? ?? '').trim().toLowerCase();
    return DailyWorkLabour(
      name: (data['name'] as String? ?? '').trim(),
      kind: kind == 'permanent' ? 'permanent' : 'temporary',
      labourId: (data['labourId'] as String? ?? '').trim(),
      mobile: (data['mobile'] as String? ?? '').trim(),
    );
  }
}

class DailyWork {
  const DailyWork({
    required this.id,
    required this.projectId,
    required this.projectName,
    required this.workNote,
    required this.materials,
    this.labours = const [],
    this.createdByName = '',
    this.date,
  });

  final String id;
  final String projectId;
  final String projectName;
  final String workNote;
  final List<DailyWorkMaterial> materials;
  final List<DailyWorkLabour> labours;
  final String createdByName;
  final DateTime? date;

  factory DailyWork.fromMap(String id, Map<String, dynamic> data) {
    final raw = data['materials'];
    final rawLabours = data['labours'];
    return DailyWork(
      id: id,
      projectId: data['projectId'] as String? ?? '',
      projectName: data['projectName'] as String? ?? '',
      workNote: data['workNote'] as String? ?? '',
      materials: [
        if (raw is List)
          for (final item in raw)
            if (item is Map<String, dynamic>) DailyWorkMaterial.fromMap(item),
      ],
      labours: [
        if (rawLabours is List)
          for (final item in rawLabours)
            if (item is Map<String, dynamic>) DailyWorkLabour.fromMap(item),
      ],
      createdByName: data['createdByName'] as String? ?? '',
      date: _readDate(data['date']),
    );
  }
}

String materialKey(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

String stockDocId(String projectId, String materialName, String unit) {
  final raw =
      '${projectId}__${materialKey(materialName)}__${unit.trim().toLowerCase()}';
  return raw.replaceAll('/', '_');
}

String formatQuantity(double quantity) {
  if (quantity == quantity.roundToDouble()) return quantity.toInt().toString();
  return quantity
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

double? parseQuantity(String raw) {
  final value = double.tryParse(raw.trim().replaceAll(',', ''));
  if (value == null || value <= 0) return null;
  return value;
}

DateTime? _readDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

const materialUnits = [
  'Bag',
  'Kg',
  'Ton',
  'Nos',
  'Cft',
  'Brass',
  'Litre',
  'Load',
  'Sqft'
];

class VendorDetails {
  const VendorDetails({
    required this.name,
    this.phone = '',
    this.place = '',
  });

  final String name;
  final String phone;
  final String place;
}

/// Vendors already used on purchases, keeping the latest phone and place.
List<VendorDetails> knownVendors(Iterable<MaterialMove> moves) {
  final seen = <String, VendorDetails>{};
  for (final move in moves) {
    if (!move.isPurchase) continue;
    final name = move.vendorName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.length < 2) continue;
    seen.putIfAbsent(
      name.toLowerCase(),
      () => VendorDetails(
          name: name, phone: move.vendorPhone, place: move.vendorPlace),
    );
  }
  final vendors = seen.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return vendors;
}

String matchVendorName(String typed, Iterable<VendorDetails> known) {
  final name = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
  for (final vendor in known) {
    if (vendor.name.toLowerCase() == name.toLowerCase()) return vendor.name;
  }
  return name;
}
