import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/income_expense_entry.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/report_pdf_preview_dialog.dart';
import 'export_service.dart';
import '../widgets/app_snack_bar.dart';

class WhatsAppShareService {
  static Future<bool> _openExternalUrl(Uri uri) async {
    bool opened = false;
    try {
      if (await canLaunchUrl(uri)) {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('canLaunchUrl warning: $e');
      opened = false;
    }

    if (!opened) {
      try {
        if (Platform.isMacOS) {
          await Process.run('open', [uri.toString()]);
          opened = true;
        } else if (Platform.isWindows) {
          await Process.run('cmd', ['/c', 'start', '', uri.toString()], runInShell: true);
          opened = true;
        } else if (Platform.isLinux) {
          await Process.run('xdg-open', [uri.toString()]);
          opened = true;
        }
      } catch (e) {
        debugPrint('Process open fallback warning: $e');
        opened = false;
      }
    }
    return opened;
  }

  static Future<bool> sendWhatsAppDirect(String text) {
    final encoded = Uri.encodeComponent(text);
    return _openExternalUrl(
      Uri.parse('https://api.whatsapp.com/send?text=$encoded'),
    );
  }

  static Future<bool> sendTelegramDirect(String text) {
    final encoded = Uri.encodeComponent(text);
    return _openExternalUrl(
      Uri.parse('https://t.me/share/url?url=%20&text=$encoded'),
    );
  }

  /// Opens an **Editable Message Dialog** so the user can edit the message
  /// before sending via WhatsApp, Telegram, or Both (WhatsApp + Telegram).
  static Future<bool> launchWhatsAppText(
    BuildContext context,
    String text, {
    String? successMessage,
    String title = 'Edit & Send Message',
  }) async {
    final result = await showDialog<({String choice, String text})>(
      context: context,
      builder: (ctx) => _EditableShareMessageDialog(
        initialText: text,
        title: title,
      ),
    );

    if (result == null) return false;
    final choice = result.choice;
    final finalMsg = result.text.trim();
    if (finalMsg.isEmpty) return false;

    await Clipboard.setData(ClipboardData(text: finalMsg));

    bool opened = false;
    String statusMsg = 'Message copied to clipboard!';
    if (choice == 'whatsapp') {
      opened = await sendWhatsAppDirect(finalMsg);
      statusMsg = successMessage ?? 'WhatsApp opened & message copied!';
    } else if (choice == 'telegram') {
      opened = await sendTelegramDirect(finalMsg);
      statusMsg = 'Telegram opened & message copied!';
    } else if (choice == 'both') {
      final w = await sendWhatsAppDirect(finalMsg);
      final t = await sendTelegramDirect(finalMsg);
      opened = w || t;
      statusMsg = 'WhatsApp & Telegram opened! Message copied.';
    } else if (choice == 'copy') {
      opened = true;
    }

    if (context.mounted) {
      AppSnackBar.show(
        context,
        message: statusMsg,
        icon: Icons.check_circle,
        backgroundColor: AppColors.excelDark,
      );
    }

    return opened;
  }

  /// Formats and shares a single expense or income entry to WhatsApp
  static Future<void> shareEntry(BuildContext context, IncomeExpenseEntry entry) async {
    final typeLabel = entry.isExpense ? 'EXPENSE DETAILS' : 'INCOME DETAILS';
    final amountText = Formatters.currency(entry.amount);
    final dateText = Formatters.date(entry.date);

    final sb = StringBuffer();
    sb.writeln('*OM MAVTAR GROUP*');
    sb.writeln('*$typeLabel*');
    sb.writeln('--------------------------------');
    sb.writeln('📌 *Particulars:* ${entry.particular}');
    sb.writeln('🏷️ *Category:* ${entry.category}');
    sb.writeln('📅 *Date:* $dateText');
    sb.writeln('💰 *Amount:* $amountText');
    if (entry.notes.trim().isNotEmpty) {
      sb.writeln('📝 *Notes / Calculation:* ${entry.notes.trim()}');
    }
    sb.writeln('--------------------------------');
    sb.writeln('_Om Mavtar Group Khata Book_');

    await launchWhatsAppText(
      context,
      sb.toString(),
      successMessage: 'Opening WhatsApp for "${entry.particular}" ($amountText)... Copied to clipboard!',
    );
  }

  /// Formats and shares the entire Net Profit & Loss statement for the filtered period as PDF and WhatsApp summary
  static Future<void> shareProfitLossStatement(
    BuildContext context,
    ProfitLossCalculation calc,
    String periodLabel,
  ) async {
    final provider = context.read<ChallanProvider>();
    final cName = provider.companyName;
    final cTagline = provider.companyTagline;

    String? pdfPath;
    Uint8List? pdfBytes;

    try {
      pdfBytes = await ExportService.generateProfitLossPdfData(
        calc: calc,
        periodLabel: periodLabel,
        companyName: cName,
        companyTagline: cTagline,
      );
      final dir = await getApplicationDocumentsDirectory();
      final fname = 'OM_Mavtar_Profit_Loss_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File('${dir.path}/$fname');
      await file.writeAsBytes(pdfBytes);
      pdfPath = file.path;
    } catch (e) {
      debugPrint('Error generating Profit & Loss PDF: $e');
    }

    if (!context.mounted) return;

    final fileName = pdfPath != null
        ? File(pdfPath).uri.pathSegments.last
        : 'OM_Mavtar_Profit_Loss_${DateTime.now().millisecondsSinceEpoch}.pdf';

    // Show PDF Share & Print Confirmation Dialog
    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final resultColor = calc.isProfit ? AppColors.cashInGreen : AppColors.warningText;

        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.cashInGreen.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.picture_as_pdf, color: AppColors.cashInGreen, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Net Profit & Loss Report', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    SizedBox(height: 2),
                    Text('PDF Statement with Expenses & Income Tables', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // PERIOD BANNER
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).dividerColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month, size: 14, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text('Period: $periodLabel', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // SUMMARY METRICS
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.cashInGreen.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.cashInGreen.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('TOTAL INCOME', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.cashInGreen)),
                            const SizedBox(height: 2),
                            Text('₹ ${Formatters.currency(calc.totalIncome)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                            Text('${calc.incomes.length} records', style: const TextStyle(fontSize: 9.5, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.warningAccent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.warningAccent.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('TOTAL EXPENSES', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.warningAccent)),
                            const SizedBox(height: 2),
                            Text('₹ ${Formatters.currency(calc.totalExpenses)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                            Text('${calc.expenses.length} records', style: const TextStyle(fontSize: 9.5, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // CONCLUSION CARD
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: resultColor.withValues(alpha: isDark ? 0.2 : 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: resultColor, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Icon(calc.isProfit ? Icons.trending_up : Icons.trending_down, color: resultColor, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              calc.isProfit ? '🎉 NET PROFIT (SURPLUS)' : '⚠️ NET LOSS (DEFICIT)',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: resultColor),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${calc.isProfit ? '+' : '-'} ₹ ${Formatters.currency(calc.netAmount)}',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: resultColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (pdfPath != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    '✓ PDF saved: ${File(pdfPath).uri.pathSegments.last}',
                    style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
            if (pdfBytes != null)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryDark,
                  side: BorderSide(color: AppColors.primaryDark),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.visibility, size: 16),
                label: const Text('Open / Print PDF', style: TextStyle(fontWeight: FontWeight.bold)),
                onPressed: () {
                  showDialog<void>(
                    context: ctx,
                    builder: (_) => ReportPdfPreviewDialog(
                      initialBytes: pdfBytes,
                      dialogTitle: 'Net Profit & Loss PDF Preview',
                      fileNamePrefix: 'OM_Mavtar_Profit_Loss',
                      filterSummary: periodLabel,
                    ),
                  );
                },
              ),
            if (pdfBytes != null)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.cashInGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.share, size: 16),
                label: Text(
                  Platform.isMacOS ? 'Open Saved PDF' : 'Share PDF',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  if (Platform.isMacOS && pdfPath != null) {
                    await Process.run('open', [pdfPath]);
                    if (context.mounted) {
                      AppSnackBar.showRaw(context, 
                        SnackBar(
                          content: Text('PDF opened & saved at: $pdfPath'),
                          backgroundColor: AppColors.cashInGreen,
                        ),
                      );
                    }
                  } else {
                    await Printing.sharePdf(
                      bytes: pdfBytes!,
                      filename: fileName,
                    );
                  }
                },
              ),
          ],
        );
      },
    );
  }
}

