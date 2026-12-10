import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/database/database_helper.dart';
import 'split_detail_screen.dart';
import 'balances_screen.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/theme/category_style.dart';

class SplitsScreen extends StatefulWidget {
  const SplitsScreen({super.key});

  @override
  State<SplitsScreen> createState() => _SplitsScreenState();
}

class _SplitsScreenState extends State<SplitsScreen> {
  Future<void> _showNameDialog(
    BuildContext context,
    Map<String, dynamic> receipt, {
    List<String>? initialPeople,
  }) {
    final navigator = Navigator.of(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SplitPeopleSheet(
        initialPeople: initialPeople,
        onStart: (people) {
          navigator.pop();
          navigator
              .push(
                MaterialPageRoute(
                  builder: (_) =>
                      SplitDetailScreen(receipt: receipt, friends: people),
                ),
              )
              .then((_) {
                if (mounted) setState(() {});
              });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFF121212),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          toolbarHeight: 80,
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Split Bills',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const BalancesScreen()),
                ),
                child: const Tooltip(
                  message: 'Friends & Balances',
                  child: GlassContainer(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.people_alt_outlined, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
          bottom: const TabBar(
            indicatorColor: Color(0xFFF8BBD0),
            labelColor: Color(0xFFF8BBD0),
            unselectedLabelColor: Colors.white54,
            dividerColor: Colors.white12,
            indicatorWeight: 3,
            tabs: [
              Tab(text: 'Ready to Split'),
              Tab(text: 'Split Bills'),
            ],
          ),
        ),
        body: TabBarView(
          physics: const BouncingScrollPhysics(),
          children: [_buildUnsplitTab(), _buildSplittedTab()],
        ),
      ),
    );
  }

