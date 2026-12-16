import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../data/models/project_document.dart';
import '../../data/repositories/project_documents_repository.dart';
import 'auth_errors.dart';

const projectDocumentKinds = ['Plan', 'Estimate', 'Agreement', 'Drawing', 'Other'];

const _allowedExtensions = {
  'pdf',
  'png',
  'jpg',
  'jpeg',
  'webp',
  'doc',
  'docx',
  'xls',
  'xlsx',
};

class PickedProjectFiles {
  const PickedProjectFiles({required this.files, this.warning});

  final List<ProjectFileUpload> files;
  final String? warning;
}

Future<PickedProjectFiles?> pickProjectDocuments(BuildContext context) async {
  final kind = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text('What kind of document is this?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            for (final item in projectDocumentKinds)
              ListTile(
                title: Text(item),
                subtitle: Text(_kindHint(item)),
                onTap: () => Navigator.pop(context, item),
              ),
          ],
        ),
      );
    },
  );
  if (kind == null) return null;

  final result = await FilePicker.platform.pickFiles(
    allowMultiple: true,
    type: FileType.custom,
    allowedExtensions: _allowedExtensions.toList(),
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;

  final files = <ProjectFileUpload>[];
  final skipped = <String>[];
  for (final file in result.files) {
    final name = file.name.trim();
    final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    final bytes = file.bytes;
    if (name.isEmpty || !_allowedExtensions.contains(extension) || bytes == null || bytes.isEmpty) {
      skipped.add(name.isEmpty ? 'A file' : name);
      continue;
    }
    if (bytes.length > maxProjectDocumentBytes) {
      skipped.add('$name is over 15 MB');
      continue;
    }
    files.add(
      ProjectFileUpload(
        kind: kind,
        fileName: name,
        bytes: bytes,
        contentType: contentTypeForFileName(name),
      ),
    );
  }
  if (files.isEmpty) {
    throw const AuthFailure('Use a PDF, photo, Word, or Excel file under 15 MB.');
  }
  return PickedProjectFiles(
    files: files,
    warning: skipped.isEmpty ? null : 'Skipped ${skipped.join(', ')}.',
  );
}

String contentTypeForFileName(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.doc')) return 'application/msword';
  if (lower.endsWith('.docx')) return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  if (lower.endsWith('.xls')) return 'application/vnd.ms-excel';
  if (lower.endsWith('.xlsx')) return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  return 'application/octet-stream';
}

String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String _kindHint(String kind) {
  switch (kind) {
    case 'Plan':
      return 'Floor plan, elevation, or structural drawing';
    case 'Estimate':
      return 'Cost estimate or quotation';
    case 'Agreement':
      return 'Contract or client approval';
    case 'Drawing':
      return 'Any other drawing for this building';
    default:
      return 'Any other file for this building';
  }
}
