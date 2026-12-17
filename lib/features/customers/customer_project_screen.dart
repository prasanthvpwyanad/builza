import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/project_id.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/project_work_item.dart';
import '../projects/project_documents_section.dart';
import '../projects/work_item_deadline.dart';
import 'site_photos_section.dart';

class CustomerProjectScreen extends StatelessWidget {
  const CustomerProjectScreen({super.key, required this.project});

  final SampleProject project;

  @override
  Widget build(BuildContext context) {
    final status = displayedConstructionStatus(project.status, project.workItems);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(project.name, style: AppType.projectTitle.copyWith(fontSize: 24)),
        const SizedBox(height: 4),
        Text(displayProjectId(project.id), style: AppType.list.copyWith(color: AppColors.blue, letterSpacing: 0.4)),
        const SizedBox(height: 8),
        Text('Client: ${project.client}', style: const TextStyle(color: AppColors.muted)),
        ProjectTileNextVisit(nextVisit: project.nextVisit),
        const SizedBox(height: 16),
        const Text('Work status', style: AppType.card),
        const SizedBox(height: 8),
        if (project.workItems.isEmpty)
          Text(status, style: TextStyle(color: constructionStatusColor(status), fontWeight: FontWeight.w400))
        else
          ProjectTileWorkStatus(status: status, workItems: project.workItems),
        const SizedBox(height: 16),
        ProjectDocumentsSection(project: project),
        const SizedBox(height: 12),
        SitePhotosSection(projectId: project.id, canAdd: true),
      ],
    );
  }
}
