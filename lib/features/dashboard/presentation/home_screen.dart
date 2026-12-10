import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../providers/receipt_provider.dart';
import 'widgets/budget_section.dart';
import 'widgets/receipt_list_item.dart';
import '../../scanner/presentation/receipt_preview_screen.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/theme/category_style.dart';
import '../../../../core/widgets/glass_container.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    final dashboardState = ref.watch(dashboardProvider);

    if (dashboardState.isLoading && dashboardState.allReceipts.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFE0F7FA)),
      );
    }

    String listTitle = 'Recent Receipts';
    if (dashboardState.currentFilter == ExpenseFilter.today) {
      listTitle = 'Receipts Today';
    }
    if (dashboardState.currentFilter == ExpenseFilter.lastMonth) {
      listTitle = 'Last Month\'s Receipts';
    }
    if (dashboardState.currentFilter == ExpenseFilter.allTime) {
      listTitle = 'All Receipts';
    }

    String emptyText = '';
    switch (dashboardState.currentFilter) {
      case ExpenseFilter.today:
        emptyText = 'No expenses logged today. Tap the scanner!';
        break;
      case ExpenseFilter.thisMonth:
        emptyText = 'No receipts this month. Tap the scanner!';
        break;
      case ExpenseFilter.lastMonth:
        emptyText = 'No receipts from last month.';
        break;
      case ExpenseFilter.allTime:
        emptyText = 'No receipts found. Tap the scanner!';
        break;
    }

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: RefreshIndicator(
          color: const Color(0xFFE0F7FA),
          backgroundColor: const Color(0xFF2C2C2E),
          onRefresh: () async {
            ref.read(dashboardProvider.notifier).refreshData();
            setState(() {});
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopBar(dashboardState, ref),
                const SizedBox(height: 24),

                _buildHeroTotal(dashboardState),
                const SizedBox(height: 16),

                _buildChartSection(dashboardState),
                const SizedBox(height: 32),

                BudgetSection(
                  monthlyCategoryTotals:
                      dashboardState.currentMonthCategoryTotals,
                ),
                const SizedBox(height: 40),

                Row(
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(
                        listTitle,
                        key: ValueKey(dashboardState.currentFilter),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${dashboardState.filteredReceipts.length}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.05),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: dashboardState.filteredReceipts.isEmpty
                      ? _buildEmptyState(emptyText)
                      : ListView.builder(
                          key: ValueKey('list_${dashboardState.currentFilter}'),
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: dashboardState.filteredReceipts.length,
                          itemBuilder: (context, index) {
                            final receipt =
                                dashboardState.filteredReceipts[index];
                            final rawDate = DateTime.parse(
                              receipt['purchase_date'],
                            );
                            final formattedDate = DateFormat(
                              'dd-MM-yyyy',
                            ).format(rawDate);
                            final formattedAmount = NumberFormat.currency(
                              symbol: '₹',
                              decimalDigits: 2,
                            ).format(receipt['total_amount']);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Dismissible(
                                key: Key(receipt['id'].toString()),
                                direction: DismissDirection.startToEnd,
                                background: Container(
                                  alignment: Alignment.centerLeft,
                                  padding: const EdgeInsets.only(left: 24),
                                  decoration: BoxDecoration(
                                    color: Colors.redAccent.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: Colors.redAccent.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.delete_sweep_rounded,
                                    color: Colors.redAccent,
                                    size: 30,
                                  ),
                                ),
                                onDismissed: (direction) async {
                                  final receiptId = receipt['id'].toString();

                                  // Remove from the list now; permanently
                                  // delete only if the snackbar closes
                                  // without Undo (preserves splits on undo).
                                  ref
                                      .read(dashboardProvider.notifier)
                                      .removeReceiptLocally(receiptId);

                                  // Clear any existing snackbars so they
                                  // don't queue up (the previous receipt's
                                  // pending delete runs when its bar closes).
                                  ScaffoldMessenger.of(
                                    context,
                                  ).clearSnackBars();

                                  final closedReason =
                                      await ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Row(
                                                children: [
                                                  const Icon(
                                                    Icons.delete_outline,
                                                    color: Colors.white,
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: Text(
                                                      '${receipt['merchant_name']} deleted',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 16,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              backgroundColor: Colors.redAccent
                                                  .withValues(alpha: 0.9),
                                              behavior:
                                                  SnackBarBehavior.floating,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              margin: const EdgeInsets.only(
                                                bottom: 30,
                                                left: 20,
                                                right: 20,
                                              ),
                                              elevation: 10,
                                              duration: const Duration(
                                                seconds: 4,
                                              ),
                                              action: SnackBarAction(
                                                label: 'Undo',
                                                textColor: Colors.white,
                                                onPressed: () {},
                                              ),
                                            ),
                                          )
                                          .closed;

                                  if (!context.mounted) return;
                                  if (closedReason ==
                                      SnackBarClosedReason.action) {
                                    ref
                                        .read(dashboardProvider.notifier)
                                        .refreshData();
                                  } else {
                                    ref
                                        .read(dashboardProvider.notifier)
                                        .deleteReceipt(receiptId);
                                  }
                                },

                                child: InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: () async {
                                    try {
                                      String receiptId =
                                          receipt['id']?.toString() ?? '';

                                      if (receiptId.isEmpty) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Error: Could not find Receipt ID in database',
                                            ),
                                          ),
                                        );
                                        return;
                                      }

                                      // Fetch the line items using the String UUID
                                      final items = await DatabaseHelper
                                          .instance
                                          .getReceiptItems(receiptId);

                                      // Combine the receipt data with its items
                                      final fullData =
                                          Map<String, dynamic>.from(receipt);
                                      fullData['items'] = items;

                                      if (context.mounted) {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                ReceiptPreviewScreen(
                                                  initialData: fullData,
                                                  imagePath:
                                                      receipt['image_path'] ??
                                                      '',
                                                  isEditing: true,
                                                ),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Error opening receipt: $e',
                                            ),
                                            backgroundColor: Colors.redAccent,
                                            duration: const Duration(
                                              seconds: 4,
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  child: ReceiptListItem(
                                    merchantName: receipt['merchant_name'],
                                    category:
                                        receipt['category_name'] ?? 'Other',
                                    date: formattedDate,
                                    totalAmount: formattedAmount,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 80),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _filterLabel(ExpenseFilter filter) => switch (filter) {
    ExpenseFilter.today => 'Today',
    ExpenseFilter.thisMonth => 'This Month',
    ExpenseFilter.lastMonth => 'Last Month',
    ExpenseFilter.allTime => 'All Time',
  };

  String _periodLabel(ExpenseFilter filter) => switch (filter) {
    ExpenseFilter.today => 'Total today',
    ExpenseFilter.thisMonth => 'Total this month',
    ExpenseFilter.lastMonth => 'Total last month',
    ExpenseFilter.allTime => 'Total all time',
  };

  Widget _buildTopBar(DashboardState state, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Overview', style: textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(
              DateFormat('EEEE, d MMM').format(DateTime.now()),
              style: textTheme.bodySmall,
            ),
          ],
        ),
        _buildFilterDropdown(state, ref),
      ],
    );
  }

  // Time filter stays a dropdown (per request) — just restyled in the header.
  Widget _buildFilterDropdown(DashboardState state, WidgetRef ref) {
    return Theme(
      data: ThemeData(
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
      ),
      child: PopupMenuButton<ExpenseFilter>(
        initialValue: state.currentFilter,
        color: const Color(0xFF262628),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        offset: const Offset(0, 45),
        onSelected: (ExpenseFilter filter) =>
            ref.read(dashboardProvider.notifier).setFilter(filter),
        itemBuilder: (BuildContext context) => <PopupMenuEntry<ExpenseFilter>>[
          const PopupMenuItem<ExpenseFilter>(
            value: ExpenseFilter.thisMonth,
            child: Text('This Month', style: TextStyle(color: Colors.white)),
          ),
          const PopupMenuItem<ExpenseFilter>(
            value: ExpenseFilter.lastMonth,
            child: Text('Last Month', style: TextStyle(color: Colors.white)),
          ),
          const PopupMenuItem<ExpenseFilter>(
            value: ExpenseFilter.today,
            child: Text('Today', style: TextStyle(color: Colors.white)),
          ),
          const PopupMenuDivider(height: 1),
          const PopupMenuItem<ExpenseFilter>(
            value: ExpenseFilter.allTime,
            child: Text('All Time', style: TextStyle(color: Colors.white)),
          ),
        ],
        child: GlassContainer(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                color: Colors.white54,
                size: 15,
              ),
              const SizedBox(width: 6),
              Text(
                _filterLabel(state.currentFilter),
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down,
                color: Colors.white,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroTotal(DashboardState state) {
    final textTheme = Theme.of(context).textTheme;
    final count = state.filteredReceipts.length;
    return SizedBox(
      width: double.infinity,
      child: GlassContainer(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _periodLabel(state.currentFilter).toUpperCase(),
              style: textTheme.labelSmall,
            ),
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: state.totalSpent),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) {
                final formattedTotal = NumberFormat.currency(
                  symbol: '\u20B9',
                  decimalDigits: 2,
                ).format(value);
                return Text(
                  formattedTotal,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 38,
                    fontWeight: FontWeight.bold,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            Text(
              count == 1 ? '1 receipt' : '$count receipts',
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartSection(DashboardState state) {
    final textTheme = Theme.of(context).textTheme;
    final entries = state.categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final List<PieChartSectionData> sections;
    if (entries.isEmpty) {
      sections = [
        PieChartSectionData(
          color: Colors.white12,
          value: 1,
          radius: 16,
          showTitle: false,
        ),
      ];
    } else {
      sections = entries.map((entry) {
        final color = CategoryStyle.of(entry.key).color;
        final isSelected = _selectedCategory == entry.key;
        final isDimmed = _selectedCategory != null && !isSelected;
        return PieChartSectionData(
          color: isDimmed ? color.withValues(alpha: 0.3) : color,
          value: entry.value,
          radius: isSelected ? 24 : 16,
          showTitle: false,
        );
      }).toList();
    }

    final top = entries.isEmpty ? null : entries.first;
    final money0 = NumberFormat.currency(symbol: '\u20B9', decimalDigits: 0);

    return GlassContainer(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Spending by category', style: textTheme.titleMedium),
          const SizedBox(height: 16),
          SizedBox(
            height: 190,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sectionsSpace: 3,
                    centerSpaceRadius: 68,
                    startDegreeOffset: -90,
                    sections: sections,
                  ),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeInOutCubic,
                ),
                if (top != null)
                  SizedBox(
                    width: 110,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('TOP SPEND', style: textTheme.labelSmall),
                        const SizedBox(height: 4),
                        Text(
                          top.key,
                          style: textTheme.bodyMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          money0.format(top.value),
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  Text('No spending yet', style: textTheme.bodySmall),
              ],
            ),
          ),
          if (entries.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(color: Colors.white12, height: 1),
            const SizedBox(height: 8),
            ...entries.map((entry) {
              final percent = state.totalSpent > 0
                  ? entry.value / state.totalSpent * 100
                  : 0.0;
              final isSelected = _selectedCategory == entry.key;
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(
                  () => _selectedCategory = isSelected ? null : entry.key,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: CategoryStyle.of(
                            entry.key,
                          ).color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          CategoryStyle.of(entry.key).icon,
                          color: CategoryStyle.of(entry.key).color,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          entry.key,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${percent.toStringAsFixed(0)}%',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(width: 14),
                      SizedBox(
                        width: 86,
                        child: Text(
                          money0.format(entry.value),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      key: const ValueKey('empty_state'),
      padding: const EdgeInsets.only(top: 16),
      child: GlassContainer(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F7FA).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.receipt_long_outlined,
                color: Color(0xFFE0F7FA),
                size: 30,
              ),
            ),
            const SizedBox(height: 16),
            Text('Nothing here yet', style: textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Tap the scanner button below to add one.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
