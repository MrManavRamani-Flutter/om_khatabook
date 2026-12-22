part of 'export_service.dart';

Future<String> _generateAndSaveExcelImpl({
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
        TextCellValue(ExportService.formatDesignSummary(c)),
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

pw.Widget _buildPdfHeader(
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

String _pdfSafe(String text) {
    return text
        .replaceAll('•', '|')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('₹', 'Rs. ')
        .replaceAll(RegExp(r'[^\x20-\x7E\n]'), '');
  }

pw.Widget _buildPdfFooter(pw.Context context) {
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

pw.Widget _buildPdfKpiSummary({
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

pw.Widget _buildPdfKpiItem(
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

pw.Widget _buildPdfTable(List<ChallanEntry> entries) {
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
              cellText(ExportService.formatDesignSummary(c)),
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
Future<String> _exportAuditLogsToExcelImpl({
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
