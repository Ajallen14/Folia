import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class ReceiptShareItem {
  final String desc;
  final double owed;

  const ReceiptShareItem({required this.desc, required this.owed});
}

class ReceiptShareFriend {
  final String name;
  final bool isMe;
  final double total;
  final List<ReceiptShareItem> items;

  const ReceiptShareFriend({
    required this.name,
    required this.isMe,
    required this.total,
    required this.items,
  });

  String get displayName => isMe ? 'YOU (PAID)' : name.toUpperCase();
}

class ReceiptShareData {
  final String merchant;
  final String subtitle;
  final double? billTotal;
  final List<ReceiptShareFriend> friends;

  const ReceiptShareData({
    required this.merchant,
    required this.subtitle,
    required this.billTotal,
    required this.friends,
  });
}

const int kSharePdfMaxItemRows = 20;
const int kSharePdfMaxPeople = 2;

bool receiptShareNeedsPdf(ReceiptShareData data) {
  final itemRows = data.friends.fold<int>(
    0,
    (sum, friend) => sum + friend.items.length,
  );
  return itemRows > kSharePdfMaxItemRows ||
      data.friends.length > kSharePdfMaxPeople;
}

String formatShareRupees(num value) =>
    NumberFormat.currency(symbol: '₹', decimalDigits: 2).format(value);

ReceiptShareData buildReceiptShareData({
  required Map<String, dynamic> receipt,
  required List<Map<String, dynamic>> splits,
}) {
  final merchant = receipt['merchant_name']?.toString() ?? 'Receipt';

  final parsedDate = DateTime.tryParse(
    receipt['purchase_date']?.toString() ?? '',
  );
  final subtitle = parsedDate == null
      ? 'Bill Split Summary'
      : 'Bill Split Summary · ${DateFormat('dd MMM yyyy').format(parsedDate)}';

  final billTotal = (receipt['total_amount'] as num?)?.toDouble();

  final grouped = <String, List<ReceiptShareItem>>{};
  final totals = <String, double>{};
  for (final split in splits) {
    final user = split['user_name']?.toString() ?? 'Unknown';
    final owed = (split['owed_amount'] as num?)?.toDouble() ?? 0;
    grouped
        .putIfAbsent(user, () => [])
        .add(ReceiptShareItem(desc: _describeItem(split, owed), owed: owed));
    totals[user] = (totals[user] ?? 0) + owed;
  }

  final friends = grouped.entries
      .map(
        (entry) => ReceiptShareFriend(
          name: entry.key,
          isMe: entry.key == 'Me',
          total: totals[entry.key] ?? 0,
          items: entry.value,
        ),
      )
      .toList();

  return ReceiptShareData(
    merchant: merchant,
    subtitle: subtitle,
    billTotal: billTotal,
    friends: friends,
  );
}

String _describeItem(Map<String, dynamic> split, double owed) {
  final name = (split['item_name'] ?? '').toString();
  final totalQty = (split['quantity'] as num?)?.toInt() ?? 1;
  final itemPrice = (split['price'] as num?)?.toDouble();
  if (totalQty <= 1 || itemPrice == null || itemPrice <= 0) return name;

  final consumed = owed * totalQty / itemPrice;
  final rounded = consumed.round();
  if ((consumed - rounded).abs() < 0.01 && rounded > 0) {
    return '$rounded× $name';
  }
  return '$name (${consumed.toStringAsFixed(1)} shared)';
}

