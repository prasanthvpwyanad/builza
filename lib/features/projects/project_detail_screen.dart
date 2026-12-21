import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/money.dart';
import '../../core/utils/project_id.dart';
import '../../core/widgets/result_alert.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/cashbook_entry.dart';
import '../../data/models/due.dart';
import '../../data/models/material_stock.dart';
import '../../data/models/project_work_item.dart';
import '../customers/invite_customer_card.dart';
import '../customers/site_photos_section.dart';
import '../dues/add_due_sheet.dart';
import '../inventory/inventory_screen.dart';
import '../transactions/add_entry_sheet.dart';
import '../transactions/cashbook_entry_tile.dart';
import 'add_project_sheet.dart';
import 'next_visit_card.dart';
import 'project_documents_section.dart';
import 'project_work_items_card.dart';
import 'work_item_deadline.dart';

class ProjectDetailScreen extends StatelessWidget {
  const ProjectDetailScreen({super.key, required this.project});

  final SampleProject project;

  SampleProject _shown(List<SampleProject> projects) {
    for (final item in projects) {
      if (item.id == project.id) return item;
    }
    return project;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<SampleProject>>(
      valueListenable: activeProjects,
      builder: (context, projects, _) {
        final project = _shown(projects);
        final session = SessionScope.maybeOf(context);
        return Scaffold(
      appBar: AppBar(
        title: const Text('Project details'),
        actions: [
          if (session?.user?.canManageProjects ?? false)
            IconButton(
              tooltip: 'Edit project',
              onPressed: () => showEditProjectSheet(context, project),
              icon: const Icon(Icons.edit_outlined),
            ),
          IconButton(
            tooltip: 'Delete project',
            onPressed: () async {
              final deleted = await confirmDeleteProject(context, project);
              if (deleted && context.mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: StreamBuilder<List<CashbookEntry>>(
        stream: session?.watchCashbook() ?? Stream.value(const <CashbookEntry>[]),
        builder: (context, snapshot) {
          final entries = entriesForProject(project, snapshot.data ?? const <CashbookEntry>[]);
          final received = entries.where((entry) => !entry.isPaid).fold<int>(0, (sum, entry) => sum + entry.amount);
          final paid = entries.where((entry) => entry.isPaid).fold<int>(0, (sum, entry) => sum + entry.amount);
          return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(project.name, style: AppType.projectTitle.copyWith(fontSize: 24)),
          const SizedBox(height: 4),
          Text(displayProjectId(project.id), style: AppType.card.copyWith(color: AppColors.blue, letterSpacing: 0.4)),
          const SizedBox(height: 8),
          ConstructionStatusBar(
            status: displayedConstructionStatus(project.status, project.workItems),
            workItems: project.workItems,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: const Icon(Icons.place_outlined, size: 16),
                label: Text(project.location),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('Started ${project.startedOn}', style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Client', style: AppType.card),
                  const SizedBox(height: 10),
                  _InfoRow(icon: Icons.person_outline, label: 'Name', value: project.client),
                  const SizedBox(height: 8),
                  _InfoRow(icon: Icons.phone_outlined, label: 'Phone', value: project.clientPhone),
                  const SizedBox(height: 8),
                  _InfoRow(icon: Icons.apartment_outlined, label: 'Site', value: project.location),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          NextVisitCard(project: project),
          const SizedBox(height: 12),
          if (project.workItems.isNotEmpty || (session?.user?.canManageProjects ?? false)) ...[
            ProjectWorkItemsCard(project: project),
            const SizedBox(height: 12),
          ],
          ProjectDocumentsSection(project: project),
          const SizedBox(height: 12),
          if (session?.user?.canManageProjects ?? false) ...[
            InviteCustomerCard(project: project),
            const SizedBox(height: 12),
          ],
          SitePhotosSection(projectId: project.id, canAdd: session?.user?.canManageProjects ?? false),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Account', style: AppType.card),
                  const SizedBox(height: 12),
                  _MoneyRow(label: 'Agreement value', value: project.agreement),
                  _MoneyRow(label: 'Received from client', value: formatInr(received), color: AppColors.green),
                  _MoneyRow(label: 'Paid on site', value: formatInr(paid), color: AppColors.red),
                  const Divider(height: 22),
                  _MoneyRow(label: 'Project balance', value: formatInr(received - paid), emphasize: true),
                ],
              ),
            ),
          ),
          if (session?.user?.isCustomer != true) ...[
            const SizedBox(height: 12),
            StreamBuilder<List<MaterialStock>>(
              stream: session?.watchMaterialStock() ?? Stream.value(const <MaterialStock>[]),
              builder: (context, stockSnap) {
                return ProjectStockCard(
                  project: project,
                  stock: stockSnap.data ?? const <MaterialStock>[],
                  showActions: session?.user != null && session!.user!.isCustomer == false,
                );
              },
            ),
          ],
          const SizedBox(height: 18),
          const Text('Recent entries', style: AppType.section),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            const Text('No cashbook entries on this project yet.', style: TextStyle(color: AppColors.muted))
          else
            ...entries.map(
              (entry) => CashbookEntryTile(
                entry: entry,
                onTap: () => openCashbookEntryForEdit(context, entry),
              ),
            ),
          const SizedBox(height: 18),
          const Text('Pending dues', style: AppType.section),
          const SizedBox(height: 8),
          StreamBuilder<List<Due>>(
            stream: session?.watchDues() ?? Stream.value(const <Due>[]),
            builder: (context, duesSnapshot) {
              final dues = (duesSnapshot.data ?? const <Due>[])
                  .where((due) => due.isOpen && dueBelongsToProject(project, due))
                  .toList();
              if (dues.isEmpty) {
                return const Text('No pending dues on this project.', style: TextStyle(color: AppColors.muted));
              }
              return Column(
                children: dues
                    .map(
                      (due) => Card(
                        child: ListTile(
                          onTap: () => showDueSheet(context, due: due),
                          leading: CircleAvatar(
                            backgroundColor: due.isPayable ? const Color(0xFFFFEDEF) : const Color(0xFFE6F7F0),
                            child: Icon(Icons.pending_actions_outlined, color: due.isPayable ? AppColors.red : AppColors.green),
                          ),
                          title: Text(due.party, style: AppType.list),
                          subtitle: Text(due.note.trim().isEmpty ? (due.isPayable ? 'Payable' : 'Receivable') : due.note),
                          trailing: Text(
                            formatInr(due.amount),
                            style: TextStyle(fontWeight: FontWeight.w800, color: due.isPayable ? AppColors.red : AppColors.green),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          const Text('Notes', style: AppType.section),
          const SizedBox(height: 8),
          Text(project.notes, style: const TextStyle(color: AppColors.ink, height: 1.4)),
          const SizedBox(height: 16),
          const Text(
            'Cashbook figures are live. Client and site details are still sample project cards.',
            style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.35),
          ),
        ],
      );
        },
      ),
        );
      },
    );
  }
}

bool entryBelongsToProject(SampleProject project, CashbookEntry entry) {
  if (entry.projectId == project.id) return true;
  final name = project.name.trim().toLowerCase();
  if (name.isEmpty) return false;
  return entry.projectName.trim().toLowerCase() == name;
}

bool dueBelongsToProject(SampleProject project, Due due) {
  if (due.projectId == project.id) return true;
  final name = project.name.trim().toLowerCase();
  if (name.isEmpty) return false;
  return due.projectName.trim().toLowerCase() == name;
}

List<CashbookEntry> entriesForProject(SampleProject project, Iterable<CashbookEntry> entries) {
  return entries.where((entry) => entryBelongsToProject(project, entry)).toList();
}

int projectCashBalance(SampleProject project, Iterable<CashbookEntry> entries) {
  final linked = entriesForProject(project, entries);
  final received = linked.where((entry) => !entry.isPaid).fold<int>(0, (sum, entry) => sum + entry.amount);
  final paid = linked.where((entry) => entry.isPaid).fold<int>(0, (sum, entry) => sum + entry.amount);
  return received - paid;
}

int cashbookEntriesForProject(SampleProject project, Iterable<CashbookEntry> entries) {
  return entriesForProject(project, entries).length;
}

Future<bool> confirmDeleteProject(BuildContext context, SampleProject project) async {
  final session = SessionScope.maybeOf(context);
  List<CashbookEntry> entries = const [];
  if (session != null) {
    try {
      entries = await session.watchCashbook().first;
    } catch (_) {
      if (!context.mounted) return false;
      await showResultAlert(context, 'Could not check cashbook entries for this project.');
      return false;
    }
  }
  if (!context.mounted) return false;
  final linked = cashbookEntriesForProject(project, entries);
  if (linked > 0) {
    final label = linked == 1 ? '1 cashbook entry' : '$linked cashbook entries';
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cannot delete project'),
        content: Text('$label ${linked == 1 ? 'is' : 'are'} linked to ${project.name}. Delete is blocked until those entries are removed.'),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
        ],
      ),
    );
    return false;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete project?'),
      content: Text('${project.name} has no cashbook entries and will be removed from the project list.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  final current = SessionScope.maybeOf(context);
  try {
    if (current != null && current.isAuthenticated) {
      await current.removeProject(project.id);
    } else {
      deleteProject(project.id);
    }
  } on AuthFailure catch (error) {
    if (context.mounted) {
      await showResultAlert(context, error.message);
    }
    return false;
  }
  return true;
}

void openProjectDetails(BuildContext context, SampleProject project) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ProjectDetailScreen(project: project)),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.blue),
        const SizedBox(width: 10),
        Text('$label  ', style: const TextStyle(color: AppColors.muted)),
        Expanded(
          child: Text(value, style: AppType.list, textAlign: TextAlign.right),
        ),
      ],
    );
  }
}

class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
    required this.label,
    required this.value,
    this.color,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final Color? color;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: emphasize ? AppColors.ink : AppColors.muted,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: emphasize ? 18 : 15,
              color: color ?? AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
