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
import '../providers/challan_provider.dart';
import '../utils/formatters.dart';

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
  }) async {
    final pdf = pw.Document();
    final isA5 = pageFormat == PdfPageFormat.a5;

    // Load logo image if available
    pw.MemoryImage? logoImage;
    if (showLogo) {
      if (customLogoBytes != null && customLogoBytes.isNotEmpty) {
        try {
          logoImage = pw.MemoryImage(customLogoBytes);
        } catch (e) {
          debugPrint('Custom logo image parse error: $e');
        }
      }
      if (logoImage == null) {
        try {
          final logoAsset = await rootBundle.load(defaultLogoAsset);
          logoImage = pw.MemoryImage(logoAsset.buffer.asUint8List());
        } catch (e) {
          debugPrint('Default logo asset load error: $e');
        }
      }
    }

    final cName = (companyName != null && companyName.isNotEmpty)
        ? companyName
        : 'OM MAVTAR GROUP';
    final cAddress = companyAddress ?? 'Ring Road, Surat, Gujarat - 395002';
    final cGstin = companyGstin ?? '24AAAFO8899M1Z3';
    final cPhone = companyPhone ?? '+91 98250 12345';

    final bBankName = bankName ?? 'State Bank of India';
    final bAccount = bankAccountNo ?? '39820011002233';
    final bIfsc = bankIfsc ?? 'SBIN0001234';
    final bBranch = bankBranch ?? 'Ring Road Branch, Surat';

    final buyerName = (party != null && party.name.isNotEmpty)
        ? party.name
        : entry.partyName;
    final buyerAddress = (party != null && party.address.isNotEmpty)
        ? party.address
        : 'Ring Road, Surat, Gujarat';
    final buyerPhone = (party != null && party.phone.isNotEmpty)
        ? party.phone
        : '-';
    final buyerGstin = (party != null && party.gstNumber.isNotEmpty)
        ? party.gstNumber
        : 'URP (Unregistered)';

    final baseAmount =
        entry.finalAmount > 0 ? entry.finalAmount : entry.challanAmount;
    final gstAmount = entry.gstAmount;
    final hasGst = gstAmount > 0 || entry.gstBillNo.isNotEmpty;

    // Detect whether entry.finalAmount already includes GST (new entries)
    // vs pre-GST amount (legacy entries saved before GST auto-addition).
    final netAfterDiscount =
        (entry.challanAmount - entry.discountAmount).clamp(0.0, double.infinity);
    final finalAlreadyIncludesGst = hasGst &&
        gstAmount > 0 &&
        entry.finalAmount > gstAmount &&
        (entry.challanAmount <= 0 || entry.finalAmount > netAfterDiscount + 0.5) &&
        (entry.challanAmount > 0
            ? (entry.finalAmount - (netAfterDiscount + gstAmount)).abs() <
                (entry.finalAmount - netAfterDiscount).abs()
            : false);

    final taxableValue = finalAlreadyIncludesGst
        ? (entry.finalAmount - gstAmount).clamp(0.0, double.infinity)
        : baseAmount;

    // Determine GST rate %
    double effectiveGstRate = 0.0;
    if (taxableValue > 0 && gstAmount > 0) {
      effectiveGstRate = (gstAmount / taxableValue) * 100.0;
    }

    final totalInvoiceAmount = finalAlreadyIncludesGst
        ? entry.finalAmount
        : taxableValue + (hasGst ? gstAmount : 0.0);
    final paidAmount = entry.paidAmount;
    final remainingDue =
        (totalInvoiceAmount - paidAmount).clamp(0.0, double.infinity);
    final amountInWords = Formatters.numberToWords(totalInvoiceAmount);
    final invoiceNumber = entry.gstBillNo.isNotEmpty
        ? entry.gstBillNo
        : 'INV-${entry.challanNo}';

    // Real QR Code data string for verification
    final qrData =
        'GSTIN:$cGstin|INV:$invoiceNumber|DATE:${Formatters.shortDate(entry.date)}|VAL:${totalInvoiceAmount.toStringAsFixed(2)}|TAX:${gstAmount.toStringAsFixed(2)}|BUYER:${buyerGstin.startsWith('URP') ? 'URP' : buyerGstin}';

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: isA5
            ? const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12)
            : const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        build: (pw.Context context) {
          final fBase = isA5 ? 7.0 : 8.5;
          final fSmall = isA5 ? 6.2 : 7.5;
          final fTitle = isA5 ? 10.5 : 13.0;
          final pad = isA5
              ? const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4)
              : const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 6);
          final borderSide = pw.BorderSide(
            color: PdfColors.grey700,
            width: isA5 ? 0.6 : 0.8,
          );
          final softBorderSide = pw.BorderSide(
            color: PdfColors.grey400,
            width: isA5 ? 0.45 : 0.6,
          );

          final billTitle = (billTitleOverride != null && billTitleOverride.trim().isNotEmpty)
              ? billTitleOverride.trim().toUpperCase()
              : (hasGst
                  ? 'TAX INVOICE / DELIVERY CHALLAN'
                  : 'DELIVERY CHALLAN / BILL');
          final statusText = entry.isPartiallyPaid
              ? 'PARTIALLY PAID'
              : (entry.isFullyPaid
                  ? 'FULLY PAID'
                  : (entry.paymentOption == PaymentOption.cash
                      ? 'UNPAID / DUE'
                      : 'CHEQUE: ${entry.chequeDetails?.status.label.toUpperCase() ?? "PENDING"}'));

          final designDisplay =
              entry.designNo.trim().isNotEmpty ? entry.designNo : '-';
          final descDisplay =
              entry.description.trim().isNotEmpty ? entry.description : '-';
          final totalQty = entry.items.length > 1
              ? entry.effectiveItems.fold<double>(0.0, (s, it) => s + it.qty)
              : entry.qty;
          final qtyDisplay = totalQty > 0
              ? (totalQty % 1 == 0
                  ? totalQty.toStringAsFixed(0)
                  : totalQty.toStringAsFixed(2))
              : '-';
          final rateDisplay = entry.rate > 0
              ? Formatters.currencyPdf(entry.rate)
              : '-';
          final discPct = entry.discountPercent > 0
              ? entry.discountPercent
              : (entry.discountAmount > 0 && entry.challanAmount > 0
                  ? (entry.discountAmount / entry.challanAmount) * 100.0
                  : 0.0);
          final discPctStr = discPct > 0
              ? '${discPct.toStringAsFixed(discPct % 1 == 0 ? 0 : 1)}%'
              : '0%';
          final gstPctStr = effectiveGstRate > 0
              ? '${effectiveGstRate.toStringAsFixed(effectiveGstRate % 1 == 0 ? 0 : 1)}%'
              : '0%';

          pw.Widget kvLine(String label, String val, {bool boldVal = false}) {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2),
              child: pw.RichText(
                text: pw.TextSpan(
                  style: pw.TextStyle(fontSize: fBase, color: PdfColors.grey900),
                  children: [
                    pw.TextSpan(
                      text: '$label ',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.TextSpan(
                      text: val,
                      style: pw.TextStyle(
                        fontWeight: boldVal
                            ? pw.FontWeight.bold
                            : pw.FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          pw.Widget twoColRow(pw.Widget left, pw.Widget right) {
            return pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border(bottom: borderSide),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(child: pw.Padding(padding: pad, child: left)),
                  pw.Container(
                    width: 0.7,
                    color: PdfColors.grey700,
                  ),
                  pw.Expanded(child: pw.Padding(padding: pad, child: right)),
                ],
              ),
            );
          }

          pw.Widget calcRow(
            String label,
            String val, {
            bool bold = false,
            PdfColor? bg,
          }) {
            return pw.Container(
              decoration: pw.BoxDecoration(
                color: bg,
                border: pw.Border(top: softBorderSide),
              ),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Padding(
                      padding: pw.EdgeInsets.symmetric(
                        horizontal: isA5 ? 6 : 9,
                        vertical: isA5 ? 3 : 4.5,
                      ),
                      child: pw.Text(
                        label,
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontSize: bold ? fBase + 0.5 : fBase,
                          fontWeight: bold
                              ? pw.FontWeight.bold
                              : pw.FontWeight.normal,
                          color: bold ? PdfColors.grey900 : PdfColors.grey700,
                        ),
                      ),
                    ),
                  ),
                  pw.Container(
                    width: isA5 ? 76 : 108,
                    padding: pw.EdgeInsets.symmetric(
                      horizontal: isA5 ? 6 : 9,
                      vertical: isA5 ? 3 : 4.5,
                    ),
                    decoration: pw.BoxDecoration(
                      border: pw.Border(left: softBorderSide),
                    ),
                    child: pw.Text(
                      val,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontSize: bold ? fBase + 0.8 : fBase,
                        fontWeight: bold
                            ? pw.FontWeight.bold
                            : pw.FontWeight.normal,
                        color: bold ? PdfColors.teal900 : PdfColors.grey900,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: PdfColors.grey800,
                width: isA5 ? 0.75 : 1.0,
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // 1. TITLE BANNER
                pw.Container(
                  padding: pw.EdgeInsets.symmetric(
                    horizontal: isA5 ? 8 : 12,
                    vertical: isA5 ? 5 : 8,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey200,
                    border: pw.Border(bottom: borderSide),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        billTitle,
                        style: pw.TextStyle(
                          fontSize: fTitle,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.teal900,
                        ),
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(
                            color: PdfColors.grey700,
                            width: 0.6,
                          ),
                          borderRadius: pw.BorderRadius.circular(3),
                        ),
                        child: pw.Text(
                          statusText,
                          style: pw.TextStyle(
                            fontSize: fSmall,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. DATE & CHALLAN / GST BILL NO.
                twoColRow(
                  kvLine(
                    'Date of Challan:',
                    Formatters.date(entry.date),
                    boldVal: true,
                  ),
                  kvLine(
                    entry.gstBillNo.trim().isNotEmpty
                        ? 'Challan / GST Bill No.:'
                        : 'Challan No.:',
                    entry.gstBillNo.trim().isNotEmpty
                        ? '#${entry.challanNo} (${entry.gstBillNo})'
                        : '#${entry.challanNo}',
                    boldVal: true,
                  ),
                ),

                // 3. SUPPLIER | PURCHASER
                twoColRow(
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (logoImage != null) ...[
                        pw.Container(
                          width: isA5 ? 26 : 36,
                          height: isA5 ? 26 : 36,
                          child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                        ),
                        pw.SizedBox(width: 6),
                      ],
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            kvLine("Supplier's GSTIN:", cGstin),
                            kvLine("Supplier's Name:", cName, boldVal: true),
                            kvLine('Address:', cAddress),
                            kvLine('Telephone No.:', cPhone),
                          ],
                        ),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      kvLine("Purchaser's GSTIN:", buyerGstin),
                      kvLine("Purchaser's Name:", 'M/s $buyerName', boldVal: true),
                      kvLine('Address:', buyerAddress),
                      kvLine('Telephone No.:', buyerPhone),
                    ],
                  ),
                ),

                // 4. DUE DATE & MODE OF PAYMENT
                twoColRow(
                  kvLine(
                    'Due Date:',
                    entry.paymentDueDate != null
                        ? '${Formatters.date(entry.paymentDueDate!)} (${entry.paymentDueCountdownText})'
                        : (entry.isFullyPaid ? 'Settled' : 'Not Set'),
                    boldVal: true,
                  ),
                  kvLine(
                    'Mode of Payment:',
                    entry.paymentOption == PaymentOption.cash
                        ? 'Cash ($statusText)'
                        : 'Cheque${entry.chequeDetails != null ? ' - ${entry.chequeDetails!.bankName} (#${entry.chequeDetails!.chequeNo})' : ''}',
                    boldVal: true,
                  ),
                ),

                // 5. NOTES (IF ANY)
                if (entry.notes.trim().isNotEmpty)
                  pw.Container(
                    padding: pad,
                    decoration: pw.BoxDecoration(
                      border: pw.Border(bottom: borderSide),
                    ),
                    child: kvLine('Additional Info / Notes:', entry.notes),
                  ),

                // 6. 9-COLUMN PARTICULARS TABLE (ALL DATA)
                pw.Table(
                  border: pw.TableBorder(
                    horizontalInside: softBorderSide,
                    verticalInside: softBorderSide,
                  ),
                  columnWidths: isA5
                      ? const {
                          0: pw.FixedColumnWidth(32),
                          1: pw.FixedColumnWidth(36),
                          2: pw.FlexColumnWidth(2.6),
                          3: pw.FixedColumnWidth(24),
                          4: pw.FixedColumnWidth(36),
                          5: pw.FixedColumnWidth(44),
                          6: pw.FixedColumnWidth(38),
                          7: pw.FixedColumnWidth(38),
                          8: pw.FixedColumnWidth(50),
                        }
                      : const {
                          0: pw.FixedColumnWidth(44),
                          1: pw.FixedColumnWidth(52),
                          2: pw.FlexColumnWidth(2.8),
                          3: pw.FixedColumnWidth(34),
                          4: pw.FixedColumnWidth(50),
                          5: pw.FixedColumnWidth(64),
                          6: pw.FixedColumnWidth(54),
                          7: pw.FixedColumnWidth(54),
                          8: pw.FixedColumnWidth(68),
                        },
                  children: [
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                      children: [
                        _pdfCell('Ch. #', fSmall, bold: true, isA5: isA5),
                        _pdfCell('Design', fSmall, bold: true, isA5: isA5),
                        _pdfCell('Description / Size', fSmall, bold: true, isA5: isA5),
                        _pdfCell('Qty', fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                        _pdfCell('Rate', fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                        _pdfCell('Challan', fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                        _pdfCell('Disc.', fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                        _pdfCell('GST', fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                        _pdfCell('Final Amt', fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                      ],
                    ),
                    if (entry.items.length <= 1)
                      pw.TableRow(
                        children: [
                          _pdfCell('#${entry.challanNo}', fSmall, bold: true, isA5: isA5),
                          _pdfCell(designDisplay, fSmall, bold: true, isA5: isA5),
                          _pdfCell(descDisplay, fSmall, isA5: isA5),
                          _pdfCell(qtyDisplay, fSmall, align: pw.TextAlign.right, isA5: isA5),
                          _pdfCell(rateDisplay, fSmall, align: pw.TextAlign.right, isA5: isA5),
                          _pdfCell(Formatters.currencyPdf(entry.challanAmount), fSmall, align: pw.TextAlign.right, isA5: isA5),
                          _pdfCell(entry.discountAmount > 0 ? '-${Formatters.currencyPdf(entry.discountAmount)}' : 'Rs. 0', fSmall, align: pw.TextAlign.right, isA5: isA5),
                          _pdfCell(gstAmount > 0 ? '+${Formatters.currencyPdf(gstAmount)}' : 'Rs. 0', fSmall, align: pw.TextAlign.right, isA5: isA5),
                          _pdfCell(Formatters.currencyPdf(totalInvoiceAmount), fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                        ],
                      )
                    else ...[
                      for (int i = 0; i < entry.effectiveItems.length; i++)
                        pw.TableRow(
                          children: [
                            _pdfCell(
                              i == 0 ? '#${entry.challanNo}' : 'Item ${i + 1}',
                              fSmall,
                              bold: i == 0,
                              isA5: isA5,
                            ),
                            _pdfCell(
                              entry.effectiveItems[i].designNo.trim().isNotEmpty
                                  ? entry.effectiveItems[i].designNo
                                  : '-',
                              fSmall,
                              bold: true,
                              isA5: isA5,
                            ),
                            _pdfCell(
                              entry.effectiveItems[i].description.trim().isNotEmpty
                                  ? entry.effectiveItems[i].description
                                  : '-',
                              fSmall,
                              isA5: isA5,
                            ),
                            _pdfCell(
                              entry.effectiveItems[i].qty > 0
                                  ? (entry.effectiveItems[i].qty % 1 == 0
                                      ? entry.effectiveItems[i].qty.toStringAsFixed(0)
                                      : entry.effectiveItems[i].qty.toStringAsFixed(2))
                                  : '-',
                              fSmall,
                              align: pw.TextAlign.right,
                              isA5: isA5,
                            ),
                            _pdfCell(
                              entry.effectiveItems[i].rate > 0
                                  ? Formatters.currencyPdf(entry.effectiveItems[i].rate)
                                  : '-',
                              fSmall,
                              align: pw.TextAlign.right,
                              isA5: isA5,
                            ),
                            _pdfCell(
                              Formatters.currencyPdf(entry.effectiveItems[i].amount),
                              fSmall,
                              align: pw.TextAlign.right,
                              isA5: isA5,
                            ),
                            _pdfCell('-', fSmall, align: pw.TextAlign.right, isA5: isA5),
                            _pdfCell('-', fSmall, align: pw.TextAlign.right, isA5: isA5),
                            _pdfCell('-', fSmall, align: pw.TextAlign.right, isA5: isA5),
                          ],
                        ),
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                        children: [
                          _pdfCell('TOTAL', fSmall, bold: true, isA5: isA5),
                          _pdfCell('${entry.effectiveItems.length} Items', fSmall, bold: true, isA5: isA5),
                          _pdfCell('-', fSmall, isA5: isA5),
                          _pdfCell(qtyDisplay, fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                          _pdfCell('-', fSmall, align: pw.TextAlign.right, isA5: isA5),
                          _pdfCell(Formatters.currencyPdf(entry.challanAmount), fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                          _pdfCell(entry.discountAmount > 0 ? '-${Formatters.currencyPdf(entry.discountAmount)}' : 'Rs. 0', fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                          _pdfCell(gstAmount > 0 ? '+${Formatters.currencyPdf(gstAmount)}' : 'Rs. 0', fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                          _pdfCell(Formatters.currencyPdf(totalInvoiceAmount), fSmall, bold: true, align: pw.TextAlign.right, isA5: isA5),
                        ],
                      ),
                    ],
                  ],
                ),

                // 7. COMPLETE CALCULATION ROWS
                calcRow(
                  'Challan Amount (Gross):',
                  Formatters.currencyPdf(entry.challanAmount),
                ),
                calcRow(
                  'Less: Discount ($discPctStr):',
                  entry.discountAmount > 0
                      ? '-${Formatters.currencyPdf(entry.discountAmount)}'
                      : 'Rs. 0',
                ),
                calcRow(
                  'After Discount (Taxable Value):',
                  Formatters.currencyPdf(taxableValue),
                ),
                calcRow(
                  entry.gstBillNo.trim().isNotEmpty
                      ? 'Add: GST ($gstPctStr - ${entry.gstBillNo}):'
                      : 'Add: GST ($gstPctStr):',
                  gstAmount > 0
                      ? '+${Formatters.currencyPdf(gstAmount)}'
                      : 'Rs. 0',
                ),
                calcRow(
                  'Final Bill Amount:',
                  Formatters.currencyPdf(totalInvoiceAmount),
                  bold: true,
                  bg: PdfColors.grey200,
                ),
                if (entry.paymentOption == PaymentOption.cash) ...[
                  calcRow(
                    'Cash Received / Paid:',
                    Formatters.currencyPdf(paidAmount),
                  ),
                  calcRow(
                    'Remaining Balance Due:',
                    Formatters.currencyPdf(remainingDue),
                    bold: true,
                  ),
                ] else if (entry.chequeDetails != null)
                  calcRow(
                    'Cheque Amount (${entry.chequeDetails!.status.label}):',
                    Formatters.currencyPdf(entry.chequeDetails!.chequeAmount),
                    bold: true,
                  ),

                // 8. TOTAL AMOUNT IN WORDS
                pw.Container(
                  padding: pad,
                  decoration: pw.BoxDecoration(
                    border: pw.Border(
                      top: borderSide,
                      bottom: borderSide,
                    ),
                  ),
                  child: kvLine(
                    'Total Amount in Words:',
                    amountInWords,
                    boldVal: true,
                  ),
                ),

                // 9. FOOTER: BANK DETAILS, QR & SIGNATURE
                _buildInvoiceFooterGrid(
                  isA5: isA5,
                  companyName: cName,
                  bankName: bBankName,
                  bankAccount: bAccount,
                  bankIfsc: bIfsc,
                  bankBranch: bBranch,
                  qrData: qrData,
                  showBankDetails: showBankDetails,
                  showQrCode: showQrCode,
                  showTerms: showTerms,
                  customTermsText: customTermsText,
                ),
              ],
            ),
          );
        },
      ),
    );

    return await pdf.save();
  }

  static pw.Widget _pdfCell(
    String text,
    double fontSize, {
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
    required bool isA5,
  }) {
    return pw.Padding(
      padding: pw.EdgeInsets.symmetric(
        horizontal: isA5 ? 3 : 5,
        vertical: isA5 ? 3 : 4.5,
      ),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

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
  }) async {
    final bytes = await generateSingleInvoicePdfData(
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

    await Printing.layoutPdf(
      onLayout: (format) async => bytes,
      name: 'Tax_Invoice_${entry.challanNo}.pdf',
    );
  }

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
  }) async {
    final bytes = await generateSingleInvoicePdfData(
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

    final dir = await getApplicationDocumentsDirectory();
    final cleanParty = entry.partyName
        .replaceAll(RegExp(r'[^\w\s]+'), '')
        .replaceAll(' ', '_');
    final filename =
        'Tax_Invoice_${entry.challanNo}_${cleanParty}_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes);
    return file.path;
  }

  // --- SUB-WIDGETS FOR SINGLE-PAGE TAX INVOICE ---

  static pw.Widget _buildInvoiceFooterGrid({
    required bool isA5,
    required String companyName,
    required String bankName,
    required String bankAccount,
    required String bankIfsc,
    required String bankBranch,
    required String qrData,
    bool showBankDetails = true,
    bool showQrCode = true,
    bool showTerms = true,
    String? customTermsText,
  }) {
    final pad = isA5 ? 4.0 : 6.0;
    final labelSize = isA5 ? 6.0 : 7.5;
    final headerSize = isA5 ? 7.0 : 8.5;
    final termsLines = (customTermsText != null && customTermsText.trim().isNotEmpty)
        ? customTermsText
            .trim()
            .split('\n')
            .where((l) => l.trim().isNotEmpty)
            .toList()
        : const [
            '1. Goods once sold will not be taken back.',
            '2. Subject to Surat jurisdiction only.',
          ];

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Left: Bank Details & Terms
        pw.Expanded(
          flex: 3,
          child: pw.Padding(
            padding: pw.EdgeInsets.all(pad),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (showBankDetails) ...[
                  pw.Text(
                    'BANK ACCOUNT DETAILS:',
                    style: pw.TextStyle(
                        fontSize: headerSize,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.teal900),
                  ),
                  pw.SizedBox(height: 1),
                  pw.Text('Bank: $bankName',
                      style: pw.TextStyle(fontSize: labelSize)),
                  pw.Text('A/C No.: $bankAccount',
                      style: pw.TextStyle(
                          fontSize: labelSize, fontWeight: pw.FontWeight.bold)),
                  pw.Text('IFSC: $bankIfsc | Branch: $bankBranch',
                      style: pw.TextStyle(fontSize: labelSize)),
                  if (showTerms) pw.SizedBox(height: isA5 ? 2 : 4),
                ],
                if (showTerms) ...[
                  pw.Text(
                    'TERMS & CONDITIONS:',
                    style: pw.TextStyle(
                        fontSize: headerSize,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.teal900),
                  ),
                  for (final line in termsLines)
                    pw.Text(line,
                        style: pw.TextStyle(
                            fontSize: isA5 ? 5.5 : 7.0,
                            color: PdfColors.grey700)),
                ],
              ],
            ),
          ),
        ),
        if (showQrCode) ...[
          // Vertical Divider
          pw.Container(width: 1, color: PdfColors.grey700),
          // Center: Real QR Code
          pw.Padding(
            padding: pw.EdgeInsets.all(pad),
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: qrData,
                  width: isA5 ? 42 : 56,
                  height: isA5 ? 42 : 56,
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Official GST Verification',
                  style: pw.TextStyle(
                      fontSize: isA5 ? 5.0 : 6.5, color: PdfColors.grey700),
                ),
              ],
            ),
          ),
        ],
        // Vertical Divider
        pw.Container(width: 1, color: PdfColors.grey700),
        // Right: Signatures
        pw.Expanded(
          flex: 2,
          child: pw.Padding(
            padding: pw.EdgeInsets.all(pad),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Customer / Receiver Signature',
                  style: pw.TextStyle(
                      fontSize: labelSize, color: PdfColors.grey700),
                ),
                pw.SizedBox(height: isA5 ? 18 : 28),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'For $companyName',
                      style: pw.TextStyle(
                          fontSize: labelSize, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '[ Authorized Signatory ]',
                      style: pw.TextStyle(
                          fontSize: labelSize,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.teal900),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================================
  // EXCEL (.XLSX) GENERATION
  // =========================================================================

  /// Generates and saves a Microsoft Excel (.xlsx) file in Documents folder
  static Future<String> generateAndSaveExcel({
    required List<ChallanEntry> entries,
    String title = 'OM Mavtar Group',
    String filterSummary = 'All Records',
    bool sortAscending = false,
  }) async {
    final sorted = List<ChallanEntry>.from(entries);
    sorted.sort((a, b) =>
        sortAscending ? a.date.compareTo(b.date) : b.date.compareTo(a.date));

    final excel = Excel.createExcel();
    final Sheet sheet = excel[excel.getDefaultSheet() ?? 'Challan Ledger'];

    // Title Row
    sheet.appendRow([
      TextCellValue(title),
      TextCellValue(''),
      TextCellValue('Challan & Billing Report'),
      TextCellValue(''),
      TextCellValue('Filter: $filterSummary'),
      TextCellValue('Generated: ${Formatters.date(DateTime.now())}'),
    ]);
    sheet.appendRow([TextCellValue('')]); // empty line

    // Table Headers
    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Challan No.'),
      TextCellValue('Party Name'),
      TextCellValue('Design No.'),
      TextCellValue('Challan Amount (INR)'),
      TextCellValue('Discount (INR)'),
      TextCellValue('Final Amount (INR)'),
      TextCellValue('Paid Amount (INR)'),
      TextCellValue('Balance Due (INR)'),
      TextCellValue('GST Bill No.'),
      TextCellValue('GST Amount (INR)'),
      TextCellValue('Payment Option'),
      TextCellValue('Payment Status'),
      TextCellValue('Payment Due Date'),
      TextCellValue('Cheque No.'),
      TextCellValue('Bank Name'),
      TextCellValue('Cheque Date'),
      TextCellValue('Cheque Amount (INR)'),
      TextCellValue('Cheque Clearance'),
      TextCellValue('Notes'),
    ]);

    // Data Rows
    double sumChallan = 0.0;
    double sumDiscount = 0.0;
    double sumFinal = 0.0;
    double sumPaid = 0.0;
    double sumDue = 0.0;
    double sumGst = 0.0;

    for (var c in sorted) {
      sumChallan += c.challanAmount;
      sumDiscount += c.discountAmount;
      sumFinal += c.finalAmount;
      sumPaid += c.paidAmount;
      final due = c.paymentOption == PaymentOption.cash
          ? c.remainingAmount
          : (c.chequeDetails?.status != ChequeStatus.cleared
              ? c.finalAmount
              : 0.0);
      sumDue += due;
      sumGst += c.gstAmount;

      String chkNo = '';
      String chkBank = '';
      String chkDate = '';
      String chkAmt = '';
      String chkStatus = '';

      if (c.paymentOption == PaymentOption.cheque && c.chequeDetails != null) {
        chkNo = c.chequeDetails!.chequeNo;
        chkBank = c.chequeDetails!.bankName;
        chkDate = Formatters.date(c.chequeDetails!.chequeDate);
        chkAmt = c.chequeDetails!.chequeAmount.toStringAsFixed(2);
        chkStatus = c.chequeDetails!.status.label;
      }

      sheet.appendRow([
        TextCellValue(Formatters.date(c.date)),
        TextCellValue(c.challanNo),
        TextCellValue(c.partyName),
        TextCellValue(formatDesignSummary(c)),
        DoubleCellValue(c.challanAmount),
        DoubleCellValue(c.discountAmount),
        DoubleCellValue(c.finalAmount),
        DoubleCellValue(c.paidAmount),
        DoubleCellValue(due),
        TextCellValue(c.gstBillNo.isNotEmpty ? c.gstBillNo : '-'),
        DoubleCellValue(c.gstAmount),
        TextCellValue(c.paymentOption.label),
        TextCellValue(c.statusDisplay),
        TextCellValue(c.paymentDueDate != null ? Formatters.date(c.paymentDueDate!) : '-'),
        TextCellValue(chkNo),
        TextCellValue(chkBank),
        TextCellValue(chkDate),
        TextCellValue(chkAmt),
        TextCellValue(chkStatus),
        TextCellValue(c.notes),
      ]);
    }

    // Total Row
    sheet.appendRow([
      TextCellValue('TOTAL'),
      TextCellValue(''),
      TextCellValue('${sorted.length} Entries'),
      TextCellValue(''), // Design No. (blank for total)
      DoubleCellValue(sumChallan),
      DoubleCellValue(sumDiscount),
      DoubleCellValue(sumFinal),
      DoubleCellValue(sumPaid),
      DoubleCellValue(sumDue),
      TextCellValue(''),
      DoubleCellValue(sumGst),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
    ]);

    final dir = await getApplicationDocumentsDirectory();
    final filename =
        'OM_Mavtar_Challans_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    final file = File('${dir.path}/$filename');

    final fileBytes = excel.save();
    if (fileBytes == null) {
      throw Exception('Failed to encode Excel workbook');
    }
    await file.writeAsBytes(fileBytes);
    return file.path;
  }

  // --- PDF PRIVATE HELPERS FOR MULTI-ROW REPORT ---

  static pw.Widget _buildPdfHeader(
    String title,
    String subtitle,
    String filterSummary,
    pw.Context context,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey300, width: 1),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.teal800,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                subtitle,
                style:
                    const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'Filter: ${_pdfSafe(filterSummary)}',
                style:
                    pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                'Date: ${Formatters.date(DateTime.now())}',
                style:
                    const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _pdfSafe(String text) {
    return text
        .replaceAll('•', '|')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('₹', 'Rs. ')
        .replaceAll(RegExp(r'[^\x20-\x7E\n]'), '');
  }

  static pw.Widget _buildPdfFooter(pw.Context context) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey300, width: 1),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'OM Mavtar Group Khata Book | Confidential Business Statement',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPdfKpiSummary({
    required double totalChallan,
    required double totalFinal,
    required double totalGst,
    required double totalUnpaid,
    required int count,
  }) {
    return pw.Row(
      children: [
        pw.Expanded(
          child: _buildPdfKpiItem(
            'TOTAL ENTRIES',
            '$count',
            headerColor: PdfColors.teal800,
            bgColor: PdfColors.teal50,
            valueColor: PdfColors.teal900,
          ),
        ),
        pw.SizedBox(width: 8),
        pw.Expanded(
          child: _buildPdfKpiItem(
            'CHALLAN GROSS',
            Formatters.currencyPdf(totalChallan),
            headerColor: PdfColors.blueGrey700,
            bgColor: PdfColors.grey100,
            valueColor: PdfColors.blueGrey900,
          ),
        ),
        pw.SizedBox(width: 8),
        pw.Expanded(
          child: _buildPdfKpiItem(
            'FINAL BILLED',
            Formatters.currencyPdf(totalFinal),
            headerColor: PdfColors.teal800,
            bgColor: PdfColors.teal50,
            valueColor: PdfColors.teal900,
          ),
        ),
        pw.SizedBox(width: 8),
        pw.Expanded(
          child: _buildPdfKpiItem(
            'TOTAL GST',
            Formatters.currencyPdf(totalGst),
            headerColor: PdfColors.indigo700,
            bgColor: PdfColors.indigo50,
            valueColor: PdfColors.indigo900,
          ),
        ),
        pw.SizedBox(width: 8),
        pw.Expanded(
          child: _buildPdfKpiItem(
            'UNPAID DUES',
            Formatters.currencyPdf(totalUnpaid),
            headerColor: totalUnpaid > 0 ? PdfColors.red800 : PdfColors.green800,
            bgColor: totalUnpaid > 0 ? PdfColors.red50 : PdfColors.green50,
            valueColor: totalUnpaid > 0 ? PdfColors.red900 : PdfColors.green900,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildPdfKpiItem(
    String label,
    String value, {
    required PdfColor headerColor,
    required PdfColor bgColor,
    required PdfColor valueColor,
  }) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: bgColor,
        borderRadius: pw.BorderRadius.circular(5),
        border: pw.Border.all(color: headerColor, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: pw.BoxDecoration(
              color: headerColor,
              borderRadius: const pw.BorderRadius.vertical(top: pw.Radius.circular(4)),
            ),
            child: pw.Text(
              label,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            child: pw.Text(
              value,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPdfTable(List<ChallanEntry> entries) {
    const headers = [
      'Date',
      'Challan #',
      'Party Name',
      'Design #',
      'Challan Amt',
      'Discount',
      'Final Amt',
      'GST Bill & Amt',
      'Mode',
      'Status / Details',
    ];

    pw.Widget cellText(
      String text, {
      pw.TextAlign align = pw.TextAlign.left,
      PdfColor? color,
      bool bold = false,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        child: pw.Text(
          _pdfSafe(text),
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color ?? PdfColors.grey900,
          ),
        ),
      );
    }

    pw.Widget statusCell(ChallanEntry c) {
      final isCash = c.paymentOption == PaymentOption.cash;
      String badgeText;
      String subText = '';
      PdfColor textColor;
      PdfColor bgColor;

      if (!isCash && c.chequeDetails != null) {
        final st = c.chequeDetails!.status;
        badgeText = st.label.toUpperCase();
        subText = 'Chk #${c.chequeDetails!.chequeNo} (${c.chequeDetails!.bankName})';
        if (st == ChequeStatus.cleared) {
          textColor = PdfColors.green800;
          bgColor = PdfColors.green50;
        } else if (st == ChequeStatus.bounced) {
          textColor = PdfColors.red800;
          bgColor = PdfColors.red50;
        } else {
          textColor = PdfColors.amber900;
          bgColor = PdfColors.amber50;
        }
      } else if (c.isPartiallyPaid) {
        badgeText = 'PARTIAL';
        subText = 'Paid ${Formatters.currencyPdf(c.paidAmount)} | Due ${Formatters.currencyPdf(c.remainingAmount)}';
        textColor = PdfColors.amber900;
        bgColor = PdfColors.amber50;
      } else if (c.isCashPaid) {
        badgeText = 'PAID';
        textColor = PdfColors.green800;
        bgColor = PdfColors.green50;
      } else {
        badgeText = 'UNPAID';
        subText = 'Due ${Formatters.currencyPdf(c.finalAmount)}';
        textColor = PdfColors.red800;
        bgColor = PdfColors.red50;
      }

      if (!c.isFullyPaid && c.paymentDueDate != null) {
        final dueDateStr = 'Due Date: ${Formatters.shortDate(c.paymentDueDate!)}';
        subText = subText.isEmpty ? dueDateStr : '$subText | $dueDateStr';
      }

      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: pw.BoxDecoration(
                color: bgColor,
                borderRadius: pw.BorderRadius.circular(3),
                border: pw.Border.all(color: textColor, width: 0.5),
              ),
              child: pw.Text(
                badgeText,
                style: pw.TextStyle(
                  fontSize: 7,
                  fontWeight: pw.FontWeight.bold,
                  color: textColor,
                ),
              ),
            ),
            if (subText.isNotEmpty) ...[
              pw.SizedBox(height: 2),
              pw.Text(
                _pdfSafe(subText),
                style: pw.TextStyle(fontSize: 7.2, color: textColor),
              ),
            ],
          ],
        ),
      );
    }

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: {
        0: const pw.FixedColumnWidth(52),
        1: const pw.FixedColumnWidth(44),
        2: const pw.FlexColumnWidth(2.0),
        3: const pw.FixedColumnWidth(46),
        4: const pw.FixedColumnWidth(64),
        5: const pw.FixedColumnWidth(54),
        6: const pw.FixedColumnWidth(68),
        7: const pw.FixedColumnWidth(66),
        8: const pw.FixedColumnWidth(38),
        9: const pw.FlexColumnWidth(1.9),
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: PdfColors.teal800),
          children: List.generate(headers.length, (i) {
            final isRight = i == 4 || i == 5 || i == 6;
            final isCenter = i == 8;
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
              child: pw.Text(
                headers[i],
                textAlign: isRight
                    ? pw.TextAlign.right
                    : (isCenter ? pw.TextAlign.center : pw.TextAlign.left),
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
            );
          }),
        ),
        ...List.generate(entries.length, (idx) {
          final c = entries[idx];
          final bg = idx.isEven ? PdfColors.white : PdfColors.grey50;
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: bg),
            children: [
              cellText(Formatters.shortDate(c.date)),
              cellText(c.challanNo, bold: true),
              cellText(c.partyName),
              cellText(formatDesignSummary(c)),
              cellText(Formatters.currencyPdf(c.challanAmount), align: pw.TextAlign.right),
              cellText(
                c.discountAmount > 0 ? Formatters.currencyPdf(c.discountAmount) : '-',
                align: pw.TextAlign.right,
              ),
              cellText(Formatters.currencyPdf(c.finalAmount), align: pw.TextAlign.right, bold: true),
              cellText(
                c.gstBillNo.isNotEmpty
                    ? '${c.gstBillNo}\n${Formatters.currencyPdf(c.gstAmount)}'
                    : '-',
              ),
              cellText(c.paymentOption.label, align: pw.TextAlign.center),
              statusCell(c),
            ],
          );
        }),
      ],
    );
  }

  /// Exports full audit trail history to Microsoft Excel (.xlsx) file
  static Future<String> exportAuditLogsToExcel({
    required List<AuditLogEntry> logs,
  }) async {
    final excel = Excel.createExcel();
    final Sheet sheet = excel[excel.getDefaultSheet() ?? 'Audit Trail'];

    sheet.appendRow([
      TextCellValue('OM Mavtar Group - Audit Trail & Activity Log'),
      TextCellValue(''),
      TextCellValue('Generated: ${Formatters.date(DateTime.now())}'),
      TextCellValue('Total Records: ${logs.length}'),
    ]);
    sheet.appendRow([TextCellValue('')]);

    sheet.appendRow([
      TextCellValue('Timestamp'),
      TextCellValue('Action'),
      TextCellValue('Entity Type'),
      TextCellValue('Entity / Reference'),
      TextCellValue('User Name'),
      TextCellValue('User Role'),
      TextCellValue('Activity Description'),
    ]);

    for (var l in logs) {
      sheet.appendRow([
        TextCellValue(Formatters.dateTime(l.timestamp)),
        TextCellValue(l.action.label),
        TextCellValue(l.entityType.label),
        TextCellValue(l.entityTitle),
        TextCellValue(l.performedBy),
        TextCellValue(l.userRole),
        TextCellValue(l.description),
      ]);
    }

    final dir = await getApplicationDocumentsDirectory();
    final filename =
        'OM_Mavtar_Audit_Trail_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    final file = File('${dir.path}/$filename');
    final bytes = excel.save();
    if (bytes != null) {
      await file.writeAsBytes(bytes);
    }
    return file.path;
  }

  // =========================================================================
  // NET PROFIT & LOSS FINANCIAL STATEMENT PDF EXPORT
  // =========================================================================

  /// Generates a comprehensive Net Profit & Loss Statement PDF with separate Expenses & Income tables and conclusion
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
}
