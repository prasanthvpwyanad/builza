import 'package:builza/data/models/app_user.dart';
import 'package:builza/data/models/site_cash.dart';
import 'package:builza/features/site_cash/site_cash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('supervisor site cash balance is cash given minus expenses and returns',
      () {
    const moves = [
      SiteCashMove(
        id: '1',
        type: 'give',
        amount: 10000,
        supervisorId: 's1',
        supervisorName: 'Ravi',
        createdBy: 'a1',
        createdByName: 'Admin',
      ),
      SiteCashMove(
        id: '2',
        type: 'expense',
        amount: 2500,
        supervisorId: 's1',
        supervisorName: 'Ravi',
        createdBy: 's1',
        createdByName: 'Ravi',
      ),
      SiteCashMove(
        id: '3',
        type: 'return',
        amount: 1500,
        supervisorId: 's1',
        supervisorName: 'Ravi',
        createdBy: 'a1',
        createdByName: 'Admin',
      ),
      SiteCashMove(
        id: '4',
        type: 'give',
        amount: 4000,
        supervisorId: 's2',
        supervisorName: 'Anil',
        createdBy: 'a1',
        createdByName: 'Admin',
      ),
    ];
    expect(siteCashBalanceFor(moves, 's1'), 6000);
    expect(siteCashBalanceFor(moves, 's2'), 4000);
    expect(
      totalSiteCash(const [
        SiteCashBalance(
            supervisorId: 's1', supervisorName: 'Ravi', balance: 6000),
        SiteCashBalance(
            supervisorId: 's2', supervisorName: 'Anil', balance: 4000),
      ]),
      10000,
    );
  });

  test('supervisor can record site expenses and admin can give site cash', () {
    AppUser user(String role) => AppUser(
          uid: 'u1',
          companyId: 'c1',
          email: 'a@b.c',
          displayName: 'Person',
          role: role,
          adminSlot: 0,
        );
    expect(UserPrivileges.label(UserPrivileges.supervisor), 'Supervisor');
    expect(user(UserPrivileges.admin).canManageSiteCash, isTrue);
    expect(user(UserPrivileges.accountsManager).canManageSiteCash, isTrue);
    expect(user(UserPrivileges.supervisor).canManageSiteCash, isFalse);
    expect(user(UserPrivileges.supervisor).canRecordSiteExpense, isTrue);
    expect(user(UserPrivileges.member).canRecordSiteExpense, isFalse);
  });

  testWidgets('site cash screen asks to sign in', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SiteCashScreen()));
    await tester.pump();
    expect(find.text('Site cash'), findsOneWidget);
    expect(find.text('Sign in to keep site cash.'), findsOneWidget);
  });
}
