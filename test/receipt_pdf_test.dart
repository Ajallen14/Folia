import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_pulse/features/splits/presentation/receipt_share.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('buildReceiptPdf generates valid PDF bytes', () async {
    final manyItems = [
      for (var i = 0; i < 30; i++)
        {
          'user_name': 'Asha',
          'owed_amount': 10.0,
          'item_name': 'Item $i',
          'quantity': 1,
          'price': 10.0,
          'line_item_id': 'item-$i',
        },
    ];
    final data = buildReceiptShareData(
      receipt: {
        'merchant_name': 'Grand Fresh Café',
        'purchase_date': '2026-12-10',
        'total_amount': 300.0,
      },
      splits: manyItems,
    );

    final bytes = await buildReceiptPdf(data);

    // %PDF magic header
    expect(bytes.sublist(0, 4), [0x25, 0x50, 0x44, 0x46]);
    expect(bytes.length, greaterThan(1000));
  });
}
