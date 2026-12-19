import 'package:builza/core/utils/money.dart';
import 'package:builza/core/utils/validators.dart';
import 'package:builza/core/widgets/company_logo.dart';
import 'package:builza/data/models/cashbook_entry.dart';
import 'package:builza/features/reports/report_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rejects weak company and auth fields', () {
    expect(validateCompanyName(''), isNotNull);
    expect(validateCompanyName('DRUVA'), isNull);
    expect(validateEmail('not-an-email'), isNotNull);
    expect(validateEmail('a@b.c'), isNotNull);
    expect(validateEmail('name@gmail'), isNotNull);
    expect(validateEmail('name..user@gmail.com'), isNotNull);
    expect(validateEmail('admin@druva.test'), isNull);
    expect(validateEmail('yourname@example.com'), isNull);
    expect(validateOptionalEmail(''), isNull);
    expect(validatePassword('secret'), isNotNull);
    expect(validatePassword('secret12'), isNull);
    expect(validateConfirmPassword('secret12', 'secret12'), isNull);
    expect(validateInviteCode('ABCD-2345'), isNull);
  });

  test('company initials fall back until a logo is provided', () {
    expect(companyInitials(''), 'CO');
    expect(companyInitials('DRUVA'), 'DR');
    expect(companyInitials('Phino Interiors'), 'PI');
  });

  test('parses and formats rupee amounts', () {
    expect(parseRupees('2500'), 2500);
    expect(parseRupees('2,500'), 2500);
    expect(parseRupees(''), isNull);
    expect(formatSignedInr(2500, paid: true), contains('2,500'));
  });

  test('a material bill is optional and only counts when the file is stored', () {
    final withoutBill = CashbookEntry.fromMap('entry-1', {
      'category': 'Material',
      'description': 'Cement',
    });
    final withBill = CashbookEntry.fromMap('entry-2', {
      'category': 'Material',
      'billFileName': 'cement-bill.pdf',
      'billContentType': 'application/pdf',
      'billSizeBytes': 2400,
      'billPartCount': 1,
    });
    expect(withoutBill.hasBill, isFalse);
    expect(withBill.hasBill, isTrue);
    expect(withBill.billFileName, 'cement-bill.pdf');
  });

  test('report totals split received and paid', () {
    final entries = [
      CashbookEntry(
        id: '1',
        type: 'received',
        amount: 10000,
        projectId: 'a',
        projectName: 'A',
        category: 'Advance',
        paymentMode: 'Cash',
        description: 'Advance',
        createdBy: 'u',
        createdByName: 'Admin',
        createdAt: DateTime(2026, 11, 1),
      ),
      CashbookEntry(
        id: '2',
        type: 'paid',
        amount: 2500,
        projectId: 'a',
        projectName: 'A',
        category: 'Material',
        paymentMode: 'UPI',
        description: 'Cement',
        createdBy: 'u',
        createdByName: 'Admin',
        createdAt: DateTime(2026, 11, 2),
      ),
    ];
    final split = totalsOf(entries);
    expect(split.received, 10000);
    expect(split.paid, 2500);
    expect(split.balance, 7500);
    expect(paidByCategory(entries)['Material'], 2500);
  });

  test('labourer report groups labour names and skips other categories', () {
    final entries = [
      CashbookEntry(
        id: '1',
        type: 'paid',
        amount: 800,
        projectId: 'a',
        projectName: 'Villa',
        category: 'Labour',
        paymentMode: 'Cash',
        description: 'Wages',
        createdBy: 'u',
        createdByName: 'Admin',
        labourerName: 'Raju',
        createdAt: DateTime(2026, 12, 2),
      ),
      CashbookEntry(
        id: '2',
        type: 'paid',
        amount: 500,
        projectId: 'a',
        projectName: 'Villa',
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
        amount: 400,
        projectId: 'b',
        projectName: 'Shop',
        category: 'Labour',
        paymentMode: 'Cash',
        description: 'Wages',
        createdBy: 'u',
        createdByName: 'Admin',
        labourerName: 'raju',
        createdAt: DateTime(2026, 12, 3),
      ),
      CashbookEntry(
        id: '4',
        type: 'paid',
        amount: 2000,
        projectId: 'a',
        projectName: 'Villa',
        category: 'Labour',
        paymentMode: 'UPI',
        description: 'Mason',
        createdBy: 'u',
        createdByName: 'Admin',
        labourerName: 'Suresh',
      ),
      CashbookEntry(
        id: '5',
        type: 'paid',
        amount: 100,
        projectId: 'a',
        projectName: 'Villa',
        category: 'Labour',
        paymentMode: 'Cash',
        description: 'Old entry',
        createdBy: 'u',
        createdByName: 'Admin',
      ),
      CashbookEntry(
        id: '6',
        type: 'received',
        amount: 5000,
        projectId: 'a',
        projectName: 'Villa',
        category: 'Labour',
        paymentMode: 'Cash',
        description: 'Coolie',
        createdBy: 'u',
        createdByName: 'Admin',
      ),
    ];

    final rows = totalsByLabourer(entries);
    expect(rows.map((row) => row.name), ['Suresh', 'Raju', 'No name']);
    expect(rows.fold<int>(0, (sum, row) => sum + row.split.paid), 3300);
    expect(rows.fold<int>(0, (sum, row) => sum + row.split.received), 0);
    expect(rows[1].split.paid, 1200);
    expect(rows[1].entries.map((entry) => entry.id), ['3', '1']);
    expect(rows.every((row) => row.entries.every((entry) => entry.category == 'Labour')), isTrue);
  });
}
