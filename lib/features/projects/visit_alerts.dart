import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/project_work_item.dart';
import 'project_detail_screen.dart';

List<SampleProject> projectsNeedingVisit(Iterable<SampleProject> projects, DateTime today) {
  final alerts = [
    for (final project in projects)
      if (project.nextVisit != null && visitNeedsAlert(project.nextVisit, today)) project,
  ]..sort((a, b) {
      final byUrgency = workItemUrgency(a.nextVisit, today).compareTo(workItemUrgency(b.nextVisit, today));
      if (byUrgency != 0) return byUrgency;
      return a.nextVisit!.compareTo(b.nextVisit!);
    });
  return alerts;
}

Future<void> showVisitSoonDialog(BuildContext context, List<SampleProject> alerts) {
  final today = DateTime.now();
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Visit soon', style: AppType.section),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final project in alerts)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(project.name, style: AppType.list),
                  subtitle: Text(
                    [
                      if (project.client.trim().isNotEmpty) project.client.trim(),
                      visitAlertLabel(project.nextVisit!, today),
                    ].join('\n'),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
                  onTap: () {
                    Navigator.of(dialogContext).pop();
                    openProjectDetails(context, project);
                  },
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    },
  );
}
