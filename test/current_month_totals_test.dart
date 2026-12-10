import 'package:flutter_test/flutter_test.dart';
import 'package:wallet_pulse/features/dashboard/providers/receipt_provider.dart';

void main() {
  // Fixed "now" so the month boundary is deterministic.
  final now = DateTime(2026, 12, 10);

  Map<String, dynamic> receipt(String date, String? category, double amount) =>
      {
        'purchase_date': date,
        'category_name': category,
        'total_amount': amount,
      };

  test('only current-month receipts count, summed per category', () {
    final totals = computeCurrentMonthCategoryTotals([
      receipt('2026-12-01', 'Groceries', 100.0),
      receipt('2026-12-09', 'Groceries', 50.0),
      receipt('2026-12-05', 'Food & Dining', 200.0),
      receipt('2026-11-30', 'Groceries', 999.0), // last month: excluded
      receipt('2026-01-15', 'Food & Dining', 888.0), // earlier: excluded
      receipt('2025-12-10', 'Groceries', 777.0), // same month, prior year
    ], now);

    expect(totals, {'Groceries': 150.0, 'Food & Dining': 200.0});
  });

  test('missing category falls back to Other', () {
    final totals = computeCurrentMonthCategoryTotals([
      receipt('2026-12-02', null, 42.0),
    ], now);
    expect(totals, {'Other': 42.0});
  });

  test('empty input yields empty totals', () {
    expect(computeCurrentMonthCategoryTotals([], now), isEmpty);
  });
}
