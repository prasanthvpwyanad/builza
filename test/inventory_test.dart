import 'package:builza/data/models/material_stock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('material stock ids ignore case and extra spaces', () {
    expect(stockDocId('p1', 'Cement', 'Bag'), stockDocId('p1', ' cement ', 'bag'));
    expect(materialKey('  River   Sand '), 'river sand');
  });

  test('quantity parsing and display', () {
    expect(parseQuantity('12.5'), 12.5);
    expect(parseQuantity('0'), isNull);
    expect(formatQuantity(20), '20');
    expect(formatQuantity(2.5), '2.5');
  });

  test('purchase keeps vendor details and reuses a saved vendor name', () {
    final move = MaterialMove.fromMap('m1', {
      'type': 'purchase',
      'materialName': 'Cement',
      'unit': 'Bag',
      'quantity': 10,
      'projectId': 'p1',
      'projectName': 'KAMALA',
      'vendorName': 'City Traders',
      'vendorPhone': '9876543210',
      'vendorPlace': 'Sulthan Bathery',
    });
    expect(move.vendorName, 'City Traders');
    expect(move.vendorPhone, '9876543210');
    expect(move.vendorPlace, 'Sulthan Bathery');
    final vendors = knownVendors([move]);
    expect(vendors, hasLength(1));
    expect(matchVendorName(' city traders ', vendors), 'City Traders');
  });

  test('daily work keeps permanent and temporary labours', () {
    final work = DailyWork.fromMap('w1', {
      'projectId': 'p1',
      'projectName': 'KAMALA',
      'workNote': 'Wall work',
      'materials': [
        {'materialName': 'Cement', 'unit': 'Bag', 'quantity': 10},
      ],
      'labours': [
        {'name': 'Ravi', 'kind': 'permanent', 'labourId': 'l1', 'mobile': '9876543210'},
        {'name': 'Suresh', 'kind': 'temporary', 'mobile': '9123456780'},
      ],
    });
    expect(work.labours, hasLength(2));
    expect(work.labours.first.isPermanent, isTrue);
    expect(work.labours.last.isPermanent, isFalse);
    expect(work.labours.last.name, 'Suresh');
  });
}
