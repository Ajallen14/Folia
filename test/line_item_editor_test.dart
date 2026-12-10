import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_pulse/features/scanner/presentation/widgets/line_item_editor.dart';

void main() {
  test('priceValue parses the line price, 0 when blank or invalid', () {
    final item = LineItemEditController(price: '12.50');
    addTearDown(item.dispose);

    expect(item.priceValue, 12.50);
    item.priceController.text = '';
    expect(item.priceValue, 0);
    item.priceController.text = 'abc';
    expect(item.priceValue, 0);
  });

  test('onPriceChanged fires when the price text changes', () {
    var calls = 0;
    final item = LineItemEditController(onPriceChanged: () => calls++);
    addTearDown(item.dispose);

    item.priceController.text = '1';
    item.priceController.text = '15';
    expect(calls, 2);
  });

  test('sum of priceValues is the auto-summed bill total', () {
    final items = [
      LineItemEditController(name: 'Milk', quantity: 2, price: '60.00'),
      LineItemEditController(name: 'Bread', price: '40.50'),
      LineItemEditController(name: 'Unpriced'),
    ];
    for (final item in items) {
      addTearDown(item.dispose);
    }

    final sum = items.fold<double>(0, (total, item) => total + item.priceValue);
    expect(sum, 100.50);
    expect(items.first.toMap(category: 'Groceries')['category'], 'Groceries');
    expect(items.first.toMap(), isNot(contains('category')));
  });
}
