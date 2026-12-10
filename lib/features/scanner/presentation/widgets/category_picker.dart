import 'package:flutter/material.dart';
import '../../../../core/theme/category_style.dart';

/// Category selection bottom sheet shared by manual entry and receipt
/// preview (previously duplicated verbatim in both screens).
///
/// Returns the chosen category, or null if dismissed.
Future<String?> showCategoryPickerSheet(
  BuildContext context,
  String selectedCategory,
) {
  final categories = CategoryStyle.categories;
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: const Color(0xFF1E1E1E),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(20.0),
            child: Text(
              'Select Category',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              physics: const BouncingScrollPhysics(),
              itemCount: categories.length,
              itemBuilder: (context, index) {
                final category = categories[index];
                final style = CategoryStyle.of(category);
                return ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: style.color.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(style.icon, color: style.color, size: 18),
                  ),
                  title: Text(
                    category,
                    style: const TextStyle(color: Colors.white),
                  ),
                  trailing: selectedCategory == category
                      ? const Icon(
                          Icons.check_circle,
                          color: Colors.teal,
                          size: 20,
                        )
                      : const Icon(
                          Icons.arrow_forward_ios,
                          color: Colors.white24,
                          size: 16,
                        ),
                  onTap: () => Navigator.pop(context, category),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
