import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_pulse/core/theme/category_style.dart';

void main() {
  test('known category returns its pastel colour and icon', () {
    final style = CategoryStyle.of('Groceries');
    expect(style.color, const Color(0xFFE1BEE7));
    expect(style.icon, Icons.local_grocery_store_outlined);
  });

  test('unknown category falls back to Other', () {
    final style = CategoryStyle.of('Nope');
    expect(style.color, CategoryStyle.of('Other').color);
    expect(style.icon, CategoryStyle.of('Other').icon);
  });

  test('every seeded category resolves', () {
    for (final name in [
      'Groceries',
      'Food & Dining',
      'Travel & Transport',
      'Shopping & Retail',
      'Electronics',
      'Health & Pharmacy',
      'Home & Maintenance',
      'Entertainment',
      'Utility Bills',
      'Other',
    ]) {
      expect(CategoryStyle.of(name).color, isA<Color>(), reason: name);
    }
  });
}
