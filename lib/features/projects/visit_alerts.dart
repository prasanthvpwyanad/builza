import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/project_work_item.dart';
import 'project_detail_screen.dart';
import 'work_item_deadline.dart';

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
  final count = alerts.length;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: const Color(0xFFFFF8F3),
        elevation: 10,
        shadowColor: const Color(0x40102D50),
        alignment: const Alignment(0, -0.08),
        insetPadding: const EdgeInsets.fromLTRB(22, 40, 22, 36),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.navy, AppColors.blue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.event_available_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Visit soon',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 0.15,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            count == 1 ? '1 site visit needs attention' : '$count site visits need attention',
                            style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                  itemCount: alerts.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final project = alerts[index];
                    return _VisitAlertCard(
                      project: project,
                      today: today,
                      onTap: () {
                        Navigator.of(dialogContext).pop();
                        openProjectDetails(context, project);
                      },
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Close', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _VisitAlertCard extends StatelessWidget {
  const _VisitAlertCard({
    required this.project,
    required this.today,
    required this.onTap,
  });

  final SampleProject project;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final visit = project.nextVisit!;
    final timing = workItemTiming(visit, today);
    final color = workItemTimingColor(timing);
    final client = project.client.trim();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            children: [
              Container(
                width: 54,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      DateFormat('d').format(visit),
                      style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w600, height: 1.1),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat('MMM').format(visit).toUpperCase(),
                      style: TextStyle(color: color, fontSize: 11, letterSpacing: 0.6, height: 1.1),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(project.name, style: AppType.list.copyWith(fontSize: 16, height: 1.25)),
                    if (client.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(client, style: const TextStyle(color: AppColors.muted, fontSize: 13, height: 1.3)),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        visitAlertLabel(visit, today),
                        style: TextStyle(color: color, fontSize: 12, height: 1.2),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
