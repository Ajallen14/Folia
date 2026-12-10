import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/theme/category_style.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../../core/widgets/gradient_button.dart';

class BudgetSection extends StatefulWidget {
  /// Current-calendar-month spend per category
  final Map<String, double> monthlyCategoryTotals;

  const BudgetSection({super.key, required this.monthlyCategoryTotals});

  @override
  State<BudgetSection> createState() => _BudgetSectionState();
}

class _BudgetSectionState extends State<BudgetSection> {
  List<Map<String, dynamic>> _budgets = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBudgets();
  }

  Future<void> _loadBudgets() async {
    final budgets = await DatabaseHelper.instance.getBudgets();
    if (!mounted) return;
    setState(() {
      _budgets = budgets;
      _isLoading = false;
    });
  }

  void _reloadBudgets() {
    if (!mounted) return;
    _loadBudgets();
  }

  void _showAddBudgetDialog({
    String? initialCategory,
    double? initialLimit,
    Set<String> existingCategories = const {},
  }) {
    final availableCategories = initialCategory != null
        ? [initialCategory]
        : CategoryStyle.categories
              .where((c) => !existingCategories.contains(c))
              .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _BudgetSheet(
        initialCategory: initialCategory,
        initialLimit: initialLimit,
        availableCategories: availableCategories,
        onSave: (category, limit) async {
          await DatabaseHelper.instance.setBudget(category, limit);
        },
      ),
    ).whenComplete(_reloadBudgets);
  }

  Future<void> _deleteBudget(String category, double limit) async {
    setState(() {
      _budgets = _budgets.where((b) => b['category_name'] != category).toList();
    });
    await DatabaseHelper.instance.deleteBudget(category);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$category budget deleted',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: const Color(0xFF2C2C2E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.only(bottom: 30, left: 20, right: 20),
        action: SnackBarAction(
          label: 'Undo',
          textColor: const Color(0xFFE0F7FA),
          onPressed: () async {
            setState(() {
              _budgets = [
                ..._budgets,
                {'category_name': category, 'monthly_limit': limit},
              ];
            });
            await DatabaseHelper.instance.setBudget(category, limit);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 72,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Color(0xFFE0F7FA),
            ),
          ),
        ),
      );
    }
    if (_budgets.isEmpty) {
      return GlassContainer(
        padding: const EdgeInsets.all(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _showAddBudgetDialog(),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F7FA).withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.track_changes,
                  color: Color(0xFFE0F7FA),
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Set a Budget',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Track your monthly limits',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.add_circle, color: Color(0xFFE0F7FA), size: 32),
            ],
          ),
        ),
      );
    }

    final budgets = _budgets;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monthly Budgets',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Current month spend',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(
                Icons.add_circle_outline,
                color: Color(0xFFE0F7FA),
              ),
              onPressed: () => _showAddBudgetDialog(
                existingCategories: budgets
                    .map((b) => b['category_name'] as String)
                    .toSet(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...budgets.map((budget) {
          final category = budget['category_name'];
          final limit = (budget['monthly_limit'] as num).toDouble();
          final spent = widget.monthlyCategoryTotals[category] ?? 0.0;
          final percent = limit > 0 ? (spent / limit) : 0.0;
          final clampedPercent = percent.clamp(0.0, 1.0);

          // DYNAMIC COLOR LOGIC
          Color dynamicColor;
          if (percent >= 1.0) {
            dynamicColor = Colors.redAccent;
          } else if (percent >= 0.75) {
            dynamicColor = Colors.orangeAccent;
          } else {
            dynamicColor = CategoryStyle.of(category).color;
          }

          final money = NumberFormat.currency(symbol: '₹', decimalDigits: 0);
          final remaining = limit - spent;
          final percentLabel = '${(percent * 100).round()}%';
          final statusText = remaining >= 0
              ? '${money.format(remaining)} left'
              : '${money.format(-remaining)} over';
          final statusColor = percent >= 1.0
              ? Colors.redAccent
              : percent >= 0.75
              ? Colors.orangeAccent
              : Colors.white54;

          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: CategoryStyle.of(
                          category,
                        ).color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        CategoryStyle.of(category).icon,
                        color: CategoryStyle.of(category).color,
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        category,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '${money.format(spent)} / ${money.format(limit)}',
                      style: TextStyle(
                        color: percent >= 1.0
                            ? Colors.redAccent
                            : Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_vert,
                        color: Colors.white54,
                        size: 20,
                      ),
                      padding: EdgeInsets.zero,
                      color: const Color(0xFF2C2C2E),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      onSelected: (value) {
                        if (value == 'edit') {
                          _showAddBudgetDialog(
                            initialCategory: category,
                            initialLimit: limit,
                          );
                        } else if (value == 'delete') {
                          _deleteBudget(category, limit);
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text(
                            'Edit Limit',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete Budget',
                            style: TextStyle(color: Colors.redAccent),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 41),
                  child: Semantics(
                    label: '$category budget: $percentLabel used, $statusText',
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return Stack(
                          children: [
                            Container(
                              height: 8,
                              width: constraints.maxWidth,
                              decoration: BoxDecoration(
                                color: Colors.white12,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 800),
                              curve: Curves.easeOutCubic,
                              height: 8,
                              width: constraints.maxWidth * clampedPercent,
                              decoration: BoxDecoration(
                                color: dynamicColor,
                                borderRadius: BorderRadius.circular(4),
                                boxShadow: [
                                  BoxShadow(
                                    color: dynamicColor.withValues(alpha: 0.4),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 41),
                  child: Row(
                    children: [
                      Text(
                        percentLabel,
                        style: TextStyle(
                          color: dynamicColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        statusText,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _BudgetSheet extends StatefulWidget {
  final String? initialCategory;
  final double? initialLimit;
  final List<String> availableCategories;
  final Future<void> Function(String category, double limit) onSave;

  const _BudgetSheet({
    required this.initialCategory,
    required this.initialLimit,
    required this.availableCategories,
    required this.onSave,
  });

  @override
  State<_BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends State<_BudgetSheet> {
  late final TextEditingController limitController;
  late String selectedCategory;
  String? limitError;

  @override
  void initState() {
    super.initState();
    selectedCategory =
        widget.initialCategory ??
        (widget.availableCategories.isNotEmpty
            ? widget.availableCategories.first
            : 'Groceries');
    limitController = TextEditingController(
      text: widget.initialLimit != null
          ? widget.initialLimit!.toInt().toString()
          : '',
    );
  }

  @override
  void dispose() {
    limitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        top: 24,
        left: 24,
        right: 24,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E1E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            widget.initialCategory == null
                ? 'Set Monthly Budget'
                : 'Edit Budget',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),

          if (widget.availableCategories.isEmpty)
            const Text(
              'All categories already have a budget. '
              'Edit one from the list instead.',
              style: TextStyle(color: Colors.white54, fontSize: 14),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: selectedCategory,
                  dropdownColor: const Color(0xFF2C2C2E),
                  isExpanded: true,
                  icon: const Icon(
                    Icons.arrow_drop_down,
                    color: Colors.white54,
                  ),
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  onChanged: widget.initialCategory != null
                      ? null
                      : (val) {
                          if (val != null) {
                            setState(() => selectedCategory = val);
                          }
                        },
                  items: widget.availableCategories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                ),
              ),
            ),
          const SizedBox(height: 16),

          TextField(
            controller: limitController,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Enter monthly limit (₹)',
              hintStyle: const TextStyle(color: Colors.white38),
              errorText: limitError,
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 24),

          GradientButton(
            text: 'Save Budget',
            isLoading: false,
            onPressed: widget.availableCategories.isEmpty
                ? null
                : () async {
                    final limit = double.tryParse(limitController.text.trim());
                    if (limit == null || limit <= 0) {
                      setState(
                        () => limitError = 'Enter a monthly limit above ₹0',
                      );
                      return;
                    }
                    final navigator = Navigator.of(context);
                    await widget.onSave(selectedCategory, limit);
                    if (!mounted) return;
                    navigator.pop();
                  },
          ),
        ],
      ),
    );
  }
}
