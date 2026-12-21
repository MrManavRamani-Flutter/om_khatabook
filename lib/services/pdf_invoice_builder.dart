import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../utils/formatters.dart';
import '../utils/invoice_calculator.dart';

/// Dedicated builder for Single-Page Commercial GST Tax Invoices & Delivery
/// Challan PDFs (A4 / A5).
class PdfInvoiceBuilder {
  PdfInvoiceBuilder._();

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

    final breakdown = InvoiceCalculator.computeBreakdown(entry);
    final gstAmount = breakdown.gstAmount;
    final hasGst = breakdown.hasGst;
    final taxableValue = breakdown.taxableValue;
    final totalInvoiceAmount = breakdown.finalAmount;
    final paidAmount = breakdown.paidAmount;
    final remainingDue = breakdown.remainingDue;
    final amountInWords = Formatters.numberToWords(totalInvoiceAmount);
    final invoiceNumber = entry.gstBillNo.isNotEmpty
        ? entry.gstBillNo
        : 'INV-${entry.challanNo}';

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

          final billTitle =
              (billTitleOverride != null && billTitleOverride.trim().isNotEmpty)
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
          final totalQty = breakdown.totalQty;
          final qtyDisplay = totalQty > 0
              ? (totalQty % 1 == 0
                  ? totalQty.toStringAsFixed(0)
                  : totalQty.toStringAsFixed(2))
              : '-';
          final rateDisplay =
              entry.rate > 0 ? Formatters.currencyPdf(entry.rate) : '-';
          final discPctStr = breakdown.discountPercentLabel;
          final gstPctStr = breakdown.gstPercentLabel;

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
                        fontWeight:
                            boldVal ? pw.FontWeight.bold : pw.FontWeight.normal,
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
                  pw.Container(width: 0.7, color: PdfColors.grey700),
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
                          fontWeight:
                              bold ? pw.FontWeight.bold : pw.FontWeight.normal,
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
                        fontWeight:
                            bold ? pw.FontWeight.bold : pw.FontWeight.normal,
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

                if (entry.notes.trim().isNotEmpty)
                  pw.Container(
                    padding: pad,
                    decoration: pw.BoxDecoration(
                      border: pw.Border(bottom: borderSide),
                    ),
                    child: kvLine('Additional Info / Notes:', entry.notes),
                  ),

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
    final termsLines =
        (customTermsText != null && customTermsText.trim().isNotEmpty)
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
                      color: PdfColors.teal900,
                    ),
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
                      color: PdfColors.teal900,
                    ),
                  ),
                  for (final line in termsLines)
                    pw.Text(
                      line,
                      style: pw.TextStyle(
                          fontSize: isA5 ? 5.5 : 7.0, color: PdfColors.grey700),
                    ),
                ],
              ],
            ),
          ),
        ),
        if (showQrCode) ...[
          pw.Container(width: 1, color: PdfColors.grey700),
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
        pw.Container(width: 1, color: PdfColors.grey700),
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
                        color: PdfColors.teal900,
                      ),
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
}

