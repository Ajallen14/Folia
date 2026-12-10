import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';
import 'package:intl/intl.dart';
import '../../../core/database/database_helper.dart';
import '../../dashboard/providers/receipt_provider.dart';
import '../../../core/widgets/glass_container.dart';
import 'widgets/category_picker.dart';
import 'widgets/line_item_editor.dart';
import '../../../core/theme/category_style.dart';
import '../../../core/widgets/glass_text_field.dart';
import '../../../core/widgets/gradient_button.dart';

class ReceiptPreviewScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> initialData;
  final String imagePath;
  final bool isEditing;

  const ReceiptPreviewScreen({
    super.key,
    required this.initialData,
    required this.imagePath,
    this.isEditing = false,
  });

  @override
  ConsumerState<ReceiptPreviewScreen> createState() =>
      _ReceiptPreviewScreenState();
}

class _ReceiptPreviewScreenState extends ConsumerState<ReceiptPreviewScreen> {
  late TextEditingController _merchantController;
  late TextEditingController _totalController;

  DateTime _selectedDate = DateTime.now();

  final List<LineItemEditController> _editableItems = [];
  bool _isSaving = false;
  String _selectedCategory = 'Other';

  @override
  void initState() {
    super.initState();
    _merchantController = TextEditingController(
      text: widget.initialData['merchant_name']?.toString(),
    );
    _totalController = TextEditingController(
      text: widget.initialData['total_amount']?.toString(),
    );

    final dateStr =
        widget.initialData['date'] ??
        widget.initialData['purchase_date']?.toString();
    if (dateStr != null) {
      try {
        // 1. Try standard YYYY-MM-DD
        DateTime? parsedDate = DateTime.tryParse(dateStr.replaceAll('/', '-'));

        // 2. If it fails, fallback to DD-MM-YYYY (For older saved receipts)
        if (parsedDate == null) {
          final parts = dateStr.split(RegExp(r'[-/]'));
          if (parts.length == 3) {
            parsedDate = DateTime.tryParse(
              '${parts[2]}-${parts[1]}-${parts[0]}',
            );
          }
        }

        if (parsedDate != null) _selectedDate = parsedDate;
      } catch (e) {
        debugPrint("Date parsing failed: $e");
      }
    }

    if (widget.initialData['receipt_category'] != null &&
        CategoryStyle.categories.contains(
          widget.initialData['receipt_category'],
        )) {
      _selectedCategory = widget.initialData['receipt_category'];
    } else if (widget.initialData['category_name'] != null &&
        CategoryStyle.categories.contains(
          widget.initialData['category_name'],
        )) {
      _selectedCategory = widget.initialData['category_name'];
    }

    if (widget.initialData['items'] != null) {
      for (var item in widget.initialData['items']) {
        _editableItems.add(
          LineItemEditController(
            name: (item['item_name'] ?? item['name'])?.toString() ?? '',
            quantity: (item['quantity'] as num?)?.toInt() ?? 1,
            price: (item['price'] ?? 0.0).toString(),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _totalController.dispose();
    for (final item in _editableItems) {
      item.dispose();
    }
    super.dispose();
  }

  void _addNewItem() {
    setState(() {
      _editableItems.add(LineItemEditController());
    });
  }

  void _removeItem(int index) {
    setState(() {
      final item = _editableItems.removeAt(index);
      item.dispose();
    });
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFFF8BBD0),
            onPrimary: Colors.black,
            surface: Color(0xFF2C2C2E),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickCategory() async {
    final selected = await showCategoryPickerSheet(context, _selectedCategory);
    if (selected != null && mounted) {
      setState(() => _selectedCategory = selected);
    }
  }

  Future<void> _saveCorrectedData() async {
    setState(() => _isSaving = true);
    List<Map<String, dynamic>> finalItems = _editableItems
        .map((item) => item.toMap())
        .toList();

    Map<String, dynamic> finalData = {
      'merchant_name': _merchantController.text.trim(),
      'date': DateFormat('yyyy-MM-dd').format(_selectedDate),
      'total_amount': double.tryParse(_totalController.text) ?? 0.0,
      'receipt_category': _selectedCategory,
      'items': finalItems,
    };

    try {
      if (widget.isEditing && widget.initialData.containsKey('id')) {
        await DatabaseHelper.instance.updateReceipt(
          widget.initialData['id'].toString(),
          finalData,
        );
      } else {
        await DatabaseHelper.instance.saveReceiptFromGemini(
          finalData,
          widget.imagePath,
        );
      }

      await ref.read(dashboardProvider.notifier).refreshData();

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          barrierColor: Colors.black87,
          builder: (context) => Center(
            child: Lottie.asset(
              'assets/animations/Save_animation.json',
              repeat: false,
              width: 250,
              height: 250,
              fit: BoxFit.contain,
            ),
          ),
        );
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) {
          Navigator.of(context).pop();
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentCategoryStyle = CategoryStyle.of(_selectedCategory);

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.isEditing ? 'Edit Receipt' : 'Review Receipt',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(
              Icons.add_circle_outline,
              color: Color(0xFFE0F7FA),
            ),
            onPressed: _addNewItem,
            tooltip: 'Add missing item',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GlassContainer(
                      child: Column(
                        children: [
                          GlassTextField(
                            controller: _merchantController,
                            hint: 'Merchant Name',
                            icon: Icons.storefront_outlined,
                          ),
                          const Divider(color: Colors.white12, height: 1),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => _selectDate(context),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 15,
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.calendar_today_outlined,
                                          color: Colors.white54,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Text(
                                            DateFormat(
                                              'dd-MM-yyyy',
                                            ).format(_selectedDate),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 50,
                                color: Colors.white12,
                              ),
                              Expanded(
                                child: GlassTextField(
                                  controller: _totalController,
                                  hint: 'Total (₹)',
                                  icon: Icons.currency_rupee_outlined,
                                  isNumber: true,
                                ),
                              ),
                            ],
                          ),
                          const Divider(color: Colors.white12, height: 1),
                          InkWell(
                            onTap: _pickCategory,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: currentCategoryStyle.color
                                          .withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(
                                      currentCategoryStyle.icon,
                                      color: currentCategoryStyle.color,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Text(
                                      _selectedCategory,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_forward_ios,
                                    color: Colors.white24,
                                    size: 16,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    const Text(
                      'Line Items',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    ..._editableItems.asMap().entries.map((entry) {
                      int index = entry.key;
                      var item = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: LineItemEditorCard(
                          item: item,
                          nameIcon: Icons.fastfood_outlined,
                          onRemove: () => _removeItem(index),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(24),
              child: GradientButton(
                text: widget.isEditing ? 'Save Changes' : 'Confirm & Save',
                isLoading: _isSaving,
                onPressed: _saveCorrectedData,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
