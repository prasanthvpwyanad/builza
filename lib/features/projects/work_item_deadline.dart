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
      style: TextStyle(color: workItemTimingColor(timing), fontWeight: FontWeight.w400, fontSize: 12),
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
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          const Text('Next visit', style: TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w400)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              DateFormat('d MMM yyyy').format(visit),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: alert ? AppColors.red : AppColors.ink, fontWeight: FontWeight.w400, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class WorkProgressDots extends StatelessWidget {
  const WorkProgressDots({super.key, required this.status, required this.workItems, this.showNames = true});

  final String status;
  final List<ProjectWorkItem> workItems;
  final bool showNames;

  @override
  Widget build(BuildContext context) {
    final circles = workItems.isEmpty ? [workCircleForStatus(status)] : constructionCircles(workItems);
    return Column(
      children: [
        _ProgressDotLine(circles: circles),
        if (showNames && workItems.isNotEmpty) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              for (final item in workItems)
                Expanded(
                  child: Text(
                    shortWorkItemName(item.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w400, fontSize: 11),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ProgressDotLine extends StatelessWidget {
  const _ProgressDotLine({required this.circles});

  final List<WorkCircle> circles;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 10,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slot = circles.isEmpty ? 0.0 : constraints.maxWidth / circles.length;
          final inset = circles.length < 2 ? 0.0 : slot / 2;
          return Stack(
            alignment: Alignment.center,
            children: [
              if (circles.length > 1)
                for (var i = 0; i < circles.length - 1; i++)
                  Positioned(
                    left: inset + slot * i,
                    top: 4.5,
                    width: slot,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            workCircleColor(circles[i]),
                            workCircleColor(circles[i + 1]),
                          ],
                        ),
                      ),
                      child: const SizedBox(height: 1),
                    ),
                  ),
              Row(
                children: [
                  for (final circle in circles)
                    Expanded(
                      child: Center(
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: workCircleColor(circle), shape: BoxShape.circle),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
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

class ProjectTileWorkStatus extends StatelessWidget {
  const ProjectTileWorkStatus({super.key, required this.status, required this.workItems});

  final String status;
  final List<ProjectWorkItem> workItems;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: WorkProgressDots(status: status, workItems: workItems),
    );
  }
}

class ConstructionStatusBar extends StatelessWidget {
  const ConstructionStatusBar({super.key, required this.status, required this.workItems});

  final String status;
  final List<ProjectWorkItem> workItems;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WorkProgressDots(status: status, workItems: workItems, showNames: false),
        const SizedBox(height: 6),
        Text(
          status,
          style: TextStyle(color: constructionStatusColor(status), fontWeight: FontWeight.w400, fontSize: 12),
        ),
      ],
    );
  }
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
