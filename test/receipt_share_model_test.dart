import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_pulse/features/splits/presentation/receipt_share.dart';

void main() {
  Map<String, dynamic> split(
    String user,
    String item,
    double owed, {
    int quantity = 1,
    double price = 100,
  }) => {
    'user_name': user,
    'owed_amount': owed,
    'item_name': item,
    'quantity': quantity,
    'price': price,
    'line_item_id': 'item-1',
  };

  final receipt = {
    'merchant_name': 'Grand Fresh',
    'purchase_date': '2026-12-10',
    'total_amount': 350.0,
  };

  test('groups by user with totals, Me flag and display names', () {
    final data = buildReceiptShareData(
      receipt: receipt,
      splits: [
        split('Me', 'Milk', 120, quantity: 2, price: 120),
        split('Asha', 'Milk', 60, quantity: 2, price: 120),
        split('Me', 'Bread', 50),
        split('Asha', 'Eggs', 75, quantity: 4, price: 200),
      ],
    );

    expect(data.merchant, 'Grand Fresh');
    expect(data.subtitle, 'Bill Split Summary · 10 Dec 2026');
    expect(data.billTotal, 350.0);
    expect(data.friends.map((f) => f.name), ['Me', 'Asha']);

    final me = data.friends.first;
    expect(me.isMe, isTrue);
    expect(me.displayName, 'YOU (PAID)');
    expect(me.total, 170);

    final asha = data.friends[1];
    expect(asha.isMe, isFalse);
    expect(asha.displayName, 'ASHA');
    expect(asha.total, 135);
  });

  test('consumed qty: whole numbers prefix, fractions labelled shared', () {
    final data = buildReceiptShareData(
      receipt: receipt,
      splits: [
        // owed 120 of a 2x120 item -> consumed exactly 2
        split('Me', 'Milk', 120, quantity: 2, price: 120),
        // owed 60 of 2x120 -> consumed exactly 1
        split('Asha', 'Milk', 60, quantity: 2, price: 120),
        // owed 75 of 4x200 -> consumed 1.5 (shared remainder)
        split('Asha', 'Eggs', 75, quantity: 4, price: 200),
        // single-quantity item -> no prefix regardless of share
        split('Asha', 'Bread', 25),
      ],
    );

    final meDescs = data.friends[0].items.map((i) => i.desc).toList();
    final ashaDescs = data.friends[1].items.map((i) => i.desc).toList();

    expect(meDescs, ['2× Milk']);
    expect(ashaDescs, ['1× Milk', 'Eggs (1.5 shared)', 'Bread']);
  });

  test('missing bill total and bad date fall back gracefully', () {
    final data = buildReceiptShareData(
      receipt: {'merchant_name': 'Cafe', 'purchase_date': 'not-a-date'},
      splits: [split('Me', 'Tea', 10)],
    );

    expect(data.billTotal, isNull);
    expect(data.subtitle, 'Bill Split Summary');
  });

  test('needsPdf triggers on item count or people count, not pixel height', () {
    List<Map<String, dynamic>> rows(int people, int itemsEach) => [
      for (var p = 0; p < people; p++)
        for (var i = 0; i < itemsEach; i++) split('Person$p', 'Item$i', 10),
    ];

    ReceiptShareData dataFor(int people, int itemsEach) =>
        buildReceiptShareData(
          receipt: receipt,
          splits: rows(people, itemsEach),
        );

    expect(receiptShareNeedsPdf(dataFor(1, 3)), isFalse); // small bill
    expect(receiptShareNeedsPdf(dataFor(1, 20)), isFalse); // at item limit
    expect(receiptShareNeedsPdf(dataFor(1, 21)), isTrue); // items over
    expect(
      receiptShareNeedsPdf(dataFor(2, 1)),
      isFalse,
    ); // Me + 1 friend: still image
    expect(
      receiptShareNeedsPdf(dataFor(3, 1)),
      isTrue,
    ); // Me + 2 friends = 3 total: PDF
  });

  test('empty splits yields no friends', () {
    final data = buildReceiptShareData(receipt: receipt, splits: const []);
    expect(data.friends, isEmpty);
  });
}
