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
  }) async {
    List<String> people = initialPeople != null
        ? List.from(initialPeople)
        : ['Me'];
    final textController = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            void addPerson() {
              final name = textController.text.trim();
              if (name.isEmpty) return;
              final exists = people.any(
                (p) => p.toLowerCase() == name.toLowerCase(),
              );
              setModalState(() {
                if (!exists) people.add(name);
                textController.clear();
              });
            }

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
                                : () => setModalState(() => people.remove(p)),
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
                          : () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SplitDetailScreen(
                                    receipt: receipt,
                                    friends: people,
                                  ),
                                ),
                              ).then((_) => setState(() {}));
                            },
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
          },
        );
      },
    );
    textController.dispose();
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
  }) {
    return GestureDetector(
      onTap: onTap,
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
      ),
    );
  }
}
