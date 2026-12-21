import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/widgets/result_alert.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/project_work_item.dart';
import 'work_item_deadline.dart';

class NextVisitCard extends StatefulWidget {
  const NextVisitCard({super.key, required this.project});

  final SampleProject project;

  @override
  State<NextVisitCard> createState() => _NextVisitCardState();
}

class _NextVisitCardState extends State<NextVisitCard> {
  bool _saving = false;

  Future<void> _changeDate() async {
    if (_saving) return;
    final date = await pickCompletionDate(
      context,
      initial: widget.project.nextVisit,
      helpText: 'Next visit date',
    );
    if (date == null || !mounted) return;
    setState(() => _saving = true);
    try {
      final session = SessionScope.maybeOf(context);
      if (session != null && session.isAuthenticated) {
        await session.updateNextVisit(project: widget.project, nextVisit: date);
      } else {
        replaceProject(widget.project.withNextVisit(date));
      }
    } on AuthFailure catch (error) {
      if (mounted) {
        await showResultAlert(context, error.message);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = SessionScope.maybeOf(context)?.user?.canManageProjects ?? false;
    final visit = widget.project.nextVisit;
    final today = DateTime.now();
    return Card(
      child: ListTile(
        leading: Icon(
          Icons.event_outlined,
          color: visit != null && visitNeedsAlert(visit, today) ? AppColors.red : AppColors.blue,
        ),
        title: Text('Next visit', style: AppType.projectTitle.copyWith(fontSize: 16)),
        subtitle: Text(
          visit == null ? 'Choose the next site visit' : visitAlertLabel(visit, today),
          style: TextStyle(color: visit != null && visitNeedsAlert(visit, today) ? AppColors.red : AppColors.muted),
        ),
        trailing: !canEdit
            ? null
            : _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Change', style: TextStyle(color: AppColors.blue, fontWeight: FontWeight.w700)),
        onTap: canEdit && !_saving ? _changeDate : null,
      ),
    );
  }
}
