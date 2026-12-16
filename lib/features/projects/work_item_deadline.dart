import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/project_work_item.dart';

const _dueSoon = Color(0xFFC47B12);

Future<DateTime?> pickCompletionDate(
  BuildContext context, {
  DateTime? initial,
  String? workName,
  String? helpText,
}) {
  final now = DateTime.now();
  final title = helpText ?? (workName == null || workName.trim().isEmpty ? 'Date to complete' : 'Date to complete $workName');
  return showDatePicker(
    context: context,
    helpText: title,
    initialDate: initial ?? now,
    firstDate: DateTime(2020),
    lastDate: DateTime(now.year + 5),
  ).then((date) => date == null ? null : DateTime(date.year, date.month, date.day));
}

class WorkDeadlineStatusText extends StatelessWidget {
  const WorkDeadlineStatusText({super.key, required this.deadline});

  final DateTime? deadline;

  @override
  Widget build(BuildContext context) {
    final timing = workItemTiming(deadline, DateTime.now());
    return Text(
      workItemTimingLabel(timing),
      style: TextStyle(color: workItemTimingColor(timing), fontWeight: FontWeight.w800, fontSize: 12),
    );
  }
}

Color constructionStatusColor(String status) {
  switch (status) {
    case 'Completed':
      return AppColors.green;
    case 'In progress':
      return const Color(0xFFE07A1F);
    case 'On hold':
      return _dueSoon;
    default:
      return const Color(0xFF9AA3B2);
  }
}

class ProjectTileNextVisit extends StatelessWidget {
  const ProjectTileNextVisit({super.key, required this.nextVisit});

  final DateTime? nextVisit;

  @override
  Widget build(BuildContext context) {
    final visit = nextVisit;
    if (visit == null) return const SizedBox.shrink();
    final alert = visitNeedsAlert(visit, DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          const Text('Next visit', style: TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text(
            DateFormat('d MMM yyyy').format(visit),
            style: TextStyle(color: alert ? AppColors.red : AppColors.ink, fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class ProjectTileWorkStatus extends StatelessWidget {
  const ProjectTileWorkStatus({super.key, required this.status, required this.workItems});

  final String status;
  final List<ProjectWorkItem> workItems;

  @override
  Widget build(BuildContext context) {
    final circles = workItems.isEmpty ? [workCircleForStatus(status)] : constructionCircles(workItems);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          for (var index = 0; index < circles.length; index++)
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: workCircleColor(circles[index]), shape: BoxShape.circle),
                  ),
                  if (index < workItems.length) ...[
                    const SizedBox(height: 4),
                    Text(
                      shortWorkItemName(workItems[index].name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: workCircleColor(circles[index]), fontWeight: FontWeight.w700, fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

WorkCircle workCircleForStatus(String status) {
  switch (status) {
    case 'Completed':
      return WorkCircle.completed;
    case 'In progress':
      return WorkCircle.inProgress;
    default:
      return WorkCircle.notCompleted;
  }
}

Color workCircleColor(WorkCircle circle) {
  switch (circle) {
    case WorkCircle.completed:
      return AppColors.green;
    case WorkCircle.inProgress:
      return const Color(0xFFE07A1F);
    case WorkCircle.notCompleted:
      return const Color(0xFFB7C0CC);
  }
}

class ConstructionStatusBar extends StatelessWidget {
  const ConstructionStatusBar({super.key, required this.status, required this.workItems});

  final String status;
  final List<ProjectWorkItem> workItems;

  @override
  Widget build(BuildContext context) {
    final circles = workItems.isEmpty ? [_circleForStatus(status)] : constructionCircles(workItems);
    return Wrap(
      spacing: 5,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final circle in circles)
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: workCircleColor(circle), shape: BoxShape.circle),
          ),
        Text(
          status,
          style: TextStyle(color: constructionStatusColor(status), fontWeight: FontWeight.w700, fontSize: 12),
        ),
      ],
    );
  }

  WorkCircle _circleForStatus(String status) => workCircleForStatus(status);
}

Color workItemTimingColor(WorkItemTiming timing) {
  switch (timing) {
    case WorkItemTiming.overdue:
      return AppColors.red;
    case WorkItemTiming.dueToday:
      return _dueSoon;
    case WorkItemTiming.dueSoon:
      return AppColors.blue;
    case WorkItemTiming.onTrack:
      return AppColors.green;
    case WorkItemTiming.missing:
      return AppColors.muted;
  }
}
