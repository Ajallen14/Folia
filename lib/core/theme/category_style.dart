import 'package:flutter/material.dart';

/// Single source of truth for category colour/icon pairing.
/// Previously copy-pasted in home_screen, receipt_list_item,
/// budget_section, manual_entry_screen and receipt_preview_screen.
class CategoryStyle {
  CategoryStyle._();

  static const Map<String, ({IconData icon, Color color})> _styles = {
    'Groceries': (
      icon: Icons.local_grocery_store_outlined,
      color: Color(0xFFE1BEE7),
    ),
    'Food & Dining': (
      icon: Icons.restaurant_outlined,
      color: Color(0xFFB2DFDB),
    ),
    'Travel & Transport': (
      icon: Icons.directions_car_outlined,
      color: Color(0xFFFFCCBC),
    ),
    'Shopping & Retail': (
      icon: Icons.shopping_bag_outlined,
      color: Color(0xFFF8BBD0),
    ),
    'Electronics': (
      icon: Icons.devices_other_outlined,
      color: Color(0xFFFFF9C4),
    ),
    'Health & Pharmacy': (
      icon: Icons.medical_services_outlined,
      color: Color(0xFFC8E6C9),
    ),
    'Home & Maintenance': (
      icon: Icons.home_repair_service_outlined,
      color: Color(0xFFD7CCC8),
    ),
    'Entertainment': (
      icon: Icons.sports_esports_outlined,
      color: Color(0xFFBBDEFB),
    ),
    'Utility Bills': (icon: Icons.bolt_outlined, color: Color(0xFFB3E5FC)),
    'Other': (icon: Icons.receipt_long_outlined, color: Color(0xFFCFD8DC)),
  };

  /// All seeded categories, in picker order.
  static List<String> get categories => _styles.keys.toList();

  static ({IconData icon, Color color}) of(String category) =>
      _styles[category] ?? _styles['Other']!;

  /// Legacy map shape for callers that still index ['icon'] / ['color'].
  static Map<String, dynamic> stylingFor(String category) {
    final style = of(category);
    return {'icon': style.icon, 'color': style.color};
  }
}
