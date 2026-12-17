import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/builza_mark.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/project_work_item.dart';
import 'customer_project_screen.dart';

class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            BuilzaMark(),
            SizedBox(width: 10),
            Text('BUILZA', style: TextStyle(fontWeight: FontWeight.w400, letterSpacing: 1.1)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: session.signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: ValueListenableBuilder<List<SampleProject>>(
          valueListenable: activeProjects,
          builder: (context, projects, _) {
            if (projects.isEmpty) {
              final linked = session.user?.projectIds.isNotEmpty ?? false;
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Text(
                    linked
                        ? 'Your site is linked. Close BUILZA and open it again.'
                        : 'No site is linked to this account. Ask the builder to invite you again.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted, fontSize: 16),
                  ),
                ),
              );
            }
            if (projects.length == 1) {
              return CustomerProjectScreen(project: projects.first);
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Hello, ${session.user?.firstName ?? 'there'}', style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 8),
                const Text('Your sites', style: AppType.page),
                const SizedBox(height: 12),
                for (final project in projects)
                  Card(
                    child: ListTile(
                      title: Text(project.name, style: AppType.projectTitle.copyWith(fontSize: 16)),
                      subtitle: Text(displayedStatus(project), style: const TextStyle(color: AppColors.muted)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => Scaffold(
                            appBar: AppBar(title: Text(project.name, style: AppType.projectTitle.copyWith(fontSize: 18))),
                            body: CustomerProjectScreen(project: project),
                          )),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

String displayedStatus(SampleProject project) {
  return displayedConstructionStatus(project.status, project.workItems);
}
