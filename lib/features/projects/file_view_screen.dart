import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';

class ViewableFile {
  const ViewableFile({
    required this.title,
    this.url = '',
    this.bytes,
    this.contentType = '',
    this.subtitle = '',
  });

  final String title;
  final String url;
  final Uint8List? bytes;
  final String contentType;
  final String subtitle;

  bool get hasBytes => bytes != null && bytes!.isNotEmpty;

  bool get isImage {
    final type = contentType.toLowerCase();
    if (type.startsWith('image/')) return true;
    final name = title.toLowerCase();
    return name.endsWith('.png') || name.endsWith('.jpg') || name.endsWith('.jpeg') || name.endsWith('.webp') || name.endsWith('.gif');
  }
}

Future<void> openFileView(
  BuildContext context, {
  required List<ViewableFile> files,
  required int index,
}) {
  final usable = files.where((file) => file.url.trim().isNotEmpty || file.hasBytes).toList();
  if (usable.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open that file.')));
    return Future.value();
  }
  final start = index.clamp(0, usable.length - 1);
  return Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => FileViewScreen(files: usable, initialIndex: start)),
  );
}

class FileViewScreen extends StatefulWidget {
  const FileViewScreen({super.key, required this.files, this.initialIndex = 0});

  final List<ViewableFile> files;
  final int initialIndex;

  @override
  State<FileViewScreen> createState() => _FileViewScreenState();
}

class _FileViewScreenState extends State<FileViewScreen> {
  late final PageController _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _openOutside(ViewableFile file) async {
    if (file.hasBytes) {
      final pdf = file.contentType.toLowerCase().contains('pdf') || file.title.toLowerCase().endsWith('.pdf');
      if (pdf) {
        await Printing.layoutPdf(name: file.title, onLayout: (_) async => file.bytes!);
        return;
      }
      await FilePicker.platform.saveFile(dialogTitle: 'Save file', fileName: file.title, bytes: file.bytes);
      return;
    }
    final uri = Uri.tryParse(file.url);
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open that file.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.files[_index];
    return Scaffold(
      backgroundColor: const Color(0xFF101820),
      appBar: AppBar(
        backgroundColor: const Color(0xFF101820),
        foregroundColor: Colors.white,
        title: Text(file.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (file.url.trim().isNotEmpty || (file.hasBytes && !file.isImage))
            IconButton(
              tooltip: 'Open file',
              onPressed: () => _openOutside(file),
              icon: const Icon(Icons.open_in_new),
            ),
        ],
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: widget.files.length,
        onPageChanged: (value) => setState(() => _index = value),
        itemBuilder: (context, index) {
          final item = widget.files[index];
          if (item.isImage) return _ImagePage(file: item);
          return _FilePage(file: item, onOpen: () => _openOutside(item));
        },
      ),
    );
  }
}

class _ImagePage extends StatelessWidget {
  const _ImagePage({required this.file});

  final ViewableFile file;

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      minScale: 1,
      maxScale: 4,
      child: Center(
        child: file.hasBytes
            ? Image.memory(file.bytes!, fit: BoxFit.contain)
            : Image.network(
          file.url,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const CircularProgressIndicator(color: Colors.white);
          },
          errorBuilder: (context, error, stackTrace) => const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.broken_image_outlined, color: Colors.white70, size: 48),
              SizedBox(height: 12),
              Text('Could not show this image.', style: TextStyle(color: Colors.white70)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilePage extends StatelessWidget {
  const _FilePage({required this.file, required this.onOpen});

  final ViewableFile file;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final pdf = file.contentType.toLowerCase().contains('pdf') || file.title.toLowerCase().endsWith('.pdf');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(pdf ? Icons.picture_as_pdf_outlined : Icons.description_outlined, color: Colors.white, size: 56),
            const SizedBox(height: 16),
            Text(
              file.title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
            ),
            if (file.subtitle.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(file.subtitle, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.placeholder)),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open file'),
            ),
          ],
        ),
      ),
    );
  }
}
