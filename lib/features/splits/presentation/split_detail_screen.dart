import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/database/database_helper.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/gradient_button.dart';

class SplitDetailScreen extends StatefulWidget {
  final Map<String, dynamic> receipt;
  final List<String> friends;

  const SplitDetailScreen({
    super.key,
    required this.receipt,
    required this.friends,
  });

  @override
  State<SplitDetailScreen> createState() => _SplitDetailScreenState();
}

class _SplitDetailScreenState extends State<SplitDetailScreen> {
  List<Map<String, dynamic>> _lineItems = [];
  bool _isLoading = true;
  bool _isSaving = false;

  final Map<String, List<String>> _itemAssignments = {};
  final Map<String, Map<String, int>> _itemQtyAllocations = {};

  bool _isDirty = false;
  bool _allowPop = false;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    final items = await DatabaseHelper.instance.getLineItems(
      widget.receipt['id'],
    );
    if (!mounted) return;
    final savedSplits = await DatabaseHelper.instance.getSavedSplitsForReceipt(
      widget.receipt['id'].toString(),
    );
    if (!mounted) return;

    setState(() {
      _lineItems = items;
      _isLoading = false;
      for (var item in items) {
        _itemAssignments[item['id']] = [];
        _itemQtyAllocations[item['id']] = {};
      }
      for (final split in savedSplits) {
        final itemId = split['line_item_id']?.toString();
        final user = split['user_name']?.toString();
        if (itemId == null || user == null) continue;
        final assigned = _itemAssignments[itemId];
        if (assigned != null &&
            widget.friends.contains(user) &&
            !assigned.contains(user)) {
          assigned.add(user);
          _itemQtyAllocations[itemId]![user] = 0;
        }
      }
    });
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Discard changes?',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: const Text(
          'Your split assignments on this screen have not been saved yet.',
          style: TextStyle(color: Colors.white54, fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Keep Editing',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Discard',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  void _toggleAssignment(String itemId, String person) {
    setState(() {
      _isDirty = true;
      final assignedTo = _itemAssignments[itemId]!;
      if (assignedTo.contains(person)) {
        assignedTo.remove(person);
        _itemQtyAllocations[itemId]!.remove(person);
      } else {
        assignedTo.add(person);
        _itemQtyAllocations[itemId]![person] = 0;
      }
    });
  }

  void _assignEveryone(String itemId) {
    setState(() {
      _isDirty = true;
      _itemAssignments[itemId] = List<String>.from(widget.friends);
      for (final person in widget.friends) {
        _itemQtyAllocations[itemId]![person] = 0;
      }
    });
  }

  void _clearAssignment(String itemId) {
    setState(() {
      _isDirty = true;
      _itemAssignments[itemId]!.clear();
      _itemQtyAllocations[itemId]!.clear();
    });
  }

  void _adjustAllocation(String itemId, String person, int delta, int maxQty) {
    setState(() {
      _isDirty = true;
      final allocations = _itemQtyAllocations[itemId]!;
      int current = allocations[person] ?? 0;
      int sumAllocated = allocations.values.fold(0, (sum, val) => sum + val);

      if (delta > 0 && sumAllocated >= maxQty) return;
      if (delta < 0 && current <= 0) return;

      allocations[person] = current + delta;
    });
  }

  double _calculateOwedForItem(Map<String, dynamic> item, String person) {
    final itemId = item['id'];
    final assignedTo = _itemAssignments[itemId]!;
    final int totalQty = (item['quantity'] as num?)?.toInt() ?? 1;
    final double totalPrice = (item['price'] as num).toDouble();

    if (assignedTo.isEmpty) return totalPrice / widget.friends.length;
    if (!assignedTo.contains(person)) return 0.0;
    if (totalQty <= 1) return totalPrice / assignedTo.length;

    final allocations = _itemQtyAllocations[itemId]!;
    int sumAllocated = allocations.values.fold(0, (sum, val) => sum + val);

    if (sumAllocated == 0) return totalPrice / assignedTo.length;

    final double unitPrice = totalPrice / totalQty;
    final int myAllocated = allocations[person] ?? 0;
    double owed = (myAllocated * unitPrice).toDouble();
    final int remainderQty = totalQty - sumAllocated;

    if (remainderQty > 0) {
      owed += (remainderQty * unitPrice) / assignedTo.length;
    }
    return owed;
  }

  double _calculateTotalFor(String person) {
    double total = 0.0;
    for (var item in _lineItems) {
      total += _calculateOwedForItem(item, person);
    }
    return total;
  }

  Future<void> _saveSplits() async {
    setState(() => _isSaving = true);
    List<Map<String, dynamic>> splitsToSave = [];

    for (var item in _lineItems) {
      final assignedTo = _itemAssignments[item['id']]!;
      final peopleToCharge = assignedTo.isEmpty ? widget.friends : assignedTo;

      for (var person in peopleToCharge) {
        final owed = _calculateOwedForItem(item, person);
        if (owed > 0) {
          splitsToSave.add({
            'line_item_id': item['id'],
            'user_name': person,
            'owed_amount': owed,
          });
        }
      }
    }

    try {
      await DatabaseHelper.instance.saveSplits(
        widget.receipt['id'],
        splitsToSave,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Splits saved successfully!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          backgroundColor: Color(0xFF2C2C2E),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          margin: EdgeInsets.only(bottom: 30, left: 20, right: 20),
        ),
      );
      setState(() {
        _isDirty = false;
        _allowPop = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    } catch (e) {
      debugPrint('Failed to save splits: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save splits. Please try again.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            margin: EdgeInsets.only(bottom: 30, left: 20, right: 20),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final formattedTotal = NumberFormat.currency(
      symbol: '₹',
      decimalDigits: 2,
    ).format(widget.receipt['total_amount']);

    final rawDate = DateTime.tryParse(
      widget.receipt['purchase_date']?.toString() ?? '',
    );
    final subtitleDate = rawDate == null
        ? null
        : DateFormat('dd MMM yyyy').format(rawDate);

    final itemsTotal = _lineItems.fold<double>(
      0,
      (sum, item) => sum + ((item['price'] as num?)?.toDouble() ?? 0),
    );
    final receiptTotal =
        (widget.receipt['total_amount'] as num?)?.toDouble() ?? 0;
    final totalsMismatch =
        _lineItems.isNotEmpty && (itemsTotal - receiptTotal).abs() > 0.005;

    return PopScope(
      canPop: _allowPop || !_isDirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF121212),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                      ),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            widget.receipt['merchant_name'],
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                          Text(
                            subtitleDate == null
                                ? formattedTotal
                                : '$formattedTotal · $subtitleDate',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),

              if (_isLoading)
                const Expanded(
                  child: Center(
                    child: CircularProgressIndicator(color: Color(0xFFF8BBD0)),
                  ),
                )
              else if (_lineItems.isEmpty)
                const Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          color: Colors.white38,
                          size: 40,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No line items found.',
                          style: TextStyle(color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: _lineItems.length,
                    itemBuilder: (context, index) {
                      final item = _lineItems[index];
                      final itemId = item['id'];
                      final price = NumberFormat.currency(
                        symbol: '₹',
                        decimalDigits: 2,
                      ).format(item['price']);
                      final qty = (item['quantity'] as num?)?.toInt() ?? 1;
                      final assignedTo = _itemAssignments[itemId]!;
                      final totalAllocated =
                          (_itemQtyAllocations[itemId] ?? const {}).values
                              .fold<int>(0, (sum, v) => sum + v);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GlassContainer(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '$qty×  ${item['item_name']}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    price,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      assignedTo.isEmpty
                                          ? 'Split equally by everyone'
                                          : qty > 1
                                          ? '$totalAllocated of $qty allocated · rest shared'
                                          : '',
                                      style: const TextStyle(
                                        color: Colors.white38,
                                        fontSize: 12,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => _clearAssignment(itemId),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        'Clear',
                                        style: TextStyle(
                                          color: Colors.white54,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => _assignEveryone(itemId),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        'Everyone',
                                        style: TextStyle(
                                          color: Color(0xFFF8BBD0),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: widget.friends.map((friend) {
                                    final isSelected = assignedTo.contains(
                                      friend,
                                    );
                                    final allocatedQty =
                                        _itemQtyAllocations[itemId]?[friend] ??
                                        0;

                                    return Semantics(
                                      button: true,
                                      selected: isSelected,
                                      label: '$friend — ${item['item_name']}',
                                      child: GestureDetector(
                                        onTap: () =>
                                            _toggleAssignment(itemId, friend),
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 200,
                                          ),
                                          margin: const EdgeInsets.only(
                                            right: 8,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 12,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? (friend == 'Me'
                                                      ? const Color(0xFFE0F7FA)
                                                      : const Color(0xFFF8BBD0))
                                                : Colors.white.withValues(
                                                    alpha: 0.05,
                                                  ),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color: isSelected
                                                  ? (friend == 'Me'
                                                        ? const Color(
                                                            0xFFE0F7FA,
                                                          )
                                                        : const Color(
                                                            0xFFF8BBD0,
                                                          ))
                                                  : Colors.white.withValues(
                                                      alpha: 0.1,
                                                    ),
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                friend,
                                                style: TextStyle(
                                                  color: isSelected
                                                      ? Colors.black87
                                                      : Colors.white54,
                                                  fontWeight: isSelected
                                                      ? FontWeight.bold
                                                      : FontWeight.normal,
                                                  fontSize: 14,
                                                ),
                                              ),
                                              if (isSelected && qty > 1) ...[
                                                const SizedBox(height: 8),
                                                Container(
                                                  decoration: BoxDecoration(
                                                    color: Colors.black
                                                        .withValues(alpha: 0.1),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      GestureDetector(
                                                        onTap: () =>
                                                            _adjustAllocation(
                                                              itemId,
                                                              friend,
                                                              -1,
                                                              qty,
                                                            ),
                                                        behavior:
                                                            HitTestBehavior
                                                                .opaque,
                                                        child: const Padding(
                                                          padding:
                                                              EdgeInsets.symmetric(
                                                                horizontal: 14,
                                                                vertical: 10,
                                                              ),
                                                          child: Text(
                                                            '-',
                                                            style: TextStyle(
                                                              color: Colors
                                                                  .black87,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              fontSize: 18,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        width: 16,
                                                        child: Text(
                                                          '$allocatedQty',
                                                          textAlign:
                                                              TextAlign.center,
                                                          style:
                                                              const TextStyle(
                                                                color: Colors
                                                                    .black87,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                fontSize: 14,
                                                              ),
                                                        ),
                                                      ),
                                                      GestureDetector(
                                                        onTap: () =>
                                                            _adjustAllocation(
                                                              itemId,
                                                              friend,
                                                              1,
                                                              qty,
                                                            ),
                                                        behavior:
                                                            HitTestBehavior
                                                                .opaque,
                                                        child: const Padding(
                                                          padding:
                                                              EdgeInsets.symmetric(
                                                                horizontal: 14,
                                                                vertical: 10,
                                                              ),
                                                          child: Text(
                                                            '+',
                                                            style: TextStyle(
                                                              color: Colors
                                                                  .black87,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              fontSize: 18,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(30),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 20,
                      offset: const Offset(0, -5),
                    ),
                  ],
                ),
                child: SafeArea(
                  child: Column(
                    children: [
                      if (totalsMismatch)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'Items total ${NumberFormat.currency(symbol: '₹', decimalDigits: 0).format(itemsTotal)} '
                            'vs receipt ${NumberFormat.currency(symbol: '₹', decimalDigits: 0).format(receiptTotal)} — difference may be tax or tip.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.orangeAccent,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: widget.friends.map((friend) {
                            final total = NumberFormat.currency(
                              symbol: '₹',
                              decimalDigits: 0,
                            ).format(_calculateTotalFor(friend));
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    friend,
                                    style: const TextStyle(
                                      color: Colors.white54,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    total,
                                    style: TextStyle(
                                      color: friend == 'Me'
                                          ? const Color(0xFFE0F7FA)
                                          : Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 20),

                      GradientButton(
                        text: 'Save Splits',
                        isLoading: _isSaving,
                        onPressed: _saveSplits,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
