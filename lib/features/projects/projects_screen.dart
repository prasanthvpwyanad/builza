import 'package:flutter/material.dart';
import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money.dart';
import '../../core/utils/project_id.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/cashbook_entry.dart';
import '../../data/models/material_stock.dart';
import '../inventory/inventory_screen.dart';
import '../../data/models/project_work_item.dart';
import 'add_project_sheet.dart';
import 'project_detail_screen.dart';
import 'work_item_deadline.dart';

class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    final canAdd = session?.user?.canManageProjects ?? false;
    return StreamBuilder<List<CashbookEntry>>(
      stream: session?.watchCashbook() ?? Stream.value(const <CashbookEntry>[]),
      builder: (context, cashbook) {
        final entries = cashbook.data ?? const <CashbookEntry>[];
        return StreamBuilder<List<MaterialStock>>(
          stream: session?.watchMaterialStock() ?? Stream.value(const <MaterialStock>[]),
          builder: (context, stockSnap) {
            final stock = stockSnap.data ?? const <MaterialStock>[];
            return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Projects', style: AppType.page),
            const SizedBox(height: 4),
            const Text('Manage clients, agreements and project balances', style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: canAdd ? () => showAddProjectSheet(context) : null,
              icon: const Icon(Icons.add),
              label: const Text('Add project'),
            ),
            if (!canAdd) ...[
              const SizedBox(height: 8),
              const Text(
                'Only an admin or accounts manager can add projects.',
                style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
              ),
            ],
            const SizedBox(height: 12),
            ValueListenableBuilder<List<SampleProject>>(
              valueListenable: activeProjects,
              builder: (context, projects, _) {
                if (projects.isEmpty) {
                  return const Text('No projects yet.', style: TextStyle(color: AppColors.muted));
                }
                return Column(
                  children: [
                    for (final project in projects) _ProjectCard(project: project, entries: entries, stock: stock),
                  ],
                );
              },
            ),
          ],
            );
          },
        );
      },
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.entries, required this.stock});

  final SampleProject project;
  final List<CashbookEntry> entries;
  final List<MaterialStock> stock;

  @override
  Widget build(BuildContext context) {
    final balance = projectCashBalance(project, entries);
    final linked = cashbookEntriesForProject(project, entries);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openProjectDetails(context, project),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.apartment_rounded, color: AppColors.blue),
                  const SizedBox(width: 8),
                  Expanded(child: Text(project.name, style: AppType.projectTitle.copyWith(fontSize: 16))),
                  if (SessionScope.maybeOf(context)?.user?.canManageProjects ?? false)
                    IconButton(
                      tooltip: 'Edit project',
                      onPressed: () => showEditProjectSheet(context, project),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  IconButton(
                    tooltip: 'Delete project',
                    onPressed: () => confirmDeleteProject(context, project),
                    icon: const Icon(Icons.delete_outline, color: AppColors.red),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(displayProjectId(project.id), style: AppType.list.copyWith(color: AppColors.blue, fontSize: 13, letterSpacing: 0.4)),
              const SizedBox(height: 8),
              Text('Client: ${project.client}  •  ${project.location}', style: const TextStyle(color: AppColors.muted)),
              ProjectTileNextVisit(nextVisit: project.nextVisit),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Project balance', style: TextStyle(color: AppColors.muted)),
                  Text(
                    formatInr(balance),
                    style: TextStyle(fontWeight: FontWeight.w800, color: balance < 0 ? AppColors.red : AppColors.green),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                projectStockSummary(project.id, stock),
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              if (linked > 0) ...[
                const SizedBox(height: 4),
                Text(
                  linked == 1 ? '1 cashbook entry' : '$linked cashbook entries',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
              if (project.documents.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  project.documents.length == 1 ? '1 document' : '${project.documents.length} documents',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
              ProjectTileWorkStatus(
                status: displayedConstructionStatus(project.status, project.workItems),
                workItems: project.workItems,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
