part of 'export_service.dart';

Future<Uint8List> _generateCashBookPdfDataImpl({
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

pw.Widget _cbCell(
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

Future<String> _generatePaymentReceiveExcelImpl({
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

Future<Uint8List> _generatePaymentReceivePdfDataImpl({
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
