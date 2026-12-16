import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/pick_project_document.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/project_document.dart';
import 'file_view_screen.dart';

class ProjectDocumentsSection extends StatefulWidget {
  const ProjectDocumentsSection({super.key, required this.project});

  final SampleProject project;

  @override
  State<ProjectDocumentsSection> createState() => _ProjectDocumentsSectionState();
}

class _ProjectDocumentsSectionState extends State<ProjectDocumentsSection> {
  bool _busy = false;

  Future<void> _upload() async {
    if (_busy) return;
    try {
      final picked = await pickProjectDocuments(context);
      if (picked == null || !mounted) return;
      if (picked.warning != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(picked.warning!)));
      }
      setState(() => _busy = true);
      final session = SessionScope.maybeOf(context);
      if (session == null || !session.isAuthenticated) {
        throw const AuthFailure('Sign in to upload documents.');
      }
      await session.attachProjectDocuments(project: widget.project, files: picked.files);
      if (!mounted) return;
      final count = picked.files.length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(count == 1 ? 'Document uploaded.' : '$count documents uploaded.')),
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(ProjectDocument document) async {
    if (_busy) return;
    final documents = widget.project.documents;
    final index = documents.indexWhere((item) => item.id == document.id);
    final session = SessionScope.maybeOf(context);
    setState(() => _busy = true);
    try {
      final files = <ViewableFile>[];
      for (final item in documents) {
        Uint8List? bytes;
        if (item.isStoredWithProject) {
          if (session == null) throw const AuthFailure('Sign in to open documents.');
          bytes = await session.loadProjectDocument(projectId: widget.project.id, documentId: item.id);
        }
        files.add(
          ViewableFile(
            title: item.name.isEmpty ? item.fileName : item.name,
            url: item.downloadUrl,
            bytes: bytes,
            contentType: item.contentType,
            subtitle: '${item.kind}  •  ${formatFileSize(item.sizeBytes)}',
          ),
        );
      }
      if (!mounted) return;
      openFileView(context, index: index < 0 ? 0 : index, files: files);
    } on AuthFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(ProjectDocument document) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove document?'),
        content: Text('${document.name} will be removed from this project.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final session = SessionScope.maybeOf(context);
      if (session == null || !session.isAuthenticated) {
        throw const AuthFailure('Sign in to remove documents.');
      }
      await session.removeProjectDocument(project: widget.project, document: document);
    } on AuthFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = SessionScope.maybeOf(context)?.user?.canManageProjects ?? false;
    final documents = widget.project.documents;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Documents', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            const Text(
              'Plan, estimate, and any other file for this building.',
              style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 12),
            if (documents.isEmpty)
              const Text('No documents uploaded yet.', style: TextStyle(color: AppColors.muted))
            else
              for (final document in documents)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(_iconFor(document), color: AppColors.blue),
                  title: Text(document.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${document.kind}  •  ${formatFileSize(document.sizeBytes)}'),
                  onTap: () => _open(document),
                  trailing: canEdit
                      ? IconButton(
                          tooltip: 'Remove document',
                          onPressed: _busy ? null : () => _delete(document),
                          icon: const Icon(Icons.close, color: AppColors.red),
                        )
                      : const Icon(Icons.open_in_new, color: AppColors.muted),
                ),
            if (canEdit) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _upload,
                icon: _busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.upload_file_outlined),
                label: const Text('Upload document'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  IconData _iconFor(ProjectDocument document) {
    final type = document.contentType.toLowerCase();
    if (type.startsWith('image/')) return Icons.image_outlined;
    if (type == 'application/pdf') return Icons.picture_as_pdf_outlined;
    return Icons.description_outlined;
  }
}
