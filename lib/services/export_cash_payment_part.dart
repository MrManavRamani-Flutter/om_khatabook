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
  double fontSize = 8.5,
}) {
  final safe = text.replaceAll('•', '|').replaceAll('₹', 'Rs.');
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
    child: pw.Text(
      safe,
      textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
      style: pw.TextStyle(
        fontSize: fontSize,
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
    TextCellValue('Received Date'),
    TextCellValue('Received Chq No.'),
    TextCellValue('Received Bank'),
    TextCellValue('Received Chq Amt'),
    TextCellValue('Party Name'),
    TextCellValue('Challan #s'),
    TextCellValue('GST Bill No.'),
    TextCellValue('Bill Amt'),
    TextCellValue('Dis %'),
    TextCellValue('Dis. Amt'),
    TextCellValue('After Dis'),
    TextCellValue('Deposit Date'),
    TextCellValue('Deposit Chq No.'),
    TextCellValue('Deposit Bank'),
    TextCellValue('GST +5%'),
    TextCellValue('With GST'),
    TextCellValue('TDS (-1%)'),
    TextCellValue('Final Amt'),
    TextCellValue('Firm'),
    TextCellValue('Notes'),
  ]);

  double totalChqAmt = 0, totalBill = 0, totalDis5 = 0, totalDisNet = 0, totalGst5 = 0, totalGst = 0, totalTds = 0, totalFinal = 0;
  for (final e in entries) {
    final disNet = e.billAmount - e.discountAmount;
    totalChqAmt += e.aavelChqAmount;
    totalBill += e.billAmount;
    totalDis5 += e.discountAmount;
    totalDisNet += disNet;
    totalGst5 += e.gstFivePctAmount;
    totalGst += e.gstTotalAmount;
    totalTds += e.tdsAmount;
    totalFinal += e.effectiveFinalAmount;
    sheet.appendRow([
      TextCellValue(e.isCash ? 'CASH' : 'CHEQUE'),
      TextCellValue(Formatters.shortDate(e.aavelDate)),
      TextCellValue(e.aavelChqNo),
      TextCellValue(e.aavelBankName),
      DoubleCellValue(e.aavelChqAmount),
      TextCellValue(e.partyName),
      TextCellValue(e.linkedChallanNos.isNotEmpty ? e.linkedChallanNos.join(', ') : ''),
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
      DoubleCellValue(e.tdsAmount),
      DoubleCellValue(e.effectiveFinalAmount),
      TextCellValue(e.firmName),
      TextCellValue(e.notes),
    ]);
  }
  sheet.appendRow([
    TextCellValue('TOTAL'),
    TextCellValue(''),
    TextCellValue(''),
    TextCellValue(''),
    DoubleCellValue(totalChqAmt),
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
    DoubleCellValue(totalTds),
    DoubleCellValue(totalFinal),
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
        _cbCell('Rec. Date', bold: true),
        _cbCell('Rec. Chq/Bank', bold: true),
        _cbCell('Rec. Chq Amt', bold: true, alignRight: true),
        _cbCell('Party', bold: true),
        _cbCell('Bill No.', bold: true),
        _cbCell('Bill Amt', bold: true, alignRight: true),
        _cbCell('Dis. Amt', bold: true, alignRight: true),
        _cbCell('After Dis', bold: true, alignRight: true),
        _cbCell('Deposit Info', bold: true),
        _cbCell('GST +5%', bold: true, alignRight: true),
        _cbCell('With GST', bold: true, alignRight: true),
        _cbCell('TDS -1%', bold: true, alignRight: true),
        _cbCell('Final Amt', bold: true, alignRight: true),
        _cbCell('Firm', bold: true),
      ],
    ),
  ];

  double totalChqAmt = 0, totalTds = 0, totalFinal = 0;
  for (final e in entries) {
    totalChqAmt += e.aavelChqAmount;
    totalTds += e.tdsAmount;
    totalFinal += e.effectiveFinalAmount;
    final disNet = e.billAmount - e.discountAmount;
    final chqBank = [e.aavelChqNo, e.aavelBankName].where((s) => s.isNotEmpty).join(' ');
    final depInfo = [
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
          _cbCell(e.aavelChqAmount > 0 ? Formatters.currencyPdf(e.aavelChqAmount) : '-', alignRight: true),
          _cbCell(e.partyName),
          _cbCell(
            e.linkedChallanNos.isNotEmpty
                ? '${e.gstBillNo.isEmpty ? '-' : e.gstBillNo}\nCh: #${e.linkedChallanNos.join(', #')}'
                : (e.gstBillNo.isEmpty ? '-' : e.gstBillNo),
          ),
          _cbCell(Formatters.currencyPdf(e.billAmount), alignRight: true),
          _cbCell(Formatters.currencyPdf(e.discountAmount, showDecimals: true), alignRight: true),
          _cbCell(Formatters.currencyPdf(disNet, showDecimals: true), alignRight: true),
          _cbCell(depInfo.isEmpty ? '-' : depInfo),
          _cbCell(Formatters.currencyPdf(e.gstFivePctAmount, showDecimals: true), alignRight: true),
          _cbCell(Formatters.currencyPdf(e.gstTotalAmount, showDecimals: true), alignRight: true),
          _cbCell(e.tdsAmount > 0 ? '-${Formatters.currencyPdf(e.tdsAmount, showDecimals: true)}' : '-', alignRight: true),
          _cbCell(Formatters.currencyPdf(e.effectiveFinalAmount, showDecimals: true), bold: true, alignRight: true),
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
        _cbCell(Formatters.currencyPdf(totalChqAmt), bold: true, alignRight: true),
        _cbCell(''),
        _cbCell(''),
        _cbCell(Formatters.currencyPdf(totalBill), bold: true, alignRight: true),
        _cbCell(Formatters.currencyPdf(totalDis5, showDecimals: true), bold: true, alignRight: true),
        _cbCell(Formatters.currencyPdf(totalDisNet, showDecimals: true), bold: true, alignRight: true),
        _cbCell(''),
        _cbCell(Formatters.currencyPdf(totalGst5, showDecimals: true), bold: true, alignRight: true),
        _cbCell(Formatters.currencyPdf(totalGst, showDecimals: true), bold: true, alignRight: true),
        _cbCell(totalTds > 0 ? '-${Formatters.currencyPdf(totalTds, showDecimals: true)}' : '-', bold: true, alignRight: true),
        _cbCell(Formatters.currencyPdf(totalFinal, showDecimals: true), bold: true, alignRight: true),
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

enum PaymentReceiveField {
  receivedDate('Received Date', false),
  partyName('Party Name', false),
  linkedChallans('Challan #s', false),
  gstBillNo('GST Bill No.', false),
  designNo('Design No.', false),
  description('Description', false),
  billAmt('Bill Amt', true),
  disPct('Dis %', true),
  disAmt('Dis. Amt', true),
  afterDis('After Dis', true),
  gst5Pct('GST +5%', true),
  gstTotalAmt('With GST', true),
  tdsAmt('TDS (-1%)', true),
  finalNetAmt('Final Amt', true),
  paidStatus('Paid / Unpaid', false),
  balanceDue('Pending / Bal.', true),
  receivedChqAmt('Rec. Chq Amt', true),
  receivedBank('Rec. Bank', false),
  receivedChqNo('Rec. Chq No.', false),
  depositDate('Deposit Date', false),
  depositBank('Deposit Bank', false),
  depositChqNo('Dep. Chq No.', false),
  mode('Mode', false),
  firmName('Firm', false),
  challanAmount('Challan Amt', true),
  notes('Notes', false);

  final String label;
  final bool isNumeric;
  const PaymentReceiveField(this.label, this.isNumeric);
}

Future<Uint8List> _generateCustomPaymentReceivePdfDataImpl({
  required List<PaymentReceiveEntry> entries,
  required List<PaymentReceiveField> fields,
  List<ChallanEntry> challans = const [],
  String companyName = 'OM Mavtar Group',
  String reportTitle = 'Payment Receive Ledger Statement',
  String customSubtitle = '',
  String footerNote = '',
  bool showHeaderTotals = true,
  String filterLabel = 'All Records',
}) async {
  final activeFields = fields.isEmpty
      ? [
          PaymentReceiveField.receivedDate,
          PaymentReceiveField.partyName,
          PaymentReceiveField.billAmt,
          PaymentReceiveField.finalNetAmt,
        ]
      : fields;
  final pdf = pw.Document();
  final effectiveSubtitle = customSubtitle.trim().isNotEmpty
      ? customSubtitle.trim().replaceAll('•', '|')
      : filterLabel.replaceAll('•', '|');
  final safeCompany = companyName.trim().isNotEmpty ? companyName.trim() : 'OM Mavtar Group';
  final safeTitle = reportTitle.trim().isNotEmpty ? reportTitle.trim() : 'Payment Receive Ledger Statement';
  final safeFooter = footerNote.trim().isNotEmpty ? footerNote.trim() : 'System Generated Statement';

  final challanById = <String, ChallanEntry>{
    for (final c in challans) c.id: c,
  };

  List<ChallanEntry> linkedChallansFor(PaymentReceiveEntry e) {
    final matched = <ChallanEntry>[];
    for (final cid in e.linkedChallanIds) {
      final c = challanById[cid];
      if (c != null) matched.add(c);
    }
    if (matched.isEmpty && e.linkedChallanNos.isNotEmpty) {
      final partyLower = e.partyName.trim().toLowerCase();
      final noSet = e.linkedChallanNos.map((n) => n.trim().toUpperCase()).toSet();
      for (final c in challans) {
        if (c.partyName.trim().toLowerCase() == partyLower &&
            noSet.contains(c.challanNo.trim().toUpperCase())) {
          matched.add(c);
        }
      }
    }
    return matched;
  }

  String cellVal(PaymentReceiveEntry e, PaymentReceiveField f) {
    final disNet = e.billAmount - e.discountAmount;
    final linked = linkedChallansFor(e);
    switch (f) {
      case PaymentReceiveField.mode:
        return e.isCash ? 'CASH' : 'CHQ';
      case PaymentReceiveField.receivedDate:
        return Formatters.shortDate(e.aavelDate);
      case PaymentReceiveField.receivedChqNo:
        return e.aavelChqNo.isEmpty ? '-' : e.aavelChqNo;
      case PaymentReceiveField.receivedBank:
        return e.aavelBankName.isEmpty ? '-' : e.aavelBankName;
      case PaymentReceiveField.receivedChqAmt:
        return e.aavelChqAmount > 0 ? Formatters.currencyPdf(e.aavelChqAmount) : '-';
      case PaymentReceiveField.partyName:
        return e.partyName;
      case PaymentReceiveField.linkedChallans:
        return e.linkedChallanNos.isEmpty
            ? '-'
            : '#${e.linkedChallanNos.join(', #')}';
      case PaymentReceiveField.designNo:
        if (linked.isEmpty) return '-';
        final designs = linked
            .map((c) => c.designNo.trim())
            .where((d) => d.isNotEmpty)
            .toSet()
            .toList();
        return designs.isEmpty ? '-' : designs.join(', ');
      case PaymentReceiveField.description:
        if (linked.isEmpty) return '-';
        final descs = linked
            .map((c) => c.description.trim())
            .where((d) => d.isNotEmpty)
            .toSet()
            .toList();
        return descs.isEmpty ? '-' : descs.join(', ');
      case PaymentReceiveField.challanAmount:
        if (linked.isEmpty) return Formatters.currencyPdf(e.billAmount);
        final sum = linked.fold(0.0, (s, c) => s + c.finalAmount);
        return Formatters.currencyPdf(sum);
      case PaymentReceiveField.gstBillNo:
        return e.gstBillNo.isEmpty ? '-' : e.gstBillNo;
      case PaymentReceiveField.billAmt:
        return Formatters.currencyPdf(e.billAmount);
      case PaymentReceiveField.disPct:
        return '${e.discountPct % 1 == 0 ? e.discountPct.toStringAsFixed(0) : e.discountPct.toStringAsFixed(1)}%';
      case PaymentReceiveField.disAmt:
        return Formatters.currencyPdf(e.discountAmount, showDecimals: true);
      case PaymentReceiveField.afterDis:
        return Formatters.currencyPdf(disNet, showDecimals: true);
      case PaymentReceiveField.depositDate:
        return e.gaiDate != null ? Formatters.shortDate(e.gaiDate!) : '-';
      case PaymentReceiveField.depositChqNo:
        return e.gaiChqNo.isEmpty ? '-' : e.gaiChqNo;
      case PaymentReceiveField.depositBank:
        return e.gaiBankName.isEmpty ? '-' : e.gaiBankName;
      case PaymentReceiveField.gst5Pct:
        return Formatters.currencyPdf(e.gstFivePctAmount, showDecimals: true);
      case PaymentReceiveField.gstTotalAmt:
        return Formatters.currencyPdf(e.gstTotalAmount, showDecimals: true);
      case PaymentReceiveField.tdsAmt:
        return e.tdsAmount > 0
            ? '-${Formatters.currencyPdf(e.tdsAmount, showDecimals: true)}'
            : '-';
      case PaymentReceiveField.finalNetAmt:
        return Formatters.currencyPdf(e.effectiveFinalAmount, showDecimals: true);
      case PaymentReceiveField.paidStatus:
        if (linked.isEmpty) return 'PAID';
        final totalBal = linked.fold(0.0, (s, c) => s + c.remainingAmount);
        if (totalBal <= 0.01) return 'PAID';
        final totalFinal = linked.fold(0.0, (s, c) => s + c.finalAmount);
        return totalBal < totalFinal ? 'PARTIAL' : 'UNPAID';
      case PaymentReceiveField.balanceDue:
        if (linked.isEmpty) return Formatters.currencyPdf(0);
        final bal = linked.fold(0.0, (s, c) => s + c.remainingAmount);
        return Formatters.currencyPdf(bal);
      case PaymentReceiveField.firmName:
        return e.firmName.isEmpty ? '-' : e.firmName;
      case PaymentReceiveField.notes:
        return e.notes.isEmpty ? '-' : e.notes;
    }
  }

  String totalVal(PaymentReceiveField f, int idx) {
    if (idx == 0) return 'TOTAL (${entries.length})';
    switch (f) {
      case PaymentReceiveField.receivedChqAmt:
        return Formatters.currencyPdf(
          entries.fold(0.0, (s, e) => s + e.aavelChqAmount),
        );
      case PaymentReceiveField.challanAmount:
        return Formatters.currencyPdf(
          entries.fold(0.0, (s, e) {
            final linked = linkedChallansFor(e);
            return s +
                (linked.isEmpty
                    ? e.billAmount
                    : linked.fold(0.0, (cs, c) => cs + c.finalAmount));
          }),
        );
      case PaymentReceiveField.balanceDue:
        return Formatters.currencyPdf(
          entries.fold(0.0, (s, e) {
            final linked = linkedChallansFor(e);
            return s + linked.fold(0.0, (cs, c) => cs + c.remainingAmount);
          }),
        );
      case PaymentReceiveField.billAmt:
        return Formatters.currencyPdf(
          entries.fold(0.0, (s, e) => s + e.billAmount),
        );
      case PaymentReceiveField.disAmt:
        return Formatters.currencyPdf(
          entries.fold(0.0, (s, e) => s + e.discountAmount),
          showDecimals: true,
        );
      case PaymentReceiveField.afterDis:
        return Formatters.currencyPdf(
          entries.fold(0.0, (s, e) => s + (e.billAmount - e.discountAmount)),
          showDecimals: true,
        );
      case PaymentReceiveField.gst5Pct:
        return Formatters.currencyPdf(
          entries.fold(0.0, (s, e) => s + e.gstFivePctAmount),
          showDecimals: true,
        );
      case PaymentReceiveField.gstTotalAmt:
        return Formatters.currencyPdf(
          entries.fold(0.0, (s, e) => s + e.gstTotalAmount),
          showDecimals: true,
        );
      case PaymentReceiveField.tdsAmt:
        return Formatters.currencyPdf(
          entries.fold(0.0, (s, e) => s + e.tdsAmount),
          showDecimals: true,
        );
      case PaymentReceiveField.finalNetAmt:
        return Formatters.currencyPdf(
          entries.fold(0.0, (s, e) => s + e.effectiveFinalAmount),
          showDecimals: true,
        );
      default:
        return '';
    }
  }

  final double tblFontSize = activeFields.length <= 8
      ? 8.5
      : (activeFields.length <= 12
          ? 7.5
          : (activeFields.length <= 16 ? 6.6 : 5.9));

  double colWeight(PaymentReceiveField f) {
    switch (f) {
      case PaymentReceiveField.partyName:
      case PaymentReceiveField.description:
      case PaymentReceiveField.notes:
        return 2.2;
      case PaymentReceiveField.gstBillNo:
      case PaymentReceiveField.linkedChallans:
        return 1.9;
      case PaymentReceiveField.designNo:
        return 1.6;
      case PaymentReceiveField.finalNetAmt:
      case PaymentReceiveField.gstTotalAmt:
      case PaymentReceiveField.billAmt:
      case PaymentReceiveField.afterDis:
      case PaymentReceiveField.receivedChqAmt:
      case PaymentReceiveField.challanAmount:
        return 1.55;
      case PaymentReceiveField.disAmt:
      case PaymentReceiveField.gst5Pct:
      case PaymentReceiveField.tdsAmt:
      case PaymentReceiveField.balanceDue:
      case PaymentReceiveField.receivedDate:
      case PaymentReceiveField.depositDate:
        return 1.4;
      case PaymentReceiveField.receivedBank:
      case PaymentReceiveField.depositBank:
      case PaymentReceiveField.paidStatus:
        return 1.25;
      case PaymentReceiveField.mode:
      case PaymentReceiveField.firmName:
      case PaymentReceiveField.disPct:
        return 0.85;
      case PaymentReceiveField.receivedChqNo:
      case PaymentReceiveField.depositChqNo:
        return 1.1;
    }
  }

  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.teal800),
      children: [
        for (final f in activeFields)
          _cbCell(
            f.label,
            bold: true,
            alignRight: f.isNumeric,
            color: PdfColors.white,
            fontSize: tblFontSize,
          ),
      ],
    ),
    for (int i = 0; i < entries.length; i++)
      pw.TableRow(
        decoration: pw.BoxDecoration(
          color: i.isOdd ? PdfColors.grey50 : PdfColors.white,
        ),
        children: [
          for (final f in activeFields)
            _cbCell(
              cellVal(entries[i], f),
              bold: f == PaymentReceiveField.finalNetAmt ||
                  f == PaymentReceiveField.partyName,
              alignRight: f.isNumeric,
              fontSize: tblFontSize,
            ),
        ],
      ),
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.teal50),
      children: [
        for (int i = 0; i < activeFields.length; i++)
          _cbCell(
            totalVal(activeFields[i], i),
            bold: true,
            alignRight: activeFields[i].isNumeric,
            color: PdfColors.teal900,
            fontSize: tblFontSize,
          ),
      ],
    ),
  ];

  final totalBill = entries.fold(0.0, (s, e) => s + e.billAmount);
  final totalTds = entries.fold(0.0, (s, e) => s + e.tdsAmount);
  final totalFinal = entries.fold(0.0, (s, e) => s + e.effectiveFinalAmount);

  pw.Widget kpiBox(String title, String val, PdfColor valColor) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          border: pw.Border.all(color: PdfColors.grey300, width: 0.7),
          borderRadius: pw.BorderRadius.circular(5),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(title, style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
            pw.SizedBox(height: 2),
            pw.Text(
              val,
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: valColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(20),
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 8),
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: 0.6)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              '$safeCompany  |  $safeFooter',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
          ],
        ),
      ),
      build: (_) => [
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            color: PdfColors.teal50,
            border: pw.Border.all(color: PdfColors.teal700, width: 1.0),
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    safeCompany,
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey900,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    safeTitle,
                    style: pw.TextStyle(
                      fontSize: 10.5,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.teal800,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    effectiveSubtitle,
                    style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.teal800,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(
                      'PAYMENT LEDGER',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Generated: ${Formatters.date(DateTime.now())}',
                    style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (showHeaderTotals) ...[
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              kpiBox('Total Entries', '${entries.length} entries', PdfColors.grey900),
              pw.SizedBox(width: 8),
              kpiBox('Total Bill Amt', Formatters.currencyPdf(totalBill), PdfColors.teal800),
              pw.SizedBox(width: 8),
              kpiBox('Total TDS (-1%)', Formatters.currencyPdf(totalTds, showDecimals: true), PdfColors.orange800),
              pw.SizedBox(width: 8),
              kpiBox('Final Net Amt', Formatters.currencyPdf(totalFinal, showDecimals: true), PdfColors.green800),
            ],
          ),
        ],
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          columnWidths: {
            for (int i = 0; i < activeFields.length; i++)
              i: pw.FlexColumnWidth(colWeight(activeFields[i])),
          },
          children: rows,
        ),
      ],
    ),
  );
  return pdf.save();
}
