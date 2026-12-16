import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/project_work_item.dart';
import 'work_item_deadline.dart';

class ProjectWorkItemsCard extends StatefulWidget {
  const ProjectWorkItemsCard({super.key, required this.project});

  final SampleProject project;

  @override
  State<ProjectWorkItemsCard> createState() => _ProjectWorkItemsCardState();
}

class _ProjectWorkItemsCardState extends State<ProjectWorkItemsCard> {
  bool _saving = false;

  Future<void> _persist(List<ProjectWorkItem> items) async {
    setState(() => _saving = true);
    try {
      final session = SessionScope.maybeOf(context);
      if (session != null && session.isAuthenticated) {
        await session.updateProjectWorkItems(project: widget.project, workItems: items);
      } else {
        replaceProject(widget.project.withWorkItems(items));
      }
    } on AuthFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changeDate(ProjectWorkItem item) async {
    if (_saving) return;
    final date = await pickCompletionDate(context, initial: item.deadline, workName: item.name);
    if (date == null || !mounted) return;
    await _persist([
      for (final current in widget.project.workItems)
        if (current.name.toLowerCase() == item.name.toLowerCase())
          ProjectWorkItem(name: current.name, deadline: date, completed: current.completed)
        else
          current,
    ]);
  }

  Future<void> _toggleComplete(ProjectWorkItem item, bool completed) async {
    if (_saving) return;
    final items = [
      for (final current in widget.project.workItems)
        if (current.name.toLowerCase() == item.name.toLowerCase())
          ProjectWorkItem(name: current.name, deadline: current.deadline, completed: completed)
        else
          current,
    ];
    final nextStatus = statusForCompletedWork(widget.project.status, items);
    final becameCompleted = widget.project.status != 'Completed' && nextStatus == 'Completed';
    await _persist(items);
    if (!mounted || !becameCompleted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${widget.project.name} is Completed. Every work item is done.')),
    );
  }

  Future<void> _addItem() async {
    if (_saving) return;
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _ChooseWorkItemSheet(),
    );
    if (name == null || !mounted) return;
    final trimmed = name.trim();
    if (trimmed.length < 2) return;
    ProjectWorkItem? current;
    for (final item in widget.project.workItems) {
      if (item.name.toLowerCase() == trimmed.toLowerCase()) current = item;
    }
    final date = await pickCompletionDate(context, initial: current?.deadline, workName: trimmed);
    if (date == null || !mounted) return;
    await _persist([
      for (final item in widget.project.workItems)
        if (item.name.toLowerCase() != trimmed.toLowerCase()) item,
      ProjectWorkItem(name: current?.name ?? trimmed, deadline: date, completed: current?.completed ?? false),
    ]);
  }

  Future<void> _remove(ProjectWorkItem item) async {
    if (_saving) return;
    await _persist([
      for (final current in widget.project.workItems)
        if (current.name.toLowerCase() != item.name.toLowerCase()) current,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    final canEdit = session == null || (session.user?.canManageProjects ?? false);
    final items = widget.project.workItems;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Work items', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            const Text(
              'Tick an item when that work is finished. The project becomes Completed when every item is done.',
              style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              const Text('No work items yet.', style: TextStyle(color: AppColors.muted))
            else
              for (final item in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Checkbox(
                    value: item.completed,
                    onChanged: canEdit && !_saving ? (value) => _toggleComplete(item, value ?? false) : null,
                  ),
                  title: Text(
                    item.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      decoration: item.completed ? TextDecoration.lineThrough : null,
                      color: item.completed ? AppColors.muted : AppColors.ink,
                    ),
                  ),
                  subtitle: Text(item.deadline == null ? 'Choose a completion date' : 'Complete by ${item.deadlineLabel}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (item.completed)
                        const Text('Completed', style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w800, fontSize: 12))
                      else
                        WorkDeadlineStatusText(deadline: item.deadline),
                      if (canEdit)
                        IconButton(
                          tooltip: 'Remove work item',
                          onPressed: _saving ? null : () => _remove(item),
                          icon: const Icon(Icons.close, color: AppColors.muted),
                        ),
                    ],
                  ),
                  onTap: canEdit && !_saving ? () => _changeDate(item) : null,
                ),
            if (canEdit) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _saving ? null : _addItem,
                icon: _saving
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add),
                label: const Text('Add work item'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChooseWorkItemSheet extends StatefulWidget {
  const _ChooseWorkItemSheet();

  @override
  State<_ChooseWorkItemSheet> createState() => _ChooseWorkItemSheetState();
}

class _ChooseWorkItemSheetState extends State<_ChooseWorkItemSheet> {
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _choose(String name) {
    final trimmed = name.trim();
    if (trimmed.length < 2) return;
    Navigator.pop(context, trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Add a work item', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            const Text(
              'Choose the work, then set the date it should be completed.',
              style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in suggestedWorkItems)
                  ActionChip(label: Text(item), onPressed: () => _choose(item)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _custom,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.done,
                    onSubmitted: _choose,
                    decoration: const InputDecoration(hintText: 'Add another item'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Add item',
                  onPressed: () => _choose(_custom.text),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
