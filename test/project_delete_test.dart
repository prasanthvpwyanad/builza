import 'package:builza/core/utils/project_id.dart';
import 'package:builza/data/demo/sample_projects.dart';
import 'package:builza/data/models/app_user.dart';
import 'package:builza/data/models/cashbook_entry.dart';
import 'package:builza/data/models/project_work_item.dart';
import 'package:builza/features/customers/customer_project_screen.dart';
import 'package:builza/features/projects/file_view_screen.dart';
import 'package:builza/features/dashboard/dashboard_screen.dart';
import 'package:builza/features/shell/main_shell.dart';
import 'package:builza/features/projects/add_project_sheet.dart';
import 'package:builza/features/projects/project_work_items_card.dart';
import 'package:builza/features/projects/project_detail_screen.dart';
import 'package:builza/features/projects/projects_screen.dart';
import 'package:builza/features/transactions/add_entry_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a project id is a short date code without the project name', () {
    final id = newProjectId(now: DateTime(2026, 12, 12));
    expect(id, startsWith('12DEC-'));
    expect(id.length, 8);
    final again = newProjectId(now: DateTime(2026, 12, 12), taken: [id]);
    expect(again, isNot(id));
    expect(again, startsWith('12DEC-'));
    final shown = displayProjectId('kamala-1795579444588');
    expect(shown, startsWith('25NOV-'));
    expect(shown.length, 8);
    expect(shown.toLowerCase(), isNot(contains('kamala')));
  });

  test('demo projects are not shown by default', () {
    expect(activeProjects.value, isEmpty);
  });

  test('saved project data keeps uploaded documents', () {
    final project = SampleProject.fromMap('site-1', {
      'name': 'SITE',
      'documents': [
        {
          'id': 'doc-1',
          'name': 'Ground floor plan.pdf',
          'kind': 'Plan',
          'fileName': 'Ground floor plan.pdf',
          'contentType': 'application/pdf',
          'sizeBytes': 1200,
          'storagePath': 'companies/c/projects/site-1/documents/doc-1/plan.pdf',
          'downloadUrl': 'https://example.com/plan.pdf',
        },
        {'kind': 'Estimate'},
      ],
    });
    expect(project.documents, hasLength(1));
    expect(project.documents.first.kind, 'Plan');
    expect(project.documents.first.fileName, 'Ground floor plan.pdf');
    final saved = project.toMap()['documents'] as List;
    expect(saved, hasLength(1));
  });

  test('each work item keeps its completion date', () {
    final project = SampleProject.fromMap('site-1', {
      'name': 'SITE',
      'workItems': [
        'Column footing',
        {'name': 'Pillar works', 'deadline': '2026-12-15'},
        {'name': 'Basement', 'deadline': '2026-12-01'},
      ],
    });
    expect(project.workItems.map((item) => item.name),
        ['Column footing', 'Pillar works', 'Basement']);
    expect(project.workItems.first.deadline, isNull);
    expect(
        workItemTiming(project.workItems[1].deadline, DateTime(2026, 12, 11)),
        WorkItemTiming.dueSoon);
    expect(
        workItemTiming(project.workItems[2].deadline, DateTime(2026, 12, 11)),
        WorkItemTiming.overdue);
    expect(workItemTimingLabel(WorkItemTiming.overdue), 'Overdue');
    final saved = project.toMap()['workItems'] as List;
    expect((saved[1] as Map)['deadline'], '2026-12-15');
  });

  test('a project keeps its next visit and alerts when that date is close', () {
    final project = SampleProject.fromMap('site-1', {
      'name': 'KAMALA',
      'nextVisit': '2026-12-11',
    });
    expect(project.nextVisit, DateTime(2026, 12, 11));
    expect(visitNeedsAlert(project.nextVisit, DateTime(2026, 12, 11)), isTrue);
    expect(visitAlertLabel(project.nextVisit!, DateTime(2026, 12, 11)),
        'Visit today · 11 Dec 2026');
    expect(visitNeedsAlert(DateTime(2026, 12, 20), DateTime(2026, 12, 11)),
        isFalse);
    expect(project.toMap()['nextVisit'], '2026-12-11');
  });

  test('finishing every work item marks the project Completed', () {
    final project = SampleProject.fromMap('site-1', {
      'name': 'SITE',
      'status': 'In progress',
      'workItems': [
        {'name': 'Column footing', 'completed': true, 'deadline': '2026-12-20'},
        {'name': 'Pillar works', 'completed': false},
      ],
    });
    expect(project.workItems.first.completed, isTrue);
    expect(project.workItems.last.completed, isFalse);
    expect(statusForCompletedWork(project.status, project.workItems),
        'In progress');
    final done = project.withWorkItems([
      for (final item in project.workItems)
        ProjectWorkItem(
            name: item.name, deadline: item.deadline, completed: true),
    ]);
    expect(done.status, 'Completed');
    expect(done.toMap()['status'], 'Completed');
    expect((done.toMap()['workItems'] as List).first['completed'], isTrue);
    final reopened = done.withWorkItems([
      const ProjectWorkItem(name: 'Column footing'),
      const ProjectWorkItem(name: 'Pillar works', completed: true),
    ]);
    expect(reopened.status, 'In progress');
    final held = SampleProject.fromMap('site-2', {
      'name': 'HOLD',
      'status': 'On hold',
      'workItems': [
        {'name': 'Slab', 'completed': false},
      ],
    });
    expect(held.withWorkItems(held.workItems).status, 'Not started');
  });

  test('construction status follows finished work items', () {
    expect(constructionStatus(const []), 'Not started');
    expect(constructionStatus(const [ProjectWorkItem(name: 'Column footing')]),
        'Not started');
    expect(
      constructionStatus(const [
        ProjectWorkItem(name: 'Column footing', completed: true),
        ProjectWorkItem(name: 'Pillar works'),
      ]),
      'In progress',
    );
    expect(
        constructionStatus(
            const [ProjectWorkItem(name: 'Column footing', completed: true)]),
        'Completed');
    expect(shortWorkItemName('Column footing'), 'Footing');
    expect(shortWorkItemName('Plumbing works'), 'Plumb');
    expect(shortWorkItemName('Site clearing'), 'Site');
    expect(
      constructionCircles(const [
        ProjectWorkItem(name: 'Column footing', completed: true),
        ProjectWorkItem(name: 'Pillar works', completed: true),
        ProjectWorkItem(name: 'Basement'),
        ProjectWorkItem(name: 'Structure'),
      ]),
      [
        WorkCircle.completed,
        WorkCircle.completed,
        WorkCircle.inProgress,
        WorkCircle.notCompleted
      ],
    );
  });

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

  test('a labourer name is kept and offered again without duplicates', () {
    final entries = [
      CashbookEntry(
        id: '1',
        type: 'paid',
        amount: 800,
        projectId: 'a',
        projectName: 'A',
        category: 'Labour',
        paymentMode: 'Cash',
        description: 'Wages',
        createdBy: 'u',
        createdByName: 'Admin',
        labourerName: 'Raju',
      ),
      CashbookEntry(
        id: '2',
        type: 'paid',
        amount: 500,
        projectId: 'a',
        projectName: 'A',
        category: 'Material',
        paymentMode: 'Cash',
        description: 'Cement',
        createdBy: 'u',
        createdByName: 'Admin',
        labourerName: 'Ignored',
      ),
      CashbookEntry(
        id: '3',
        type: 'paid',
        amount: 800,
        projectId: 'a',
        projectName: 'A',
        category: 'Labour',
        paymentMode: 'Cash',
        description: 'Wages',
        createdBy: 'u',
        createdByName: 'Admin',
        labourerName: 'raju',
      ),
    ];
    expect(knownLabourerNames(entries), ['Raju']);
    expect(matchLabourerName('  RAJU ', knownLabourerNames(entries)), 'Raju');
    expect(matchLabourerName('Suresh', knownLabourerNames(entries)), 'Suresh');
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
    final customer = user(UserPrivileges.customer);
    expect(customer.isCustomer, isTrue);
    expect(customer.canManageProjects, isFalse);
    expect(customer.canEditCashbook, isFalse);
    expect(user(UserPrivileges.admin).canEditStock, isTrue);
    expect(user(UserPrivileges.accountsManager).canEditStock, isFalse);
    expect(user(UserPrivileges.member).canEditStock, isFalse);
    expect(user(UserPrivileges.supervisor).canRecordSiteExpense, isTrue);
    expect(user(UserPrivileges.member).canManageSiteCash, isFalse);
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

  testWidgets(
      'Add project stays off until an admin or accounts manager is signed in',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: ProjectsScreen())));
    final button = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Add project'));
    expect(button.onPressed, isNull);
    expect(find.text('Only an admin or accounts manager can add projects.'),
        findsOneWidget);
  });

  testWidgets('Add project form collects the project details', (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: AddProjectSheet())));
    expect(find.text('Project name'), findsOneWidget);
    expect(find.text('Client name'), findsOneWidget);
    expect(find.text('Save project'), findsOneWidget);
    expect(find.text('Next visit'), findsOneWidget);
    expect(find.text('Column footing'), findsOneWidget);
    expect(find.text('Pillar works'), findsOneWidget);
    expect(find.text('Basement'), findsOneWidget);
    expect(find.text('Structure'), findsOneWidget);
    expect(find.text('Interior works'), findsOneWidget);
    expect(find.text('Plumbing works'), findsOneWidget);
    expect(find.text('Wiring works'), findsOneWidget);
    expect(find.text('Add another item'), findsOneWidget);
    expect(find.text('Documents'), findsOneWidget);
    expect(find.text('Upload document'), findsOneWidget);
  });

  testWidgets('Edit project form shows the saved project', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AddProjectSheet(
            project: SampleProject(
              id: 'kamala',
              name: 'KAMALA',
              client: 'Kamal',
              clientPhone: '—',
              location: 'Wayanad',
              status: 'In progress',
              startedOn: '1 Dec 2026',
              agreement: '₹ 45,000',
              received: '₹ 0',
              paid: '₹ 0',
              balance: '₹ 0',
              notes: 'Site notes',
              workItems: const [ProjectWorkItem(name: 'Column footing')],
              entries: [],
              dues: [],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Edit project'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('KAMALA'), findsOneWidget);
    expect(find.text('Kamal'), findsOneWidget);
    expect(find.text('Site notes'), findsOneWidget);
  });

  testWidgets('project snapshot shows short work names across the tile',
      (tester) async {
    final before = List<SampleProject>.of(activeProjects.value);
    activeProjects.value = [
      SampleProject(
        id: 'kamala',
        name: 'KAMALA',
        client: 'Kamal',
        clientPhone: '—',
        location: 'Wayanad',
        status: 'In progress',
        startedOn: '1 Dec 2026',
        agreement: '₹ 0',
        received: '₹ 0',
        paid: '₹ 0',
        balance: '₹ 0',
        notes: '',
        workItems: [
          ProjectWorkItem(
              name: 'Column footing', deadline: DateTime(2020, 1, 2)),
        ],
        entries: [],
        dues: [],
      ),
    ];
    addTearDown(() {
      activeProjects.value = before;
      tester.view.resetPhysicalSize();
    });
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: DashboardScreen())));
    await tester.pump();
    expect(find.text('Project snapshot'), findsOneWidget);
    expect(find.text('KAMALA'), findsOneWidget);
    expect(find.text('Footing'), findsOneWidget);
    expect(find.text('Not started'), findsNothing);
    expect(find.text('In progress'), findsNothing);
    expect(find.text('Completed'), findsNothing);
    expect(find.text('Column footing'), findsNothing);
  });

  testWidgets('home shows a visit alert when the next visit is due',
      (tester) async {
    final before = List<SampleProject>.of(activeProjects.value);
    activeProjects.value = [
      SampleProject(
        id: 'kamala',
        name: 'KAMALA',
        client: 'Kamal',
        clientPhone: '—',
        location: 'Wayanad',
        status: 'In progress',
        startedOn: '1 Dec 2026',
        agreement: '₹ 0',
        received: '₹ 0',
        paid: '₹ 0',
        balance: '₹ 0',
        notes: '',
        nextVisit: DateTime(2020, 1, 2),
        entries: [],
        dues: [],
      ),
    ];
    addTearDown(() {
      activeProjects.value = before;
      tester.view.resetPhysicalSize();
    });
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: DashboardScreen())));
    await tester.pump();
    expect(find.text('Visit alerts'), findsOneWidget);
    expect(find.text('Visit overdue · 2 Jan 2020'), findsWidgets);
    expect(find.text('Next visit'), findsOneWidget);
    expect(find.text('2 Jan 2020'), findsOneWidget);
  });

  testWidgets('signing in opens a visit soon popup', (tester) async {
    final before = List<SampleProject>.of(activeProjects.value);
    activeProjects.value = [
      SampleProject(
        id: 'kamala',
        name: 'KAMALA',
        client: 'Kamal',
        clientPhone: '—',
        location: 'Wayanad',
        status: 'In progress',
        startedOn: '1 Dec 2026',
        agreement: '₹ 0',
        received: '₹ 0',
        paid: '₹ 0',
        balance: '₹ 0',
        notes: '',
        nextVisit: DateTime(2020, 1, 2),
        entries: [],
        dues: [],
      ),
    ];
    addTearDown(() {
      activeProjects.value = before;
      tester.view.resetPhysicalSize();
    });
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const MaterialApp(home: MainShell()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Visit soon'), findsOneWidget);
    expect(find.text('Visit overdue · 2 Jan 2020'), findsWidgets);
    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets('cashbook tab label stays on one line on a phone',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: MainShell()));
    await tester.pump();
    expect(find.text('Cashbook'), findsOneWidget);
    expect(tester.getSize(find.text('Cashbook')).height, lessThan(16));
  });

  testWidgets(
      'ticking every work item saves completion and marks the project Completed',
      (tester) async {
    final before = List<SampleProject>.of(activeProjects.value);
    activeProjects.value = [
      SampleProject(
        id: 'kamala',
        name: 'KAMALA',
        client: 'Kamal',
        clientPhone: '—',
        location: 'Wayanad',
        status: 'In progress',
        startedOn: '1 Dec 2026',
        agreement: '₹ 0',
        received: '₹ 0',
        paid: '₹ 0',
        balance: '₹ 0',
        notes: '',
        workItems: const [
          ProjectWorkItem(name: 'Column footing'),
          ProjectWorkItem(name: 'Pillar works'),
        ],
        entries: [],
        dues: [],
      ),
    ];
    addTearDown(() => activeProjects.value = before);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<List<SampleProject>>(
            valueListenable: activeProjects,
            builder: (context, projects, _) =>
                ProjectWorkItemsCard(project: projects.first),
          ),
        ),
      ),
    );
    final boxes = find.byType(Checkbox);
    await tester.tap(boxes.at(0));
    await tester.pump();
    expect(activeProjects.value.first.workItems.first.completed, isTrue);
    expect(activeProjects.value.first.status, 'In progress');
    await tester.tap(boxes.at(1));
    await tester.pump();
    expect(activeProjects.value.first.workItems.every((item) => item.completed),
        isTrue);
    expect(activeProjects.value.first.status, 'Completed');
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
    expect(find.text('Vendor'), findsOneWidget);
  });

  testWidgets('a new material cashbook entry asks for the vendor',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AddEntrySheet()),
      ),
    );
    expect(find.text('New cashbook entry'), findsOneWidget);
    expect(find.text('Vendor'), findsOneWidget);
  });

  test('paid material cashbook entries keep the vendor name', () {
    expect(cashbookNeedsVendor(received: false, category: 'Material'), isTrue);
    expect(cashbookNeedsVendor(received: false, category: 'Labour'), isFalse);
    expect(cashbookNeedsVendor(received: true, category: 'Advance'), isFalse);
    final entries = [
      CashbookEntry(
        id: '1',
        type: 'paid',
        amount: 20000,
        projectId: 'a',
        projectName: 'KAMALA',
        category: 'Material',
        paymentMode: 'Cash',
        description: 'Cement',
        createdBy: 'u',
        createdByName: 'Admin',
        vendorName: 'Tp Agencies',
      ),
      CashbookEntry(
        id: '2',
        type: 'paid',
        amount: 3000,
        projectId: 'a',
        projectName: 'KAMALA',
        category: 'Material',
        paymentMode: 'Cash',
        description: 'Rod',
        createdBy: 'u',
        createdByName: 'Admin',
        vendorName: 'tp agencies',
      ),
    ];
    expect(knownCashbookVendorNames(entries), ['Tp Agencies']);
    expect(
        CashbookEntry.fromMap('1', {'vendorName': ' Tp Agencies '}).vendorName,
        'Tp Agencies');
  });

  testWidgets('a customer sees work status, documents, and photos only',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerProjectScreen(
            project: SampleProject(
              id: '12DEC-A4',
              name: 'KAMALA',
              client: 'Kamal',
              clientPhone: '—',
              location: 'Wayanad',
              status: 'In progress',
              startedOn: '1 Dec 2026',
              agreement: '₹ 45,000',
              received: '₹ 0',
              paid: '₹ 0',
              balance: '₹ 0',
              notes: '',
              workItems: const [ProjectWorkItem(name: 'Column footing')],
              entries: [],
              dues: [],
            ),
          ),
        ),
      ),
    );
    expect(find.text('KAMALA'), findsOneWidget);
    expect(find.text('Work status'), findsOneWidget);
    expect(find.text('Footing'), findsOneWidget);
    expect(find.text('Documents'), findsOneWidget);
    expect(find.text('Site photos'), findsOneWidget);
    expect(find.text('Add image'), findsOneWidget);
    expect(find.text('Agreement value'), findsNothing);
    expect(find.text('Cashbook'), findsNothing);
  });

  testWidgets('builders and customers open the same file view', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FileViewScreen(
          initialIndex: 1,
          files: [
            ViewableFile(
                title: 'Site photo',
                url: 'https://example.com/photo.jpg',
                contentType: 'image/jpeg'),
            ViewableFile(
                title: 'Floor plan',
                url: 'https://example.com/plan.pdf',
                contentType: 'application/pdf',
                subtitle: 'Plan'),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Floor plan'), findsWidgets);
    expect(find.text('Open file'), findsOneWidget);
  });
}