class _EditableShareMessageDialog extends StatefulWidget {
  final String initialText;
  final String title;

  const _EditableShareMessageDialog({
    required this.initialText,
    required this.title,
  });

  @override
  State<_EditableShareMessageDialog> createState() =>
      _EditableShareMessageDialogState();
}

class _EditableShareMessageDialogState
    extends State<_EditableShareMessageDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Icon(Icons.chat_outlined, color: AppColors.cashInGreen),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Edit message below before sending to WhatsApp, Telegram, or Both:',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.mutedBodyText(context),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _controller,
              maxLines: 7,
              minLines: 4,
              validator: (_) => null,
              style: const TextStyle(fontSize: 12.5, height: 1.4),
              decoration: InputDecoration(
                labelText: 'Message Text',
                alignLabelWithHint: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop(
            (choice: 'copy', text: _controller.text),
          ),
          icon: const Icon(Icons.copy, size: 15),
          label: const Text('Copy'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.excelDark,
            foregroundColor: AppColors.white,
          ),
          onPressed: () => Navigator.of(context).pop(
            (choice: 'whatsapp', text: _controller.text),
          ),
          icon: const Icon(Icons.chat, size: 15),
          label: const Text('WhatsApp'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.infoBlue,
            foregroundColor: AppColors.white,
          ),
          onPressed: () => Navigator.of(context).pop(
            (choice: 'telegram', text: _controller.text),
          ),
          icon: const Icon(Icons.send_rounded, size: 15),
          label: const Text('Telegram'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.white,
          ),
          onPressed: () => Navigator.of(context).pop(
            (choice: 'both', text: _controller.text),
          ),
          icon: const Icon(Icons.all_inclusive_rounded, size: 15),
          label: const Text('Send Both'),
        ),
      ],
    );
  }
}