  Widget _buildUnsplitTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseHelper.instance.getUnsplitReceipts(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFFF8BBD0)),
          );
        }
        final receipts = snapshot.data ?? [];

        if (receipts.isEmpty) {
          return _buildEmptyState(
            Icons.receipt_long_outlined,
            'No bills to split yet',
            'Scan a detailed receipt and it will appear here ready to split.',
          );
        }

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          itemCount: receipts.length,
          itemBuilder: (context, index) {
            final receipt = receipts[index];
            final rawDate = DateTime.parse(receipt['purchase_date']);
            final formattedDate = DateFormat('dd MMM yyyy').format(rawDate);
            final formattedAmount = NumberFormat.currency(
              symbol: '₹',
              decimalDigits: 2,
            ).format(receipt['total_amount']);

            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _buildSplitCard(
                category: receipt['category_name'] ?? 'Other',
                itemCount: (receipt['item_count'] as num?)?.toInt(),
                merchantName: receipt['merchant_name'],
                date: formattedDate,
                totalAmount: formattedAmount,
                buttonText: 'Split It',
                buttonColor: const Color(0xFFF8BBD0),
                onTap: () => _showNameDialog(context, receipt),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _restoreSplit(
    String receiptId,
    List<Map<String, dynamic>> splits,
  ) async {
    await DatabaseHelper.instance.saveSplits(receiptId, splits);

    if (mounted) setState(() {});
  }

  Future<void> _deleteSplit(Map<String, dynamic> receipt) async {
    final receiptId = receipt['id'].toString();
    final previousSplitsRaw = await DatabaseHelper.instance
        .getSavedSplitsForReceipt(receiptId);
    final previousSplits = previousSplitsRaw
        .map(
          (split) => <String, dynamic>{
            'line_item_id': split['line_item_id'],
            'user_name': split['user_name'],
            'owed_amount': split['owed_amount'],
          },
        )
        .toList();

    await DatabaseHelper.instance.saveSplits(receiptId, const []);
    if (!mounted) return;
    setState(() {});

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.delete_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${receipt['merchant_name']} split deleted',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.redAccent.withValues(alpha: 0.9),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.only(bottom: 30, left: 20, right: 20),
        elevation: 10,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Undo',
          textColor: Colors.white,
          onPressed: () => _restoreSplit(receiptId, previousSplits),
        ),
      ),
    );
  }

  Widget _buildSplittedTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseHelper.instance.getSplitHistory(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFFF8BBD0)),
          );
        }
        final receipts = snapshot.data ?? [];

        if (receipts.isEmpty) {
          return _buildEmptyState(
            Icons.check_circle_outline,
            'No split bills yet',
            'Bills you have already split will appear here.',
          );
        }

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          itemCount: receipts.length,
          itemBuilder: (context, index) {
            final receipt = receipts[index];
            final rawDate = DateTime.parse(receipt['purchase_date']);
            final formattedDate = DateFormat('dd MMM yyyy').format(rawDate);
            final formattedAmount = NumberFormat.currency(
              symbol: '₹',
              decimalDigits: 2,
            ).format(receipt['total_amount']);

            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _buildSplitCard(
                category: receipt['category_name'] ?? 'Other',
                itemCount: (receipt['item_count'] as num?)?.toInt(),
                merchantName: receipt['merchant_name'],
                date: formattedDate,
                totalAmount: formattedAmount,
                buttonText: 'Edit Split',
                buttonColor: const Color(0xFFE0F7FA),
                onDelete: () => _deleteSplit(receipt),
                onTap: () async {
                  final existingSplits = await DatabaseHelper.instance
                      .getSavedSplitsForReceipt(receipt['id'].toString());
                  Set<String> uniqueNames = {'Me'};
                  for (var split in existingSplits) {
                    if (split['user_name'] != null) {
                      uniqueNames.add(split['user_name']);
                    }
                  }
                  if (context.mounted) {
                    _showNameDialog(
                      context,
                      receipt,
                      initialPeople: uniqueNames.toList(),
                    );
                  }
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyState(IconData icon, String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8BBD0).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: const Color(0xFFF8BBD0), size: 30),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSplitCard({
    required String category,
    int? itemCount,
    required String merchantName,
    required String date,
    required String totalAmount,
    required String buttonText,
    required Color buttonColor,
    required VoidCallback onTap,
    VoidCallback? onDelete,
  }) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onDelete,
      behavior: HitTestBehavior.opaque,
      child: GlassContainer(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              height: 50,
              width: 50,
              decoration: BoxDecoration(
                color: CategoryStyle.of(category).color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                CategoryStyle.of(category).icon,
                color: CategoryStyle.of(category).color,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    merchantName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    itemCount != null ? '$date · $itemCount items' : date,
                    style: const TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  totalAmount,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onDelete != null)
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.redAccent,
                          size: 20,
                        ),
                        tooltip: 'Delete split',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        onPressed: onDelete,
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: buttonColor,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: buttonColor.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        buttonText,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SplitPeopleSheet extends StatefulWidget {
  final List<String>? initialPeople;
  final void Function(List<String> people) onStart;

  const _SplitPeopleSheet({required this.initialPeople, required this.onStart});

  @override
  State<_SplitPeopleSheet> createState() => _SplitPeopleSheetState();
}

class _SplitPeopleSheetState extends State<_SplitPeopleSheet> {
  late final List<String> people;
  late final TextEditingController textController;

  @override
  void initState() {
    super.initState();
    people = widget.initialPeople != null
        ? List<String>.from(widget.initialPeople!)
        : ['Me'];
    textController = TextEditingController();
  }

  @override
  void dispose() {
    textController.dispose();
    super.dispose();
  }

  void addPerson() {
    final name = textController.text.trim();
    if (name.isEmpty) return;
    final exists = people.any((p) => p.toLowerCase() == name.toLowerCase());
    setState(() {
      if (!exists) people.add(name);
      textController.clear();
    });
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
          const Text(
            'Who is splitting this?',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: people
                .map(
                  (p) => Chip(
                    label: Text(
                      p,
                      style: const TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    backgroundColor: p == 'Me'
                        ? const Color(0xFFE0F7FA)
                        : const Color(0xFFE1BEE7),
                    deleteIcon: const Icon(
                      Icons.cancel,
                      color: Colors.black54,
                      size: 18,
                    ),
                    onDeleted: p == 'Me'
                        ? null
                        : () => setState(() => people.remove(p)),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          if (people.length < 2)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text(
                'Add at least one friend to split with.',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ),
          TextField(
            controller: textController,
            onSubmitted: (_) => addPerson(),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Enter name',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: Colors.black26,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              suffixIcon: IconButton(
                icon: const Icon(
                  Icons.add_circle,
                  color: Color(0xFFF8BBD0),
                  size: 28,
                ),
                onPressed: addPerson,
              ),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: people.length < 2
                  ? null
                  : () => widget.onStart(List<String>.from(people)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE1BEE7),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'Start Splitting',
                style: TextStyle(
                  color: Colors.black87,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
