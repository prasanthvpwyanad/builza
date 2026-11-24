import 'package:builza/data/demo/sample_projects.dart';
import 'package:builza/data/models/app_user.dart';
import 'package:builza/data/models/cashbook_entry.dart';
import 'package:builza/features/projects/add_project_sheet.dart';
import 'package:builza/features/projects/project_detail_screen.dart';
import 'package:builza/features/projects/projects_screen.dart';
import 'package:builza/features/transactions/add_entry_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('counts cashbook entries that belong to a project', () {
    final project = sampleProjects.first;
    final other = sampleProjects[1];
    final linked = CashbookEntry(
      id: '1',
      type: 'paid',
      amount: 2500,
      projectId: project.id,
      projectName: project.name,
      category: 'Material',
      paymentMode: 'Cash',
      description: 'Cement',
      createdBy: 'u',
      createdByName: 'Admin',
    );
    final namedOnly = CashbookEntry(
      id: '2',
      type: 'received',
      amount: 1000,
      projectId: 'old-id',
      projectName: '  ${project.name.toLowerCase()}  ',
      category: 'Advance',
      paymentMode: 'UPI',
      description: '',
      createdBy: 'u',
      createdByName: 'Admin',
    );

    expect(cashbookEntriesForProject(project, [linked, namedOnly]), 2);
    expect(projectCashBalance(project, [namedOnly]), 1000);
    expect(cashbookEntriesForProject(other, [linked, namedOnly]), 0);
    expect(projectCashBalance(other, [linked, namedOnly]), 0);
    expect(cashbookEntriesForProject(project, const []), 0);
  });

  test('only an admin or accounts manager can add projects', () {
    AppUser user(String role) => AppUser(
          uid: 'u',
          companyId: 'c',
          email: 'a@builza.test',
          displayName: 'Asha',
          role: role,
          adminSlot: 1,
        );

    expect(user(UserPrivileges.admin).canManageProjects, isTrue);
    expect(user(UserPrivileges.accountsManager).canManageProjects, isTrue);
    expect(user(UserPrivileges.member).canManageProjects, isFalse);
  });

  test('addProject appends a project to the list', () {
    final before = List<SampleProject>.of(activeProjects.value);
    addProject(
      const SampleProject(
        id: 'test-project',
        name: 'TEST SITE',
        client: 'Client',
        clientPhone: '—',
        location: 'Wayanad',
        status: 'In progress',
        startedOn: '20 Nov 2026',
        agreement: '₹ 0',
        received: '₹ 0',
        paid: '₹ 0',
        balance: '₹ 0',
        notes: '',
        entries: [],
        dues: [],
      ),
    );
    expect(activeProjects.value.last.name, 'TEST SITE');
    activeProjects.value = before;
  });

  testWidgets('Add project stays off until an admin or accounts manager is signed in', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ProjectsScreen())));
    final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Add project'));
    expect(button.onPressed, isNull);
    expect(find.text('Only an admin or accounts manager can add projects.'), findsOneWidget);
  });

  testWidgets('Add project form collects the project details', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AddProjectSheet())));
    expect(find.text('Project name'), findsOneWidget);
    expect(find.text('Client name'), findsOneWidget);
    expect(find.text('Save project'), findsOneWidget);
  });

  testWidgets('editing a cashbook entry offers delete', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AddEntrySheet(
            entry: CashbookEntry(
              id: 'entry-1',
              type: 'paid',
              amount: 2500,
              projectId: 'amrutha-wayanad',
              projectName: 'AMRUTHA WAYANAD',
              category: 'Material',
              paymentMode: 'Cash',
              description: 'Cement',
              createdBy: 'u',
              createdByName: 'Admin',
            ),
          ),
        ),
      ),
    );
    expect(find.text('Delete entry'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('Date'), findsOneWidget);
  });
}
