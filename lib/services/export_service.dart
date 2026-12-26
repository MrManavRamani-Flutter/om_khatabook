import 'dart:io';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/audit_log_entry.dart';
import '../models/cash_book_entry.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../models/payment_receive_entry.dart';
import '../providers/challan_provider.dart';
import '../utils/formatters.dart';
import 'pdf_invoice_builder.dart';

part 'export_excel_part.dart';

class ExportService {
  static String formatDesignSummary(ChallanEntry c) {
    if (c.items.length > 1) {
      final designs = c.items
          .map((i) => i.designNo.trim())
          .where((d) => d.isNotEmpty)
          .toSet()
          .toList();
      if (designs.isEmpty) return '${c.items.length} Items';
      if (designs.length == 1) return '${designs.first} (${c.items.length} items)';
      return designs.join(', ');
    }
    return c.designNo.isNotEmpty ? c.designNo : '-';
  }

  /// Generates a PDF document for the given challans (Multi-row Report)
  static Future<Uint8List> generatePdfData({
    required List<ChallanEntry> entries,
    String title = 'OM Mavtar Group',
    String subtitle = 'Challan & Billing Ledger Report',
    String filterSummary = 'All Records',
    bool sortAscending = false,
  }) async {
    final pdf = pw.Document();

    final sorted = List<ChallanEntry>.from(entries);
    sorted.sort((a, b) =>
        sortAscending ? a.date.compareTo(b.date) : b.date.compareTo(a.date));

    final totalChallan =
        sorted.fold(0.0, (sum, item) => sum + item.challanAmount);
    final totalFinal = sorted.fold(0.0, (sum, item) => sum + item.finalAmount);
    final totalGst = sorted.fold(0.0, (sum, item) => sum + item.gstAmount);
    final totalUnpaid = sorted.fold(0.0, (sum, c) {
      if (c.paymentOption == PaymentOption.cash) {
        return sum + c.remainingAmount;
      } else if (c.chequeDetails?.status != ChequeStatus.cleared) {
        return sum + c.finalAmount;
      }
      return sum;
    });

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => _buildPdfHeader(title, subtitle, filterSummary, context),
        footer: (context) => _buildPdfFooter(context),
        build: (context) => [
          pw.SizedBox(height: 10),
          _buildPdfKpiSummary(
            totalChallan: totalChallan,
            totalFinal: totalFinal,
            totalGst: totalGst,
            totalUnpaid: totalUnpaid,
            count: sorted.length,
          ),
          pw.SizedBox(height: 14),
          _buildPdfTable(sorted),
        ],
      ),
    );

    return await pdf.save();
  }

  /// Preview / Print PDF natively
  static Future<void> printOrPreviewPdf({
    required List<ChallanEntry> entries,
    String title = 'OM Mavtar Group',
    String subtitle = 'Challan & Billing Ledger Report',
    String filterSummary = 'All Records',
    bool sortAscending = false,
  }) async {
    final bytes = await generatePdfData(
      entries: entries,
      title: title,
      subtitle: subtitle,
      filterSummary: filterSummary,
      sortAscending: sortAscending,
    );

    await Printing.layoutPdf(
      onLayout: (format) async => bytes,
      name: 'OM_Mavtar_Challan_Report_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  /// Saves PDF to the user's Documents folder and returns the file path
  static Future<String> savePdfToDocuments({
    required List<ChallanEntry> entries,
    String title = 'OM Mavtar Group',
    String subtitle = 'Challan & Billing Ledger Report',
    String filterSummary = 'All Records',
    bool sortAscending = false,
  }) async {
    final bytes = await generatePdfData(
      entries: entries,
      title: title,
      subtitle: subtitle,
      filterSummary: filterSummary,
      sortAscending: sortAscending,
    );

    final dir = await getApplicationDocumentsDirectory();
    final filename =
        'OM_Mavtar_Report_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes);
    return file.path;
  }

  // =========================================================================
  // SINGLE-PAGE COMMERCIAL GST TAX INVOICE PRINTING (A4 / A5)
  // =========================================================================

  /// Generates a Single-Page Commercial GST Tax Invoice PDF (in A4 or A5 format)
  static Future<Uint8List> generateSingleInvoicePdfData({
    required ChallanEntry entry,
    Party? party,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
    String? companyName,
    String? companyTagline,
    String? companyAddress,
    String? companyGstin,
    String? companyPhone,
    String? companyEmail,
    String? bankName,
    String? bankAccountNo,
    String? bankIfsc,
    String? bankBranch,
    Uint8List? customLogoBytes,
    String defaultLogoAsset = 'assets/logo/app_logo.png',
    String? billTitleOverride,
    bool showLogo = true,
    bool showBankDetails = true,
    bool showQrCode = true,
    bool showTerms = true,
    String? customTermsText,
  }) =>
      PdfInvoiceBuilder.generateSingleInvoicePdfData(
        entry: entry,
        party: party,
        pageFormat: pageFormat,
        companyName: companyName,
        companyTagline: companyTagline,
        companyAddress: companyAddress,
        companyGstin: companyGstin,
        companyPhone: companyPhone,
        companyEmail: companyEmail,
        bankName: bankName,
        bankAccountNo: bankAccountNo,
        bankIfsc: bankIfsc,
        bankBranch: bankBranch,
        customLogoBytes: customLogoBytes,
        defaultLogoAsset: defaultLogoAsset,
        billTitleOverride: billTitleOverride,
        showLogo: showLogo,
        showBankDetails: showBankDetails,
        showQrCode: showQrCode,
        showTerms: showTerms,
        customTermsText: customTermsText,
      );

  /// Print or preview single tax invoice using native OS print dialog
  static Future<void> printOrPreviewSingleInvoice({
    required ChallanEntry entry,
    Party? party,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
    String? companyName,
    String? companyTagline,
    String? companyAddress,
    String? companyGstin,
    String? companyPhone,
    String? companyEmail,
    String? bankName,
    String? bankAccountNo,
    String? bankIfsc,
    String? bankBranch,
    Uint8List? customLogoBytes,
    String defaultLogoAsset = 'assets/logo/app_logo.png',
    String? billTitleOverride,
    bool showLogo = true,
    bool showBankDetails = true,
    bool showQrCode = true,
    bool showTerms = true,
    String? customTermsText,
  }) =>
      PdfInvoiceBuilder.printOrPreviewSingleInvoice(
        entry: entry,
        party: party,
        pageFormat: pageFormat,
        companyName: companyName,
        companyTagline: companyTagline,
        companyAddress: companyAddress,
        companyGstin: companyGstin,
        companyPhone: companyPhone,
        companyEmail: companyEmail,
        bankName: bankName,
        bankAccountNo: bankAccountNo,
        bankIfsc: bankIfsc,
        bankBranch: bankBranch,
        customLogoBytes: customLogoBytes,
        defaultLogoAsset: defaultLogoAsset,
        billTitleOverride: billTitleOverride,
        showLogo: showLogo,
        showBankDetails: showBankDetails,
        showQrCode: showQrCode,
        showTerms: showTerms,
        customTermsText: customTermsText,
      );

  /// Saves single tax invoice PDF to the user's Documents folder
  static Future<String> saveSingleInvoicePdfToDocuments({
    required ChallanEntry entry,
    Party? party,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
    String? companyName,
    String? companyTagline,
    String? companyAddress,
    String? companyGstin,
    String? companyPhone,
    String? companyEmail,
    String? bankName,
    String? bankAccountNo,
    String? bankIfsc,
    String? bankBranch,
    Uint8List? customLogoBytes,
    String defaultLogoAsset = 'assets/logo/app_logo.png',
    String? billTitleOverride,
    bool showLogo = true,
    bool showBankDetails = true,
    bool showQrCode = true,
    bool showTerms = true,
    String? customTermsText,
  }) =>
      PdfInvoiceBuilder.saveSingleInvoicePdfToDocuments(
        entry: entry,
        party: party,
        pageFormat: pageFormat,
        companyName: companyName,
        companyTagline: companyTagline,
        companyAddress: companyAddress,
        companyGstin: companyGstin,
        companyPhone: companyPhone,
        companyEmail: companyEmail,
        bankName: bankName,
        bankAccountNo: bankAccountNo,
        bankIfsc: bankIfsc,
        bankBranch: bankBranch,
        customLogoBytes: customLogoBytes,
        defaultLogoAsset: defaultLogoAsset,
        billTitleOverride: billTitleOverride,
        showLogo: showLogo,
        showBankDetails: showBankDetails,
        showQrCode: showQrCode,
        showTerms: showTerms,
        customTermsText: customTermsText,
      );

  // =========================================================================
  // EXCEL (.XLSX) GENERATION
  // =========================================================================

  /// Generates and saves a Microsoft Excel (.xlsx) file in Documents folder
  static Future<String> generateAndSaveExcel({
    required List<ChallanEntry> entries,
    String title = 'OM Mavtar Group',
    String filterSummary = 'All Records',
    bool sortAscending = false,
  }) =>
      _generateAndSaveExcelImpl(
        entries: entries,
        title: title,
        filterSummary: filterSummary,
        sortAscending: sortAscending,
      );

  static Future<String> exportAuditLogsToExcel({
    required List<AuditLogEntry> logs,
  }) =>
      _exportAuditLogsToExcelImpl(logs: logs);

  static Future<Uint8List> generateProfitLossPdfData({
    required ProfitLossCalculation calc,
    required String periodLabel,
    String? companyName,
    String? companyTagline,
  }) async {
    final pdf = pw.Document();

    final cName = companyName?.trim().isNotEmpty == true ? companyName!.trim() : 'OM Mavtar Group';
    final cTagline = companyTagline?.trim().isNotEmpty == true ? companyTagline!.trim() : 'Khata Book Desktop';

    final netLabel = calc.isProfit ? 'NET PROFIT (Surplus)' : 'NET LOSS (Deficit)';
    final netColor = calc.isProfit ? PdfColors.green800 : PdfColors.red800;
    final netBgColor = calc.isProfit ? PdfColors.green50 : PdfColors.red50;

    final expenseHeaders = ['#', 'Date', 'Particulars / Description', 'Category', 'Notes', 'Amount (Rs.)'];
    final expenseData = <List<String>>[];
    for (int i = 0; i < calc.expenses.length; i++) {
      final e = calc.expenses[i];
      expenseData.add([
        '${i + 1}',
        Formatters.shortDate(e.date),
        e.particular,
        e.category,
        e.notes.isNotEmpty ? e.notes : '-',
        Formatters.currencyPdf(e.amount),
      ]);
    }
    if (calc.expenses.isNotEmpty) {
      expenseData.add([
        '',
        'TOTAL',
        'Total Operating Expenses (${calc.expenses.length} entries)',
        '',
        '',
        Formatters.currencyPdf(calc.totalExpenses),
      ]);
    }

    final incomeHeaders = ['#', 'Date', 'Particulars / Party', 'Source / Mode', 'Notes', 'Amount (Rs.)'];
    final incomeData = <List<String>>[];
    for (int i = 0; i < calc.incomes.length; i++) {
      final e = calc.incomes[i];
      incomeData.add([
        '${i + 1}',
        Formatters.shortDate(e.date),
        e.particular,
        e.category,
        e.notes.isNotEmpty ? e.notes : '-',
        Formatters.currencyPdf(e.amount),
      ]);
    }
    if (calc.incomes.isNotEmpty) {
      incomeData.add([
        '',
        'TOTAL',
        'Total Revenue & Collections (${calc.incomes.length} entries)',
        '',
        '',
        Formatters.currencyPdf(calc.totalIncome),
      ]);
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        header: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 1)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(cName, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
                  pw.SizedBox(height: 2),
                  pw.Text(cTagline, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  pw.SizedBox(height: 2),
                  pw.Text('NET PROFIT & LOSS FINANCIAL STATEMENT', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.grey900)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Period: $periodLabel', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 2),
                  pw.Text('Date: ${Formatters.date(DateTime.now())}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
                ],
              ),
            ],
          ),
        ),
        footer: (context) => _buildPdfFooter(context),
        build: (context) => [
          pw.SizedBox(height: 10),

          // SUMMARY KPIS (INCOME, EXPENSES, RESULT)
          pw.Row(
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.green50,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: PdfColors.green300),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('TOTAL REVENUE / INCOME', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.green800)),
                      pw.SizedBox(height: 3),
                      pw.Text(Formatters.currencyPdf(calc.totalIncome), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                      pw.Text('${calc.incomes.length} Entries', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.red50,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: PdfColors.red300),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('TOTAL OPERATING EXPENSES', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.red800)),
                      pw.SizedBox(height: 3),
                      pw.Text(Formatters.currencyPdf(calc.totalExpenses), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.red900)),
                      pw.Text('${calc.expenses.length} Entries', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: pw.BoxDecoration(
                    color: netBgColor,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: netColor),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(calc.isProfit ? 'NET PROFIT (SURPLUS)' : 'NET LOSS (DEFICIT)', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: netColor)),
                      pw.SizedBox(height: 3),
                      pw.Text('${calc.isProfit ? '+' : '-'}${Formatters.currencyPdf(calc.netAmount)}', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: netColor)),
                      pw.Text(calc.isProfit ? 'Net Operating Surplus' : 'Net Operating Deficit', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    ],
                  ),
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 14),

          // 1 & 2: SIDE-BY-SIDE EXPENSES (LEFT) & REVENUE / INCOME (RIGHT) TABLES
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.red50,
                        borderRadius: pw.BorderRadius.circular(4),
                        border: pw.Border.all(color: PdfColors.red300),
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('1. OPERATING EXPENSES', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.red900)),
                          pw.Text('Total: ${Formatters.currencyPdf(calc.totalExpenses)}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.red900)),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    if (calc.expenses.isEmpty)
                      pw.Container(
                        padding: const pw.EdgeInsets.all(12),
                        alignment: pw.Alignment.center,
                        child: pw.Text('No operating expenses recorded for this period.', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600)),
                      )
                    else
                      pw.TableHelper.fromTextArray(
                        headers: expenseHeaders,
                        data: expenseData,
                        border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                        headerStyle: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                        headerDecoration: const pw.BoxDecoration(color: PdfColors.red800),
                        cellStyle: const pw.TextStyle(fontSize: 7),
                        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                        cellAlignments: {
                          0: pw.Alignment.center,
                          1: pw.Alignment.centerLeft,
                          2: pw.Alignment.centerLeft,
                          3: pw.Alignment.centerLeft,
                          4: pw.Alignment.centerLeft,
                          5: pw.Alignment.centerRight,
                        },
                      ),
                  ],
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.green50,
                        borderRadius: pw.BorderRadius.circular(4),
                        border: pw.Border.all(color: PdfColors.green300),
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('2. REVENUE & COLLECTIONS', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                          pw.Text('Total: ${Formatters.currencyPdf(calc.totalIncome)}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    if (calc.incomes.isEmpty)
                      pw.Container(
                        padding: const pw.EdgeInsets.all(12),
                        alignment: pw.Alignment.center,
                        child: pw.Text('No revenue or collections recorded for this period.', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600)),
                      )
                    else
                      pw.TableHelper.fromTextArray(
                        headers: incomeHeaders,
                        data: incomeData,
                        border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                        headerStyle: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                        headerDecoration: const pw.BoxDecoration(color: PdfColors.green800),
                        cellStyle: const pw.TextStyle(fontSize: 7),
                        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                        cellAlignments: {
                          0: pw.Alignment.center,
                          1: pw.Alignment.centerLeft,
                          2: pw.Alignment.centerLeft,
                          3: pw.Alignment.centerLeft,
                          4: pw.Alignment.centerLeft,
                          5: pw.Alignment.centerRight,
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 18),

          // 3. FINAL FINANCIAL CONCLUSION BOX
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: netBgColor,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: netColor, width: 1.5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('3. FINANCIAL CONCLUSION', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: netColor)),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: pw.BoxDecoration(color: netColor, borderRadius: pw.BorderRadius.circular(4)),
                      child: pw.Text(netLabel, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                    ),
                  ],
                ),
                pw.SizedBox(height: 6),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Total Operational Revenue:', style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey800)),
                    pw.Text(Formatters.currencyPdf(calc.totalIncome), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                  ],
                ),
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Less Total Operating Costs:', style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey800)),
                    pw.Text('- ${Formatters.currencyPdf(calc.totalExpenses)}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.red900)),
                  ],
                ),
                pw.Container(margin: const pw.EdgeInsets.symmetric(vertical: 4), height: 1, color: netColor),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('NET FINANCIAL BALANCE:', style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: netColor)),
                    pw.Text('${calc.isProfit ? '+' : '-'}${Formatters.currencyPdf(calc.netAmount)}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: netColor)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return await pdf.save();
  }

  /// Generates and exports Net Profit & Loss PDF to application documents directory
  static Future<String> exportProfitLossPdf({
    required ProfitLossCalculation calc,
    required String periodLabel,
    String? companyName,
    String? companyTagline,
  }) async {
    final bytes = await generateProfitLossPdfData(
      calc: calc,
      periodLabel: periodLabel,
      companyName: companyName,
      companyTagline: companyTagline,
    );

    final dir = await getApplicationDocumentsDirectory();
    final filename =
        'OM_Mavtar_Profit_Loss_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes);
    return file.path;
  }

  /// Generates and shares a clean tabular PDF for any tab (Parties, Categories, Recycle Bin, etc.).
  static Future<void> shareGenericTablePdf({
    required String title,
    required String subtitle,
    required List<String> headers,
    required List<List<String>> rows,
    required String filename,
    String? companyName,
    String? companyTagline,
    bool landscape = false,
  }) async {
    final pdf = pw.Document();
    final cName = (companyName != null && companyName.isNotEmpty)
        ? companyName
        : 'OM MAVTAR GROUP';
    final cTagline = (companyTagline != null && companyTagline.isNotEmpty)
        ? companyTagline
        : 'Khata Book Ledger & Billing';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 1)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(cName, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
                  pw.Text(cTagline, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                  pw.SizedBox(height: 2),
                  pw.Text(title, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.grey900)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(subtitle, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800)),
                  pw.Text('Date: ${Formatters.date(DateTime.now())}', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600)),
                ],
              ),
            ],
          ),
        ),
        footer: (context) => _buildPdfFooter(context),
        build: (context) => [
          pw.SizedBox(height: 12),
          if (rows.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              alignment: pw.Alignment.center,
              child: pw.Text('No records available.', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: headers,
              data: rows,
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.teal700),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            ),
        ],
      ),
    );

    final bytes = await pdf.save();
    if (Platform.isMacOS) {
      final dir = await getApplicationDocumentsDirectory();
      final safeName = filename.endsWith('.pdf') ? filename : '$filename.pdf';
      final file = File('${dir.path}/$safeName');
      await file.writeAsBytes(bytes);
      await Process.run('open', [file.path]);
      return;
    }
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }

  /// Generates a 2-column side-by-side Cash Book (Green = Cash In | Red = Cash Out) PDF
  static Future<Uint8List> generateCashBookPdfData({
    required List<CashBookEntry> inEntries,
    required List<CashBookEntry> outEntries,
    required double totalIn,
    required double totalOut,
    required double balance,
    required double alertLimit,
    required bool isLowBalance,
    String companyName = 'OM Mavtar Group',
    String companyTagline = 'Khata Book Desktop',
    String filterLabel = 'All Entries',
  }) async {
    final pdf = pw.Document();
    final maxRows = inEntries.length > outEntries.length
        ? inEntries.length
        : outEntries.length;

    final tableRows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          _cbCell('Date', bold: true, color: PdfColors.green900),
          _cbCell('Description (Cash In)', bold: true, color: PdfColors.green900),
          _cbCell('Amount', bold: true, alignRight: true, color: PdfColors.green900),
          _cbCell('Date', bold: true, color: PdfColors.red900),
          _cbCell('Description (Cash Out)', bold: true, color: PdfColors.red900),
          _cbCell('Amount', bold: true, alignRight: true, color: PdfColors.red900),
        ],
      ),
    ];

    for (int i = 0; i < maxRows; i++) {
      final inItem = i < inEntries.length ? inEntries[i] : null;
      final outItem = i < outEntries.length ? outEntries[i] : null;
      tableRows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: i.isOdd ? PdfColors.grey50 : PdfColors.white,
          ),
          children: [
            _cbCell(inItem != null ? Formatters.shortDate(inItem.date) : ''),
            _cbCell(inItem != null ? inItem.description : ''),
            _cbCell(
              inItem != null ? Formatters.currencyPdf(inItem.amount) : '',
              alignRight: true,
              bold: inItem != null,
              color: PdfColors.green800,
            ),
            _cbCell(outItem != null ? Formatters.shortDate(outItem.date) : ''),
            _cbCell(outItem != null ? outItem.description : ''),
            _cbCell(
              outItem != null ? Formatters.currencyPdf(outItem.amount) : '',
              alignRight: true,
              bold: outItem != null,
              color: PdfColors.red800,
            ),
          ],
        ),
      );
    }

    // Totals row matching the two-column notebook layout
    tableRows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey100),
        children: [
          _cbCell('TOTAL IN', bold: true, color: PdfColors.green900),
          _cbCell('${inEntries.length} entries', color: PdfColors.grey700),
          _cbCell(
            Formatters.currencyPdf(totalIn),
            bold: true,
            alignRight: true,
            color: PdfColors.green900,
          ),
          _cbCell('TOTAL OUT', bold: true, color: PdfColors.red900),
          _cbCell('${outEntries.length} entries', color: PdfColors.grey700),
          _cbCell(
            Formatters.currencyPdf(totalOut),
            bold: true,
            alignRight: true,
            color: PdfColors.red900,
          ),
        ],
      ),
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 10),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.teal700, width: 1.5),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    companyName,
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.teal900,
                    ),
                  ),
                  pw.Text(
                    'CASH BOOK (GREEN IN | RED OUT) - $companyTagline',
                    style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Filter: $filterLabel',
                    style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text(
                    'Generated: ${Formatters.date(DateTime.now())}',
                    style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
                  ),
                ],
              ),
            ],
          ),
        ),
        footer: (context) => _buildPdfFooter(context),
        build: (context) => [
          pw.SizedBox(height: 10),
          pw.Row(
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.green50,
                    border: pw.Border.all(color: PdfColors.green400),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('TOTAL CASH IN (GREEN)', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                      pw.Text(Formatters.currencyPdf(totalIn), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.red50,
                    border: pw.Border.all(color: PdfColors.red400),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('TOTAL CASH OUT (RED)', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.red900)),
                      pw.Text(Formatters.currencyPdf(totalOut), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.red800)),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: isLowBalance ? PdfColors.red100 : PdfColors.green100,
                    border: pw.Border.all(
                      color: isLowBalance ? PdfColors.red700 : PdfColors.green700,
                      width: 1.4,
                    ),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        isLowBalance ? 'TOTAL BALANCE (LOW ALERT!)' : 'TOTAL BALANCE (IN HAND)',
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                          color: isLowBalance ? PdfColors.red900 : PdfColors.green900,
                        ),
                      ),
                      pw.Text(
                        Formatters.currencyPdf(balance),
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                          color: isLowBalance ? PdfColors.red900 : PdfColors.green900,
                        ),
                      ),
                      if (alertLimit > 0)
                        pw.Text(
                          'Alert Limit: ${Formatters.currencyPdf(alertLimit)}',
                          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.6),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.3),
              1: pw.FlexColumnWidth(2.6),
              2: pw.FlexColumnWidth(1.5),
              3: pw.FlexColumnWidth(1.3),
              4: pw.FlexColumnWidth(2.6),
              5: pw.FlexColumnWidth(1.5),
            },
            children: tableRows,
          ),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _cbCell(
    String text, {
    bool bold = false,
    bool alignRight = false,
    PdfColor color = PdfColors.black,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: pw.Text(
        text,
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color,
        ),
      ),
    );
  }

  // =========================================================================
  // PAYMENT RECEIVE REGISTER (EXCEL & PDF)
  // =========================================================================

  static Future<String> generatePaymentReceiveExcel({
    required List<PaymentReceiveEntry> entries,
    String title = 'OM Mavtar Group',
  }) async {
    final excel = Excel.createExcel();
    final sheet = excel[excel.getDefaultSheet() ?? 'Payment Receive'];
    sheet.appendRow([
      TextCellValue(title),
      TextCellValue('Payment Receive Register'),
      TextCellValue('Generated: ${Formatters.date(DateTime.now())}'),
    ]);
    sheet.appendRow([TextCellValue('')]);
    sheet.appendRow([
      TextCellValue('Mode'),
      TextCellValue('Aavel Date'),
      TextCellValue('Chq No.'),
      TextCellValue('Bank Name'),
      TextCellValue('Party Name'),
      TextCellValue('GST Bill No.'),
      TextCellValue('Bill Amt'),
      TextCellValue('Dis %'),
      TextCellValue('Dis. Amt'),
      TextCellValue('After Dis'),
      TextCellValue('Gai Date'),
      TextCellValue('Gai Chq No.'),
      TextCellValue('Gai Bank'),
      TextCellValue('GST +5%'),
      TextCellValue('GST Amt'),
      TextCellValue('Firm'),
      TextCellValue('Notes'),
    ]);

    double totalBill = 0, totalDis5 = 0, totalDisNet = 0, totalGst5 = 0, totalGst = 0;
    for (final e in entries) {
      final disNet = e.billAmount - e.discountAmount;
      totalBill += e.billAmount;
      totalDis5 += e.discountAmount;
      totalDisNet += disNet;
      totalGst5 += e.gstFivePctAmount;
      totalGst += e.gstTotalAmount;
      sheet.appendRow([
        TextCellValue(e.isCash ? 'CASH' : 'CHEQUE'),
        TextCellValue(Formatters.shortDate(e.aavelDate)),
        TextCellValue(e.aavelChqNo),
        TextCellValue(e.aavelBankName),
        TextCellValue(e.partyName),
        TextCellValue(e.gstBillNo),
        DoubleCellValue(e.billAmount),
        DoubleCellValue(e.discountPct),
        DoubleCellValue(e.discountAmount),
        DoubleCellValue(disNet),
        TextCellValue(e.gaiDate != null ? Formatters.shortDate(e.gaiDate!) : ''),
        TextCellValue(e.gaiChqNo),
        TextCellValue(e.gaiBankName),
        DoubleCellValue(e.gstFivePctAmount),
        DoubleCellValue(e.gstTotalAmount),
        TextCellValue(e.firmName),
        TextCellValue(e.notes),
      ]);
    }
    sheet.appendRow([
      TextCellValue('TOTAL'),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      DoubleCellValue(totalBill),
      TextCellValue(''),
      DoubleCellValue(totalDis5),
      DoubleCellValue(totalDisNet),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      DoubleCellValue(totalGst5),
      DoubleCellValue(totalGst),
      TextCellValue(''),
      TextCellValue(''),
    ]);

    final dir = await getApplicationDocumentsDirectory();
    final filename =
        'OM_Mavtar_Payment_Receive_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    final file = File('${dir.path}/$filename');
    final bytes = excel.save();
    if (bytes != null) {
      await file.writeAsBytes(bytes);
    }
    return file.path;
  }

  static Future<Uint8List> generatePaymentReceivePdfData({
    required List<PaymentReceiveEntry> entries,
    String companyName = 'OM Mavtar Group',
    String filterLabel = 'All Records',
  }) async {
    final pdf = pw.Document();
    double totalBill = 0, totalDis5 = 0, totalDisNet = 0, totalGst5 = 0, totalGst = 0;
    for (final e in entries) {
      totalBill += e.billAmount;
      totalDis5 += e.discountAmount;
      totalDisNet += (e.billAmount - e.discountAmount);
      totalGst5 += e.gstFivePctAmount;
      totalGst += e.gstTotalAmount;
    }

    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey300),
        children: [
          _cbCell('Mode', bold: true),
          _cbCell('Aavel Date', bold: true),
          _cbCell('Chq/Bank', bold: true),
          _cbCell('Party', bold: true),
          _cbCell('Bill No.', bold: true),
          _cbCell('Bill Amt', bold: true, alignRight: true),
          _cbCell('Dis. Amt', bold: true, alignRight: true),
          _cbCell('After Dis', bold: true, alignRight: true),
          _cbCell('Gai Date/Chq', bold: true),
          _cbCell('GST +5%', bold: true, alignRight: true),
          _cbCell('GST Amt', bold: true, alignRight: true),
          _cbCell('Firm', bold: true),
        ],
      ),
    ];

    for (final e in entries) {
      final disNet = e.billAmount - e.discountAmount;
      final chqBank = [e.aavelChqNo, e.aavelBankName].where((s) => s.isNotEmpty).join(' ');
      final gaiInfo = [
        if (e.gaiDate != null) Formatters.shortDate(e.gaiDate!),
        e.gaiChqNo,
        e.gaiBankName,
      ].where((s) => s.isNotEmpty).join(' ');
      rows.add(
        pw.TableRow(
          children: [
            _cbCell(e.isCash ? 'CASH' : 'CHQ'),
            _cbCell(Formatters.shortDate(e.aavelDate)),
            _cbCell(chqBank.isEmpty ? '-' : chqBank),
            _cbCell(e.partyName),
            _cbCell(e.gstBillNo.isEmpty ? '-' : e.gstBillNo),
            _cbCell(Formatters.currencyPdf(e.billAmount), alignRight: true),
            _cbCell(Formatters.currencyPdf(e.discountAmount, showDecimals: true), alignRight: true),
            _cbCell(Formatters.currencyPdf(disNet, showDecimals: true), alignRight: true),
            _cbCell(gaiInfo.isEmpty ? '-' : gaiInfo),
            _cbCell(Formatters.currencyPdf(e.gstFivePctAmount, showDecimals: true), alignRight: true),
            _cbCell(Formatters.currencyPdf(e.gstTotalAmount, showDecimals: true), bold: true, alignRight: true),
            _cbCell(e.firmName),
          ],
        ),
      );
    }

    rows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          _cbCell('TOTAL', bold: true),
          _cbCell('${entries.length}'),
          _cbCell(''),
          _cbCell(''),
          _cbCell(''),
          _cbCell(Formatters.currencyPdf(totalBill), bold: true, alignRight: true),
          _cbCell(Formatters.currencyPdf(totalDis5, showDecimals: true), bold: true, alignRight: true),
          _cbCell(Formatters.currencyPdf(totalDisNet, showDecimals: true), bold: true, alignRight: true),
          _cbCell(''),
          _cbCell(Formatters.currencyPdf(totalGst5, showDecimals: true), bold: true, alignRight: true),
          _cbCell(Formatters.currencyPdf(totalGst, showDecimals: true), bold: true, alignRight: true),
          _cbCell(''),
        ],
      ),
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(18),
        build: (_) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    companyName,
                    style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text(
                    'Payment Receive Register ($filterLabel)',
                    style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                  ),
                ],
              ),
              pw.Text(
                'Generated: ${Formatters.date(DateTime.now())}',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            children: rows,
          ),
        ],
      ),
    );
    return pdf.save();
  }
}
