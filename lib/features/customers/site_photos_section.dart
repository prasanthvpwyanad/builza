import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../data/models/customer_photo.dart';
import '../projects/file_view_screen.dart';

class SitePhotosSection extends StatefulWidget {
  const SitePhotosSection({super.key, required this.projectId, required this.canAdd});

  final String projectId;
  final bool canAdd;

  @override
  State<SitePhotosSection> createState() => _SitePhotosSectionState();
}

class _SitePhotosSectionState extends State<SitePhotosSection> {
  bool _busy = false;

  Future<void> _add() async {
    if (_busy) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
            ],
          ),
        );
      },
    );
    if (source == null || !mounted) return;
    final session = SessionScope.maybeOf(context);
    if (session == null) return;
    setState(() => _busy = true);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 70,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) throw const AuthFailure('Could not read that image.');
      final name = file.name.trim();
      final type = (file.mimeType ?? '').toLowerCase();
      final contentType = type == 'image/png' || name.toLowerCase().endsWith('.png')
          ? 'image/png'
          : type == 'image/webp' || name.toLowerCase().endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
      await session.addCustomerPhoto(
        projectId: widget.projectId,
        fileName: name.isEmpty ? 'photo.jpg' : name,
        bytes: bytes,
        contentType: contentType,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Photo sent.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeFirebaseError(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(List<CustomerPhoto> photos, CustomerPhoto photo) {
    final index = photos.indexWhere((item) => item.id == photo.id);
    openFileView(
      context,
      index: index < 0 ? 0 : index,
      files: [
        for (final item in photos)
          ViewableFile(
            title: item.uploadedByName.isEmpty ? 'Photo' : item.uploadedByName,
            url: item.downloadUrl,
            bytes: item.bytes.isEmpty ? null : item.bytes,
            contentType: item.contentType.isEmpty ? 'image/jpeg' : item.contentType,
            subtitle: item.createdAt == null ? '' : DateFormat('d MMM yyyy').format(item.createdAt!),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Site photos', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            const Text(
              'Photos shared between the customer and the builder.',
              style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 12),
            if (session == null)
              const Text('Sign in to see photos.', style: TextStyle(color: AppColors.muted))
            else
              StreamBuilder<List<CustomerPhoto>>(
                stream: session.watchCustomerPhotos(widget.projectId),
                builder: (context, snapshot) {
                  final photos = snapshot.data ?? const <CustomerPhoto>[];
                  if (photos.isEmpty) {
                    return const Text('No photos yet.', style: TextStyle(color: AppColors.muted));
                  }
                  return Column(
                    children: [
                      for (final photo in photos)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: _PhotoThumb(photo: photo),
                          ),
                          title: Text(
                            photo.uploadedByName.isEmpty ? 'Photo' : photo.uploadedByName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            photo.createdAt == null ? 'Photo' : DateFormat('d MMM yyyy').format(photo.createdAt!),
                            style: const TextStyle(color: AppColors.muted),
                          ),
                          onTap: () => _open(photos, photo),
                        ),
                    ],
                  );
                },
              ),
            if (widget.canAdd) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _add,
                icon: _busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_a_photo_outlined),
                label: const Text('Add image'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb({required this.photo});

  final CustomerPhoto photo;

  @override
  Widget build(BuildContext context) {
    const broken = SizedBox(
      width: 52,
      height: 52,
      child: Icon(Icons.image_outlined, color: AppColors.blue),
    );
    if (photo.bytes.isNotEmpty) {
      return Image.memory(
        photo.bytes,
        width: 52,
        height: 52,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => broken,
      );
    }
    if (photo.downloadUrl.isEmpty) return broken;
    return Image.network(
      photo.downloadUrl,
      width: 52,
      height: 52,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => broken,
    );
  }
}
