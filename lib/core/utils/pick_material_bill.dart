import 'package:file_picker/file_picker.dart';

import '../../data/models/cashbook_entry.dart';
import 'auth_errors.dart';
import 'pick_project_document.dart';

const _billExtensions = {'pdf', 'png', 'jpg', 'jpeg', 'webp'};

/// Picks one optional bill for a Material cashbook entry.
Future<CashbookBillUpload?> pickMaterialBill() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: _billExtensions.toList(),
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;

  final file = result.files.first;
  final name = file.name.trim();
  final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  final bytes = file.bytes;
  if (name.isEmpty || !_billExtensions.contains(extension) || bytes == null || bytes.isEmpty) {
    throw const AuthFailure('Use a PDF or photo of the bill.');
  }
  if (bytes.length > maxCashbookBillBytes) {
    throw const AuthFailure('The bill must be under 15 MB.');
  }
  return CashbookBillUpload(
    fileName: name,
    bytes: bytes,
    contentType: contentTypeForFileName(name),
  );
}