Future<Uint8List> buildReceiptPdf(ReceiptShareData data) async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/NotoSans-Bold.ttf'),
  );
  final logo = pw.MemoryImage(
    (await rootBundle.load(
      'assets/images/folia_logo.png',
    )).buffer.asUint8List(),
  );

  final white = PdfColor.fromHex('#FFFFFF');
  final white70 = PdfColor.fromHex('#B3B3B3');
  final white54 = PdfColor.fromHex('#8A8A8A');
  final white38 = PdfColor.fromHex('#616161');
  final cyan = PdfColor.fromHex('#E0F7FA');
  final pink = PdfColor.fromHex('#F8BBD0');
  final dividerColor = PdfColor.fromHex('#5A5A5E');

  pw.TextStyle style(
    double size,
    PdfColor color, {
    bool boldText = false,
    double? letterSpacing,
  }) => pw.TextStyle(
    font: boldText ? bold : regular,
    fontBold: bold,
    fontSize: size,
    color: color,
    letterSpacing: letterSpacing,
  );

  // Amounts right-aligned in a fixed-width box so decimal columns line
  // up regardless of digit widths in the proportional font.
  pw.Widget amount(String text, PdfColor color, {bool boldText = false}) =>
      pw.Container(
        width: 92,
        child: pw.Text(
          text,
          style: style(13, color, boldText: boldText),
          textAlign: pw.TextAlign.right,
        ),
      );

  final flowables = <pw.Widget>[
    pw.Center(
      child: pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Image(logo, width: 26, height: 26),
          pw.SizedBox(width: 8),
          pw.Text(
            'FOLIA',
            style: style(13, cyan, boldText: true, letterSpacing: 4),
          ),
        ],
      ),
    ),
    pw.SizedBox(height: 20),
    pw.Text(
      data.merchant,
      style: style(26, white, boldText: true),
      maxLines: 2,
      overflow: pw.TextOverflow.clip,
    ),
    pw.SizedBox(height: 5),
    pw.Text(data.subtitle, style: style(12.5, white54)),
    pw.Divider(height: 24, thickness: 0.5, color: dividerColor),
  ];

  for (final friend in data.friends) {
    final accent = friend.isMe ? cyan : pink;
    // Darkened tint of the accent, used as the section rule under the
    // friend's header row.
    final accentSoft = friend.isMe
        ? PdfColor.fromHex('#2A4A4F')
        : PdfColor.fromHex('#4A2E3B');

    flowables.add(
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(friend.displayName, style: style(16, accent, boldText: true)),
          amount(formatShareRupees(friend.total), accent, boldText: true),
        ],
      ),
    );
    flowables.add(pw.Divider(height: 10, thickness: 0.5, color: accentSoft));

    for (var i = 0; i < friend.items.length; i++) {
      final item = friend.items[i];
      flowables.add(
        pw.Container(
          padding: pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          // Solid shades only: pdf fill colours ignore alpha, so an
          // alpha white here would paint opaque white over the dark
          // page and hide the (white) text.
          decoration: i.isEven
              ? pw.BoxDecoration(
                  color: PdfColor.fromHex('#242428'),
                  borderRadius: pw.BorderRadius.circular(4),
                )
              : null,
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  item.desc,
                  style: style(12.5, white70),
                  maxLines: 1,
                  overflow: pw.TextOverflow.clip,
                ),
              ),
              pw.SizedBox(width: 10),
              amount(formatShareRupees(item.owed), white),
            ],
          ),
        ),
      );
    }
    flowables.add(pw.SizedBox(height: 18));
  }

  if (data.billTotal != null) {
    flowables.add(
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('Bill total', style: style(13, white70, boldText: true)),
          amount(formatShareRupees(data.billTotal!), white, boldText: true),
        ],
      ),
    );
    flowables.add(pw.SizedBox(height: 14));
  }

  flowables.addAll([
    pw.Divider(height: 20, thickness: 0.5, color: dividerColor),
    pw.Center(
      child: pw.Text('Calculated with FOLIA', style: style(10, white38)),
    ),
  ]);

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );
  doc.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.all(36),
        // Explicit full-page size: a childless Container inside
        // FullPage can collapse, leaving the default white page behind
        // the (white) text.
        buildBackground: (_) => pw.Container(
          width: PdfPageFormat.a4.width,
          height: PdfPageFormat.a4.height,
          color: PdfColor.fromHex('#1A1A1C'),
        ),
      ),
      // Running header on pages 2+ only (page 1 has the full header).
      header: (ctx) {
        if (ctx.pageNumber == 1) return pw.SizedBox();
        return pw.Column(
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Row(
                  mainAxisSize: pw.MainAxisSize.min,
                  children: [
                    pw.Image(logo, width: 14, height: 14),
                    pw.SizedBox(width: 5),
                    pw.Text(
                      'FOLIA',
                      style: style(9, cyan, boldText: true, letterSpacing: 2),
                    ),
                  ],
                ),
                pw.Text(
                  data.merchant,
                  style: style(9, white38),
                  maxLines: 1,
                  overflow: pw.TextOverflow.clip,
                ),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Divider(height: 10, thickness: 0.5, color: dividerColor),
          ],
        );
      },
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
          style: style(9, white38),
        ),
      ),
      build: (_) => flowables,
    ),
  );

  return Uint8List.fromList(await doc.save());
}
