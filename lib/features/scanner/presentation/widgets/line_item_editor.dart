import 'package:flutter/material.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../../core/widgets/glass_text_field.dart';

/// Editable controllers for one receipt line item.
///
/// Replaces the untyped `Map<String, dynamic>` rows manual entry and
/// receipt preview used to pass around (`nameController`, `qtyController`,
/// `priceController` string keys).
class LineItemEditController {
  final TextEditingController nameController;
  final TextEditingController qtyController;
  final TextEditingController priceController;

  LineItemEditController({
    String name = '',
    int quantity = 1,
    String price = '',
    void Function()? onPriceChanged,
  }) : nameController = TextEditingController(text: name),
       qtyController = TextEditingController(text: quantity.toString()),
       priceController = TextEditingController(text: price) {
    // Manual entry uses this to auto-sum the bill total (see there).
    priceController.addListener(() => onPriceChanged?.call());
  }

  /// This line's total price (0 when blank/invalid). Prices are line
  /// totals in this app, so a bill total is the sum of these values.
  double get priceValue => double.tryParse(priceController.text) ?? 0;

  void dispose() {
    nameController.dispose();
    qtyController.dispose();
    priceController.dispose();
  }

  /// Row shape expected by DatabaseHelper save/update methods.
  /// Manual entry stamps the receipt-level category on every row;
  /// preview rows carry no category.
  Map<String, dynamic> toMap({String? category}) => {
    'item_name': nameController.text.trim(),
    'quantity': int.tryParse(qtyController.text) ?? 1,
    'price': double.tryParse(priceController.text) ?? 0.0,
    'category': ?category,
  };
}

/// Name / qty / price card for one line item, with remove button.
/// Shared by manual entry and receipt preview.
class LineItemEditorCard extends StatelessWidget {
  final LineItemEditController item;
  final VoidCallback onRemove;
  final IconData nameIcon;

  const LineItemEditorCard({
    super.key,
    required this.item,
    required this.onRemove,
    this.nameIcon = Icons.label,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: GlassTextField(
                  controller: item.nameController,
                  hint: 'Item Name',
                  icon: nameIcon,
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.remove_circle_outline,
                  color: Colors.redAccent,
                  size: 22,
                ),
                onPressed: onRemove,
              ),
            ],
          ),
          const Divider(color: Colors.white12, height: 1),
          Row(
            children: [
              Expanded(
                flex: 1,
                child: GlassTextField(
                  controller: item.qtyController,
                  hint: 'Qty',
                  isNumber: true,
                  isCenter: true,
                ),
              ),
              Container(width: 1, height: 50, color: Colors.white12),
              Expanded(
                flex: 2,
                child: GlassTextField(
                  controller: item.priceController,
                  hint: 'Total Price',
                  icon: Icons.currency_rupee_outlined,
                  isNumber: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
