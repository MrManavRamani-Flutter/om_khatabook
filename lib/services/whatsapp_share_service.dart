import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/cash_book_entry.dart';
import '../models/income_expense_entry.dart';
import '../models/party.dart';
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

  static String _cleanPhoneDigits(String? phone, {bool addIndiaPrefix = false}) {
    final digits = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    if (addIndiaPrefix && digits.length == 10) return '91$digits';
    return digits;
  }

  static Future<bool> sendWhatsAppDirect(
    String text, {
    String? receiverPhone,
  }) {
    final encoded = Uri.encodeComponent(text);
    final digits = _cleanPhoneDigits(receiverPhone, addIndiaPrefix: true);
    final url = digits.isNotEmpty
        ? 'https://wa.me/$digits?text=$encoded'
        : 'https://api.whatsapp.com/send?text=$encoded';
    return _openExternalUrl(Uri.parse(url));
  }

  static Future<bool> sendTelegramDirect(String text) {
    final encoded = Uri.encodeComponent(text);
    return _openExternalUrl(
      Uri.parse('https://t.me/share/url?url=%20&text=$encoded'),
    );
  }

  static Future<bool> sendSmsDirect(
    String text, {
    String? receiverPhone,
  }) {
    final encoded = Uri.encodeComponent(text);
    final digits = _cleanPhoneDigits(receiverPhone);
    final url = digits.isNotEmpty
        ? 'sms:$digits?body=$encoded'
        : 'sms:?body=$encoded';
    return _openExternalUrl(Uri.parse(url));
  }

  /// Opens an **Editable Message Dialog** with English / Hindi / Gujarati language toggle,
  /// editable Sender/Receiver phone numbers, and multi-choice WhatsApp / Telegram / SMS.
  static Future<bool> launchWhatsAppText(
    BuildContext context,
    String text, {
    String? hindiText,
    String? gujaratiText,
    String? senderPhone,
    String? receiverPhone,
    DateTime? date,
    double? amount,
    String? successMessage,
    String title = 'Edit & Send Message',
  }) async {
    String? defaultSender = senderPhone;
    if (defaultSender == null || defaultSender.isEmpty) {
      try {
        defaultSender = context.read<ChallanProvider>().companyPhone;
      } catch (_) {}
    }

    final effectiveDate = Formatters.date(date ?? DateTime.now());
    final effectiveAmount =
        amount != null ? Formatters.currency(amount) : null;

    final autoHindi = hindiText ??
        _buildDefaultHindiFallback(
          englishText: text,
          dateStr: effectiveDate,
          amountStr: effectiveAmount,
        );
    final autoGujarati = gujaratiText ??
        _buildDefaultGujaratiFallback(
          englishText: text,
          dateStr: effectiveDate,
          amountStr: effectiveAmount,
        );

    final result = await showDialog<
        ({
          String action,
          Set<String> channels,
          String text,
          String sender,
          String receiver,
          String language,
        })>(
      context: context,
      builder: (ctx) => _EditableShareMessageDialog(
        initialEnglishText: text,
        initialHindiText: autoHindi,
        initialGujaratiText: autoGujarati,
        initialSenderPhone: defaultSender ?? '',
        initialReceiverPhone: receiverPhone ?? '',
        title: title,
      ),
    );

    if (result == null) return false;
    final finalMsg = result.text.trim();
    if (finalMsg.isEmpty) return false;

    final senderInfo = result.sender.trim();
    final receiver = result.receiver.trim();
    final fullMsg = senderInfo.isNotEmpty && !finalMsg.contains(senderInfo)
        ? '$finalMsg\n📞 From: $senderInfo'
        : finalMsg;

    await Clipboard.setData(ClipboardData(text: fullMsg));

    if (result.action == 'copy') {
      if (context.mounted) {
        AppSnackBar.show(
          context,
          message: 'Message copied to clipboard!',
          icon: Icons.check_circle,
          backgroundColor: AppColors.excelDark,
        );
      }
      return true;
    }

    final selected = result.channels;
    if (selected.isEmpty) return false;

    bool opened = false;
    final sentNames = <String>[];
    if (selected.contains('whatsapp')) {
      final w = await sendWhatsAppDirect(fullMsg, receiverPhone: receiver);
      opened = opened || w;
      sentNames.add('WhatsApp');
    }
    if (selected.contains('telegram')) {
      final t = await sendTelegramDirect(fullMsg);
      opened = opened || t;
      sentNames.add('Telegram');
    }
    if (selected.contains('sms')) {
      final s = await sendSmsDirect(fullMsg, receiverPhone: receiver);
      opened = opened || s;
      sentNames.add('SMS');
    }

    final statusMsg = sentNames.length == 1 &&
            sentNames.first == 'WhatsApp' &&
            successMessage != null
        ? successMessage
        : '${sentNames.join(' + ')} opened (${result.language})! Message copied.';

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

  static String _buildDefaultHindiFallback({
    required String englishText,
    required String dateStr,
    String? amountStr,
  }) {
    final sb = StringBuffer()
      ..writeln('🙏 *नमस्ते*,')
      ..writeln('📅 *दिनांक:* $dateStr');
    if (amountStr != null && amountStr.isNotEmpty) {
      sb.writeln('💰 *राशि:* $amountStr');
    }
    sb
      ..writeln('--------------------------------')
      ..writeln(englishText.trim())
      ..writeln('--------------------------------')
      ..writeln('_धन्यवाद!_');
    return sb.toString();
  }

  static String _buildDefaultGujaratiFallback({
    required String englishText,
    required String dateStr,
    String? amountStr,
  }) {
    final sb = StringBuffer()
      ..writeln('🙏 *નમસ્તે*,')
      ..writeln('📅 *તારીખ:* $dateStr');
    if (amountStr != null && amountStr.isNotEmpty) {
      sb.writeln('💰 *રકમ:* $amountStr');
    }
    sb
      ..writeln('--------------------------------')
      ..writeln(englishText.trim())
      ..writeln('--------------------------------')
      ..writeln('_આભાર!_');
    return sb.toString();
  }

  /// Shares a single Cash Book entry (Green Cash In / Red Cash Out) in English, Hindi, or Gujarati.
  static Future<bool> shareCashBookEntry(
    BuildContext context,
    CashBookEntry entry,
  ) async {
    final isIn = entry.isCashIn;
    final dateText = Formatters.date(entry.date);
    final amountText = Formatters.currency(entry.amount);
    final sec = entry.effectiveSection;
    final notesLineEn =
        entry.notes.trim().isNotEmpty ? '\n📝 *Notes:* ${entry.notes.trim()}' : '';
    final notesLineHi =
        entry.notes.trim().isNotEmpty ? '\n📝 *नोट्स:* ${entry.notes.trim()}' : '';
    final notesLineGu =
        entry.notes.trim().isNotEmpty ? '\n📝 *નોંધ:* ${entry.notes.trim()}' : '';

    final en = '''*OM MAVTAR GROUP — CASH BOOK*
*${isIn ? 'CASH IN (GREEN)' : 'CASH OUT (RED)'}*
--------------------------------
📂 *Section:* $sec
📅 *Date:* $dateText
📌 *Description:* ${entry.description}
💰 *Amount:* $amountText$notesLineEn
--------------------------------
_Om Mavtar Group Khata Book_''';

    final hi = '''*ओम मावतार ग्रुप — कैश बुक*
*${isIn ? 'कैश इन (जमा / GREEN)' : 'कैश आउट (खर्च / RED)'}*
--------------------------------
📂 *सेक्शन:* $sec
📅 *दिनांक:* $dateText
📌 *विवरण:* ${entry.description}
💰 *राशि:* $amountText$notesLineHi
--------------------------------
_ओम मावतार ग्रुप खाता बुक_''';

    final gu = '''*ઓમ માવતર ગ્રુપ — કેશ બુક*
*${isIn ? 'કેશ ઇન (જમા / GREEN)' : 'કેશ આઉટ (ખર્ચ / RED)'}*
--------------------------------
📂 *સેક્શન:* $sec
📅 *તારીખ:* $dateText
📌 *વિગત:* ${entry.description}
💰 *રકમ:* $amountText$notesLineGu
--------------------------------
_ઓમ માવતર ગ્રુપ ખાતા બુક_''';

    return launchWhatsAppText(
      context,
      en,
      hindiText: hi,
      gujaratiText: gu,
      date: entry.date,
      amount: entry.amount,
      title: 'Share Cash Book Entry',
    );
  }

  /// Shares a Cash Book section summary (Green / Red / Blue) in English, Hindi, or Gujarati.
  static Future<bool> shareCashBookSection(
    BuildContext context, {
    required String sectionName,
    required double totalIn,
    required double totalOut,
    required double balance,
    DateTime? lastDate,
  }) async {
    final dateText = Formatters.date(lastDate ?? DateTime.now());
    final inStr = Formatters.currency(totalIn);
    final outStr = Formatters.currency(totalOut);
    final balStr = Formatters.currency(balance);

    final en = '''*OM MAVTAR GROUP — CASH BOOK SUMMARY*
📂 *Section:* $sectionName
📅 *Date:* $dateText
--------------------------------
🟢 *Cash In (Green):* $inStr
🔴 *Cash Out (Red):* $outStr
🔵 *Total Balance (Blue):* $balStr
--------------------------------
_Om Mavtar Group Khata Book_''';

    final hi = '''*ओम मावतार ग्रुप — कैश बुक सारांश*
📂 *सेक्शन:* $sectionName
📅 *दिनांक:* $dateText
--------------------------------
🟢 *कैश इन (हरा):* $inStr
🔴 *कैश आउट (लाल):* $outStr
🔵 *कुल शेष राशि (नीला):* $balStr
--------------------------------
_ओम मावतार ग्रुप खाता बुक_''';

    final gu = '''*ઓમ માવતર ગ્રુપ — કેશ બુક સારાંશ*
📂 *સેક્શન:* $sectionName
📅 *તારીખ:* $dateText
--------------------------------
🟢 *કેશ ઇન (લીલો):* $inStr
🔴 *કેશ આઉટ (લાલ):* $outStr
🔵 *કુલ બેલેન્સ (વાદળી):* $balStr
--------------------------------
_ઓમ માવતર ગ્રુપ ખાતા બુક_''';

    return launchWhatsAppText(
      context,
      en,
      hindiText: hi,
      gujaratiText: gu,
      date: lastDate ?? DateTime.now(),
      amount: balance,
      title: 'Share Section: $sectionName',
    );
  }

  /// Formats and shares a single expense or income entry to WhatsApp / Telegram / SMS
  /// Shares a Party Ledger Account Statement summary via WhatsApp / Telegram / SMS
  /// in English, Hindi, or Gujarati with the party's phone number pre-filled.
  static Future<void> sharePartyStatement(
    BuildContext context, {
    required Party party,
    required int totalEntries,
    required double totalBilled,
    required double totalReceived,
    required double totalBalanceDue,
    required int overdueCount,
    required double overdueAmount,
  }) async {
    final now = DateTime.now();
    final dateStr = Formatters.date(now);
    final billedStr = Formatters.currency(totalBilled);
    final recStr = Formatters.currency(totalReceived);
    final dueStr = Formatters.currency(totalBalanceDue);
    final overdueStr = Formatters.currency(overdueAmount);

    final sbEn = StringBuffer()
      ..writeln('*OM MAVTAR GROUP — PARTY STATEMENT*')
      ..writeln('--------------------------------')
      ..writeln('🏢 *Party:* ${party.name}')
      ..writeln('📅 *As on:* $dateStr')
      ..writeln('🧾 *Total Challans:* $totalEntries')
      ..writeln('💰 *Total Billed:* $billedStr')
      ..writeln('✅ *Received / Paid:* $recStr')
      ..writeln('⏳ *Balance Due:* $dueStr');
    if (overdueCount > 0) {
      sbEn.writeln('⚠️ *Overdue ($overdueCount bills):* $overdueStr');
    }
    sbEn
      ..writeln('--------------------------------')
      ..writeln('Please arrange payment at your earliest convenience.')
      ..writeln('_Om Mavtar Group Khata Book_');

    final sbHi = StringBuffer()
      ..writeln('*ओम मावतार ग्रुप — पार्टी स्टेटमेंट*')
      ..writeln('--------------------------------')
      ..writeln('🏢 *पार्टी:* ${party.name}')
      ..writeln('📅 *दिनांक:* $dateStr')
      ..writeln('🧾 *कुल चालान:* $totalEntries')
      ..writeln('💰 *कुल बिल:* $billedStr')
      ..writeln('✅ *प्राप्त राशि:* $recStr')
      ..writeln('⏳ *बाकी राशि:* $dueStr');
    if (overdueCount > 0) {
      sbHi.writeln('⚠️ *ओवरड्यू ($overdueCount बिल):* $overdueStr');
    }
    sbHi
      ..writeln('--------------------------------')
      ..writeln('कृपया समय पर भुगतान करने का कष्ट करें।')
      ..writeln('_ओम मावतार ग्रुप खाता बुक_');

    final sbGu = StringBuffer()
      ..writeln('*ઓમ માવતર ગ્રુપ — પાર્ટી સ્ટેટમેન્ટ*')
      ..writeln('--------------------------------')
      ..writeln('🏢 *પાર્ટી:* ${party.name}')
      ..writeln('📅 *તારીખ:* $dateStr')
      ..writeln('🧾 *કુલ ચલણ:* $totalEntries')
      ..writeln('💰 *કુલ બિલ:* $billedStr')
      ..writeln('✅ *મળેલ રકમ:* $recStr')
      ..writeln('⏳ *બાકી રકમ:* $dueStr');
    if (overdueCount > 0) {
      sbGu.writeln('⚠️ *ઓવરડ્યુ ($overdueCount બિલ):* $overdueStr');
    }
    sbGu
      ..writeln('--------------------------------')
      ..writeln('કૃપા કરીને બાકી પેમેન્ટ જલ્દી મોકલવા વિનંતી.')
      ..writeln('_ઓમ માવતર ગ્રુપ ખાતા બુક_');

    await launchWhatsAppText(
      context,
      sbEn.toString(),
      hindiText: sbHi.toString(),
      gujaratiText: sbGu.toString(),
      receiverPhone: party.phone,
      date: now,
      amount: totalBalanceDue,
      successMessage: 'Opening statement share for ${party.name}...',
    );
  }

  static Future<void> shareEntry(BuildContext context, IncomeExpenseEntry entry) async {
    final typeLabel = entry.isExpense ? 'EXPENSE DETAILS' : 'INCOME DETAILS';
    final typeLabelHi = entry.isExpense ? 'खर्च विवरण' : 'आय विवरण';
    final typeLabelGu = entry.isExpense ? 'ખર્ચની વિગત' : 'આવકની વિગત';
    final amountText = Formatters.currency(entry.amount);
    final dateText = Formatters.date(entry.date);

    final sbEn = StringBuffer()
      ..writeln('*OM MAVTAR GROUP*')
      ..writeln('*$typeLabel*')
      ..writeln('--------------------------------')
      ..writeln('📌 *Particulars:* ${entry.particular}')
      ..writeln('🏷️ *Category:* ${entry.category}')
      ..writeln('📅 *Date:* $dateText')
      ..writeln('💰 *Amount:* $amountText');
    if (entry.notes.trim().isNotEmpty) {
      sbEn.writeln('📝 *Notes / Calculation:* ${entry.notes.trim()}');
    }
    sbEn
      ..writeln('--------------------------------')
      ..writeln('_Om Mavtar Group Khata Book_');

    final sbHi = StringBuffer()
      ..writeln('*ओम मावतार ग्रुप*')
      ..writeln('*$typeLabelHi*')
      ..writeln('--------------------------------')
      ..writeln('📌 *विवरण:* ${entry.particular}')
      ..writeln('🏷️ *श्रेणी:* ${entry.category}')
      ..writeln('📅 *दिनांक:* $dateText')
      ..writeln('💰 *राशि:* $amountText');
    if (entry.notes.trim().isNotEmpty) {
      sbHi.writeln('📝 *नोट्स:* ${entry.notes.trim()}');
    }
    sbHi
      ..writeln('--------------------------------')
      ..writeln('_ओम मावतार ग्रुप खाता बुक_');

    final sbGu = StringBuffer()
      ..writeln('*ઓમ માવતર ગ્રુપ*')
      ..writeln('*$typeLabelGu*')
      ..writeln('--------------------------------')
      ..writeln('📌 *વિગત:* ${entry.particular}')
      ..writeln('🏷️ *કેટેગરી:* ${entry.category}')
      ..writeln('📅 *તારીખ:* $dateText')
      ..writeln('💰 *રકમ:* $amountText');
    if (entry.notes.trim().isNotEmpty) {
      sbGu.writeln('📝 *નોંધ:* ${entry.notes.trim()}');
    }
    sbGu
      ..writeln('--------------------------------')
      ..writeln('_ઓમ માવતર ગ્રુપ ખાતા બુક_');

    await launchWhatsAppText(
      context,
      sbEn.toString(),
      hindiText: sbHi.toString(),
      gujaratiText: sbGu.toString(),
      date: entry.date,
      amount: entry.amount,
      successMessage: 'Opening share for "${entry.particular}" ($amountText)... Copied to clipboard!',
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
  final String initialEnglishText;
  final String initialHindiText;
  final String initialGujaratiText;
  final String initialSenderPhone;
  final String initialReceiverPhone;
  final String title;

  const _EditableShareMessageDialog({
    required this.initialEnglishText,
    required this.initialHindiText,
    required this.initialGujaratiText,
    required this.initialSenderPhone,
    required this.initialReceiverPhone,
    required this.title,
  });

  @override
  State<_EditableShareMessageDialog> createState() =>
      _EditableShareMessageDialogState();
}

class _EditableShareMessageDialogState
    extends State<_EditableShareMessageDialog> {
  late final TextEditingController _msgController;
  late final TextEditingController _senderController;
  late final TextEditingController _receiverController;
  String _language = 'English';
  late String _englishDraft;
  late String _hindiDraft;
  late String _gujaratiDraft;
  final Set<String> _selectedChannels = {'whatsapp'};

  @override
  void initState() {
    super.initState();
    _englishDraft = widget.initialEnglishText;
    _hindiDraft = widget.initialHindiText;
    _gujaratiDraft = widget.initialGujaratiText;
    _msgController = TextEditingController(text: _englishDraft);
    _senderController = TextEditingController(text: widget.initialSenderPhone);
    _receiverController =
        TextEditingController(text: widget.initialReceiverPhone);
  }

  @override
  void dispose() {
    _msgController.dispose();
    _senderController.dispose();
    _receiverController.dispose();
    super.dispose();
  }

  void _switchLanguage(String lang) {
    if (_language == lang) return;
    setState(() {
      if (_language == 'English') {
        _englishDraft = _msgController.text;
      } else if (_language == 'Hindi') {
        _hindiDraft = _msgController.text;
      } else {
        _gujaratiDraft = _msgController.text;
      }
      _language = lang;
      _msgController.text = lang == 'Hindi'
          ? _hindiDraft
          : (lang == 'Gujarati' ? _gujaratiDraft : _englishDraft);
    });
  }

  void _toggleChannel(String ch) {
    setState(() {
      if (_selectedChannels.contains(ch)) {
        if (_selectedChannels.length > 1) {
          _selectedChannels.remove(ch);
        }
      } else {
        _selectedChannels.add(ch);
      }
    });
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
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'English',
                    label: Text('English', style: TextStyle(fontSize: 11.5)),
                  ),
                  ButtonSegment(
                    value: 'Hindi',
                    label: Text('हिंदी (Hindi)', style: TextStyle(fontSize: 11.5)),
                  ),
                  ButtonSegment(
                    value: 'Gujarati',
                    label: Text('ગુજરાતી (Gujarati)', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
                selected: {_language},
                onSelectionChanged: (s) {
                  if (s.isNotEmpty) _switchLanguage(s.first);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _senderController,
                      validator: (_) => null,
                      style: const TextStyle(fontSize: 12.5),
                      decoration: InputDecoration(
                        labelText: 'Sender Number (Editable)',
                        hintText: 'e.g. 98250 12345',
                        prefixIcon: const Icon(Icons.phone_forwarded, size: 16),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _receiverController,
                      validator: (_) => null,
                      style: const TextStyle(fontSize: 12.5),
                      decoration: InputDecoration(
                        labelText: 'Receiver Number (Editable)',
                        hintText: 'e.g. 98765 43210',
                        prefixIcon: const Icon(Icons.phone_in_talk, size: 16),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Select one or multiple channels:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.mutedBodyText(context),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilterChip(
                    avatar: const Icon(Icons.chat, size: 15, color: AppColors.cashInGreen),
                    label: const Text('WhatsApp', style: TextStyle(fontSize: 12)),
                    selected: _selectedChannels.contains('whatsapp'),
                    onSelected: (_) => _toggleChannel('whatsapp'),
                  ),
                  FilterChip(
                    avatar: const Icon(Icons.send_rounded, size: 15, color: AppColors.infoBlue),
                    label: const Text('Telegram', style: TextStyle(fontSize: 12)),
                    selected: _selectedChannels.contains('telegram'),
                    onSelected: (_) => _toggleChannel('telegram'),
                  ),
                  FilterChip(
                    avatar: Icon(Icons.sms_outlined, size: 15, color: AppColors.primary),
                    label: const Text('SMS', style: TextStyle(fontSize: 12)),
                    selected: _selectedChannels.contains('sms'),
                    onSelected: (_) => _toggleChannel('sms'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _msgController,
                maxLines: 7,
                minLines: 4,
                validator: (_) => null,
                style: const TextStyle(fontSize: 12.5, height: 1.4),
                decoration: InputDecoration(
                  labelText: 'Message Text ($_language - Editable)',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop((
            action: 'copy',
            channels: <String>{},
            text: _msgController.text,
            sender: _senderController.text,
            receiver: _receiverController.text,
            language: _language,
          )),
          icon: const Icon(Icons.copy, size: 15),
          label: const Text('Copy'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.white,
          ),
          onPressed: () => Navigator.of(context).pop((
            action: 'send',
            channels: Set<String>.from(_selectedChannels),
            text: _msgController.text,
            sender: _senderController.text,
            receiver: _receiverController.text,
            language: _language,
          )),
          icon: const Icon(Icons.send_rounded, size: 15),
          label: Text(
            _selectedChannels.length == 3
                ? 'Send All (3)'
                : 'Send (${_selectedChannels.length})',
          ),
        ),
      ],
    );
  }
}
