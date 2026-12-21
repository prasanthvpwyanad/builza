import 'package:builza/data/models/material_stock.dart';
import 'package:builza/features/inventory/inventory_screen.dart';
import 'package:builza/features/inventory/inventory_sheets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('stock screen shows purchase, daily work and transfer actions',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: InventoryScreen())));
    await tester.pump();
    expect(find.text('Material stock'), findsOneWidget);
    expect(find.text('Add purchase'), findsOneWidget);
    expect(find.text('Daily work'), findsWidgets);
    expect(find.text('Transfer'), findsOneWidget);
    expect(find.text('Sign in to keep material stock.'), findsOneWidget);
    expect(find.text('Purchases'), findsOneWidget);
    expect(find.text('No material purchases saved yet.'), findsOneWidget);
  });

  testWidgets('purchase sheet asks for vendor details', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showMaterialPurchaseSheet(context),
              child: const Text('Open purchase'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open purchase'));
    await tester.pumpAndSettle();
    expect(find.text('Add material purchase'), findsOneWidget);
    expect(find.text('Vendor name'), findsOneWidget);
    expect(find.text('Required for every purchase'), findsOneWidget);
    expect(find.text('Vendor phone (optional)'), findsOneWidget);
    expect(find.text('Vendor place (optional)'), findsOneWidget);
  });

  testWidgets('daily work sheet asks for permanent or temporary labours',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDailyWorkSheet(context),
              child: const Text('Open daily work'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open daily work'));
    await tester.pumpAndSettle();
    expect(find.text('Daily work'), findsWidgets);
    expect(find.text('Labours'), findsOneWidget);
    expect(find.text('Permanent labours'), findsOneWidget);
    expect(find.text('Temporary labours'), findsOneWidget);
    expect(find.text('Labour type'), findsNothing);
    expect(find.byTooltip('Add labour'), findsOneWidget);
    expect(find.text('Tap + to add a temporary labour.'), findsOneWidget);
    expect(find.text('Mobile number (optional)'), findsNothing);
    await tester.ensureVisible(find.byTooltip('Add labour'));
    await tester.tap(find.byTooltip('Add labour'));
    await tester.pump();
    expect(find.text('Temporary labour name'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Temporary labour name'), 'Tony');
    await tester.tap(find.byTooltip('Add this labour'));
    await tester.pump();
    expect(find.text('Tony'), findsOneWidget);
    expect(find.byTooltip('Remove labour'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove labour'));
    await tester.pump();
    expect(find.text('Tony'), findsNothing);
    expect(find.text('Tap + to add a temporary labour.'), findsOneWidget);
  });

  testWidgets('admin can open a saved purchase for editing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showMaterialPurchaseSheet(
                context,
                purchase: const MaterialMove(
                  id: 'p1',
                  type: 'purchase',
                  materialName: 'Cement',
                  unit: 'Bag',
                  quantity: 50,
                  projectId: 'kamala',
                  projectName: 'KAMALA',
                  amount: 20000,
                  vendorName: 'City Traders',
                ),
              ),
              child: const Text('Open purchase'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open purchase'));
    await tester.pumpAndSettle();
    expect(find.text('Edit purchase'), findsOneWidget);
    expect(find.text('Cement'), findsOneWidget);
    expect(find.text('City Traders'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('admin can open saved daily work and transfer for editing',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => showDailyWorkSheet(
                    context,
                    work: const DailyWork(
                      id: 'w1',
                      projectId: 'kamala',
                      projectName: 'KAMALA',
                      workNote: 'Wall work',
                      materials: [
                        DailyWorkMaterial(
                            materialName: 'Cement', unit: 'Bag', quantity: 10)
                      ],
                    ),
                  ),
                  child: const Text('Open work'),
                ),
                TextButton(
                  onPressed: () => showMaterialTransferSheet(
                    context,
                    transfer: const MaterialMove(
                      id: 't1',
                      type: 'transfer',
                      materialName: 'Cement',
                      unit: 'Bag',
                      quantity: 10,
                      projectId: 'kamala',
                      projectName: 'KAMALA',
                      fromProjectId: 'kamala',
                      fromProjectName: 'KAMALA',
                      toProjectId: 'neer',
                      toProjectName: 'NEERANHJANAM',
                    ),
                  ),
                  child: const Text('Open transfer'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open work'));
    await tester.pumpAndSettle();
    expect(find.text('Edit daily work'), findsOneWidget);
    expect(find.text('Wall work'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open transfer'));
    await tester.pumpAndSettle();
    expect(find.text('Edit transfer'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });
}
