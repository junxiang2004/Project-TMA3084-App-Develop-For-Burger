import 'package:flutter_test/flutter_test.dart';
import 'package:holly_biz/models/home_overview.dart';

void main() {
  group('Sales - Best seller', () {
    const eventId = 'event-001';
    late List<Map<String, dynamic>> receipts;

    setUp(() {
      // Prepare two active receipts for the same event.
      receipts = [
        {
          'eventId': eventId,
          'status': 'active',
          'items': [
            {
              'productId': 'burger',
              'productNameSnapshot': 'Burger',
              'quantity': 2,
            },
            {
              'productId': 'fries',
              'productNameSnapshot': 'Fries',
              'quantity': 4,
            },
          ],
        },
        {
          'eventId': eventId,
          'status': 'active',
          'items': [
            {
              'productId': 'burger',
              'productNameSnapshot': 'Burger',
              'quantity': 3,
            },
          ],
        },
      ];
    });

    // TC55
    test('TC-55: Check best seller calculation (valid)', () {
      expect(getBestSeller(receipts, eventId), 'Burger · 5 sold');
    });

    // TC56
    test('TC-56: Check best seller with no sales (boundary)', () {
      receipts.clear();
      expect(getBestSeller(receipts, eventId), 'No sales yet');
    });

    // TC57
    test('TC-57: Check best seller when quantities are equal (boundary)', () {
      receipts[0]['items'][1]['quantity'] = 5;

      final result = getBestSeller(receipts, eventId);
      expect(result, contains('Burger · 5 sold'));
      expect(result, contains('Fries · 5 sold'));
    });

    // TC58
    test('TC-58: Exclude voided sales and other events', () {
      // This event has 2 burgers and 3 fries in active sales.
      receipts[0]['items'][1]['quantity'] = 3;
      receipts[1]['status'] = 'voided';
      receipts[1]['items'][0]['quantity'] = 10;

      receipts.add({
        'eventId': 'event-002',
        'status': 'active',
        'items': [
          {
            'productId': 'burger',
            'productNameSnapshot': 'Burger',
            'quantity': 20,
          },
        ],
      });
      expect(getBestSeller(receipts, eventId), 'Fries · 3 sold');
    });
  });
}
