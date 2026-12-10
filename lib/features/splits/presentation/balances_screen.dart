import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as pth;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/database/database_helper.dart';
import '../../../core/theme/category_style.dart';
import '../../../core/widgets/glass_container.dart';
import 'receipt_share.dart';

class BalancesScreen extends StatefulWidget {
  const BalancesScreen({super.key});

  @override
  State<BalancesScreen> createState() => _BalancesScreenState();
}

class _BalancesScreenState extends State<BalancesScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _groupedBalances = [];
  List<Map<String, dynamic>> _history = [];
  double _grandTotalOwed = 0.0;

  // State Variables for Sharing
  final GlobalKey _historyBoundaryKey = GlobalKey();
  Map<String, dynamic>? _receiptToShare;
  List<Map<String, dynamic>> _splitsToShare = [];

  @override
  void initState() {
    super.initState();
    _loadData(showLoading: false);
  }

  Future<void> _loadData({bool showLoading = true}) async {
    if (showLoading) setState(() => _isLoading = true);

    final rawDetails = await DatabaseHelper.instance.getDetailedBalances();
    final history = await DatabaseHelper.instance.getSplitHistory();

    Map<String, Map<String, dynamic>> grouped = {};
    double grandTotal = 0.0;

    for (var row in rawDetails) {
      String rawName = row['user_name'];
      String cleanName = rawName
          .trim()
          .split(' ')
          .map(
            (w) => w.isNotEmpty
                ? w[0].toUpperCase() + w.substring(1).toLowerCase()
                : '',
          )
          .join(' ');

      if (!grouped.containsKey(cleanName)) {
        grouped[cleanName] = {
          'totalOwed': 0.0,
          'bills': <Map<String, dynamic>>[],
        };
      }

      double owed = (row['amount_owed_for_bill'] as num).toDouble();
      grouped[cleanName]!['totalOwed'] += owed;

      grouped[cleanName]!['bills'].add({
        'receipt_id': row['receipt_id'],
        'merchant_name': row['merchant_name'],
        'purchase_date': row['purchase_date'],
        'amount': owed,
      });

      grandTotal += owed;
    }

    final sortedKeys = grouped.keys.toList()..sort();
    final finalBalances = sortedKeys.map((k) {
      return {
        'name': k,
        'totalOwed': grouped[k]!['totalOwed'],
        'bills': grouped[k]!['bills'],
      };
    }).toList();

    if (!mounted) return;
    setState(() {
      _groupedBalances = finalBalances;
      _history = history;
      _grandTotalOwed = grandTotal;
      _isLoading = false;
    });
  }

  void _showMessage(
    String message, {
    SnackBarAction? action,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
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
        duration: duration,
        action: action,
      ),
    );
  }

  Future<void> _confirmMarkAsPaid(String friendName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Mark all as paid?',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'This settles every bill $friendName owes you. This cannot be undone.',
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 14,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Mark Paid',
              style: TextStyle(color: Color(0xFFE0F7FA)),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) await _markAsPaid(friendName);
  }

  Future<void> _markAsPaid(String friendName) async {
    await DatabaseHelper.instance.settleBalance(friendName);
    if (mounted) _showMessage('$friendName settled up!');
    _loadData(showLoading: false);
  }

  Future<void> _markSpecificBillAsPaid(
    String friendName,
    String receiptId,
    String merchantName,
  ) async {
    final rawSplits = await DatabaseHelper.instance.getSavedSplitsForReceipt(
      receiptId,
    );
    final allSplits = rawSplits
        .map(
          (s) => <String, dynamic>{
            'line_item_id': s['line_item_id'],
            'user_name': s['user_name'],
            'owed_amount': s['owed_amount'],
          },
        )
        .toList();

    await DatabaseHelper.instance.settleSpecificBill(friendName, receiptId);
    if (mounted) {
      _showMessage(
        '$friendName settled the $merchantName bill!',
        action: SnackBarAction(
          label: 'Undo',
          textColor: Colors.white,
          onPressed: () async {
            await DatabaseHelper.instance.saveSplits(receiptId, allSplits);
            _loadData(showLoading: false);
          },
        ),
      );
    }
    _loadData(showLoading: false);
  }

  // SHARE HISTORY RECEIPT LOGIC
  Future<void> _shareHistoryReceipt(
    Map<String, dynamic> receipt, {
    Rect? shareOrigin,
  }) async {
    try {
      _showMessage(
        'Generating receipt...',
        duration: const Duration(seconds: 1),
      );

      final splits = await DatabaseHelper.instance.getSavedSplitsForReceipt(
        receipt['id'].toString(),
      );
      if (!mounted) return;

      setState(() {
        _receiptToShare = receipt;
        _splitsToShare = splits;
      });
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;

      final data = buildReceiptShareData(receipt: receipt, splits: splits);

      final directory = await getTemporaryDirectory();
      final merchant = (receipt['merchant_name']?.toString() ?? 'receipt')
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final safeMerchant = merchant.isEmpty ? 'receipt' : merchant;
      final date = DateFormat('yyyyMMdd').format(
        DateTime.tryParse(receipt['purchase_date']?.toString() ?? '') ??
            DateTime.now(),
      );

      late final String filePath;
      late final String mimeType;

      final needsPdf = receiptShareNeedsPdf(data);
      var pdfDone = false;
      if (needsPdf) {
        try {
          final pdfBytes = await buildReceiptPdf(data);
          filePath = pth.join(
            directory.path,
            'folia_${safeMerchant}_$date.pdf',
          );
          await File(filePath).writeAsBytes(pdfBytes);
          mimeType = 'application/pdf';
          pdfDone = true;
        } catch (e) {
          debugPrint('PDF generation failed, falling back to PNG: $e');
        }
      }

      if (!pdfDone) {
        final boundary =
            _historyBoundaryKey.currentContext?.findRenderObject()
                as RenderRepaintBoundary?;
        if (boundary == null) {
          throw StateError('Share capture unavailable');
        }
        final image = await boundary.toImage(pixelRatio: 3.0);
        try {
          final byteData = await image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          final pngBytes = byteData!.buffer.asUint8List();
          filePath = pth.join(
            directory.path,
            'folia_${safeMerchant}_$date.png',
          );
          await File(filePath).writeAsBytes(pngBytes);
          mimeType = 'image/png';
        } finally {
          image.dispose();
        }
      }

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath, mimeType: mimeType)],
          text: 'Here is the breakdown for ${receipt['merchant_name']}',
          title: 'Bill Split Summary',
          sharePositionOrigin: shareOrigin ?? const Rect.fromLTWH(0, 0, 1, 1),
        ),
      );
    } catch (e) {
      debugPrint('Share failed: $e');
      if (mounted) _showMessage('Could not share receipt. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _receiptToShare = null;
          _splitsToShare = [];
        });
      }
    }
  }

  Widget _buildHiddenHistoryExport() {
    if (_receiptToShare == null || _splitsToShare.isEmpty) {
      return const SizedBox.shrink();
    }

    final data = buildReceiptShareData(
      receipt: _receiptToShare!,
      splits: _splitsToShare,
    );

    return Material(
      color: Colors.transparent,
      child: Container(
        width: 450,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1C),
          border: Border.all(
            color: const Color(0xFFF8BBD0).withValues(alpha: 0.4),
            width: 2,
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/folia_logo.png',
                    width: 30,
                    height: 30,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'FOLIA',
                    style: TextStyle(
                      color: Color(0xFFE0F7FA),
                      fontSize: 16,
                      letterSpacing: 3,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              data.merchant,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              data.subtitle,
              style: const TextStyle(color: Colors.white54, fontSize: 16),
            ),
            const Divider(color: Colors.white24, height: 32, thickness: 1),

            ...data.friends.map((friend) {
              final accent = friend.isMe
                  ? const Color(0xFFE0F7FA)
                  : const Color(0xFFF8BBD0);

              return Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          friend.displayName,
                          style: TextStyle(
                            color: accent,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          formatShareRupees(friend.total),
                          style: TextStyle(
                            color: accent,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...friend.items.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item.desc,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 16,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              formatShareRupees(item.owed),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),

            if (data.billTotal != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Bill total',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    formatShareRupees(data.billTotal!),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            const Divider(color: Colors.white24, height: 32, thickness: 1),
            const Center(
              child: Text(
                'Calculated with FOLIA',
                style: TextStyle(color: Colors.white38, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(IconData icon, String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F7FA).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: const Color(0xFFE0F7FA), size: 30),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Friends & Balances',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // 1. HIDDEN BOUNDARY FOR TAKING SHARE PICTURE
          Positioned(
            top: -9999,
            left: -9999,
            child: RepaintBoundary(
              key: _historyBoundaryKey,
              child: _buildHiddenHistoryExport(),
            ),
          ),

          // 2. VISIBLE UI
          Positioned.fill(
            child: SafeArea(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFFE0F7FA),
                      ),
                    )
                  : RefreshIndicator(
                      color: const Color(0xFFE0F7FA),
                      backgroundColor: const Color(0xFF2C2C2E),
                      onRefresh: () => _loadData(showLoading: false),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: Column(
                                children: [
                                  const Text(
                                    'Total Owed to You',
                                    style: TextStyle(
                                      color: Colors.white54,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    NumberFormat.currency(
                                      symbol: '₹',
                                      decimalDigits: 2,
                                    ).format(_grandTotalOwed),
                                    style: const TextStyle(
                                      color: Color(0xFFE0F7FA),
                                      fontSize: 48,
                                      fontWeight: FontWeight.bold,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_groupedBalances.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                '${_groupedBalances.length} ${_groupedBalances.length == 1 ? 'friend' : 'friends'} owe you',
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                            const SizedBox(height: 40),

                            Text(
                              'Who Owes You',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 16),

                            if (_groupedBalances.isEmpty)
                              _buildEmptyState(
                                Icons.people_outline,
                                'You are all settled up!',
                                'Nobody owes you anything right now.',
                              )
                            else
                              ..._groupedBalances.map((b) {
                                final friendName = b['name'];
                                final amount = NumberFormat.currency(
                                  symbol: '₹',
                                  decimalDigits: 2,
                                ).format(b['totalOwed']);
                                final bills = b['bills'] as List;

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: GlassContainer(
                                    padding: EdgeInsets.zero,
                                    child: Theme(
                                      data: Theme.of(context).copyWith(
                                        dividerColor: Colors.transparent,
                                      ),
                                      child: ExpansionTile(
                                        tilePadding: const EdgeInsets.symmetric(
                                          horizontal: 20,
                                          vertical: 8,
                                        ),
                                        leading: CircleAvatar(
                                          backgroundColor: const Color(
                                            0xFFF8BBD0,
                                          ).withValues(alpha: 0.2),
                                          child: Text(
                                            friendName.isEmpty
                                                ? '?'
                                                : friendName[0].toUpperCase(),
                                            style: const TextStyle(
                                              color: Color(0xFFF8BBD0),
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        title: Text(
                                          friendName,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Text(
                                          'Owes $amount',
                                          style: const TextStyle(
                                            color: Color(0xFFF8BBD0),
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        iconColor: Colors.white54,
                                        collapsedIconColor: Colors.white54,
                                        children: [
                                          const Divider(
                                            color: Colors.white12,
                                            height: 1,
                                          ),
                                          Container(
                                            color: Colors.black12,
                                            padding: const EdgeInsets.all(20),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'Bills Breakdown',
                                                  style: TextStyle(
                                                    color: Colors.white54,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                const SizedBox(height: 12),
                                                ...bills.map((bill) {
                                                  final date =
                                                      DateFormat(
                                                        'dd MMM',
                                                      ).format(
                                                        DateTime.parse(
                                                          bill['purchase_date'],
                                                        ),
                                                      );
                                                  final billAmount =
                                                      NumberFormat.currency(
                                                        symbol: '₹',
                                                        decimalDigits: 2,
                                                      ).format(bill['amount']);
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          bottom: 12,
                                                        ),
                                                    child: Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .spaceBetween,
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            '${bill['merchant_name']} ($date)',
                                                            style:
                                                                const TextStyle(
                                                                  color: Colors
                                                                      .white70,
                                                                ),
                                                          ),
                                                        ),
                                                        Row(
                                                          children: [
                                                            Text(
                                                              billAmount,
                                                              style: const TextStyle(
                                                                color: Colors
                                                                    .white,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              width: 12,
                                                            ),
                                                            GestureDetector(
                                                              onTap: () =>
                                                                  _markSpecificBillAsPaid(
                                                                    friendName,
                                                                    bill['receipt_id'],
                                                                    bill['merchant_name'],
                                                                  ),
                                                              child: Container(
                                                                padding:
                                                                    const EdgeInsets.all(
                                                                      10,
                                                                    ),
                                                                decoration: BoxDecoration(
                                                                  color:
                                                                      const Color(
                                                                        0xFFE0F7FA,
                                                                      ).withValues(
                                                                        alpha:
                                                                            0.15,
                                                                      ),
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                ),
                                                                child: const Icon(
                                                                  Icons
                                                                      .check_rounded,
                                                                  color: Color(
                                                                    0xFFE0F7FA,
                                                                  ),
                                                                  size: 18,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                }),
                                                const SizedBox(height: 16),

                                                SizedBox(
                                                  width: double.infinity,
                                                  child: ElevatedButton(
                                                    onPressed: () =>
                                                        _confirmMarkAsPaid(
                                                          friendName,
                                                        ),
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor:
                                                          const Color(
                                                            0xFFE0F7FA,
                                                          ),
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              12,
                                                            ),
                                                      ),
                                                    ),
                                                    child: const Text(
                                                      'Mark All as Paid',
                                                      style: TextStyle(
                                                        color: Colors.black87,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),

                            const SizedBox(height: 40),

                            Text(
                              'Split History',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 16),

                            if (_history.isEmpty)
                              _buildEmptyState(
                                Icons.receipt_long_outlined,
                                'No bills split yet',
                                'Split a bill and it will appear here with a shareable summary.',
                              )
                            else
                              ..._history.map((receipt) {
                                final date = DateFormat('dd MMM yyyy').format(
                                  DateTime.parse(receipt['purchase_date']),
                                );
                                final amount = NumberFormat.currency(
                                  symbol: '₹',
                                  decimalDigits: 2,
                                ).format(receipt['total_amount']);

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: CategoryStyle.of(
                                          receipt['category_name'] ?? 'Other',
                                        ).color.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        CategoryStyle.of(
                                          receipt['category_name'] ?? 'Other',
                                        ).icon,
                                        color: CategoryStyle.of(
                                          receipt['category_name'] ?? 'Other',
                                        ).color,
                                        size: 20,
                                      ),
                                    ),
                                    title: Text(
                                      receipt['merchant_name'],
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      date,
                                      style: const TextStyle(
                                        color: Colors.white38,
                                      ),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          amount,
                                          style: const TextStyle(
                                            color: Colors.white54,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Builder(
                                          builder: (buttonContext) =>
                                              GestureDetector(
                                                onTap: () {
                                                  final box =
                                                      buttonContext
                                                              .findRenderObject()
                                                          as RenderBox?;
                                                  final origin = box == null
                                                      ? null
                                                      : box.localToGlobal(
                                                              Offset.zero,
                                                            ) &
                                                            box.size;
                                                  _shareHistoryReceipt(
                                                    receipt,
                                                    shareOrigin: origin,
                                                  );
                                                },
                                                child: Container(
                                                  padding: const EdgeInsets.all(
                                                    10,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFFE0F7FA,
                                                    ).withValues(alpha: 0.15),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: const Icon(
                                                    Icons.share_rounded,
                                                    color: Color(0xFFE0F7FA),
                                                    size: 18,
                                                  ),
                                                ),
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
