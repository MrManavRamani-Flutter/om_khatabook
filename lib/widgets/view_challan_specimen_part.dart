part of 'view_challan_dialog.dart';

extension _ViewChallanSpecimenExt on ViewChallanDialog {
  Widget _buildSpecimenTableAndTotals({
    required bool isDark,
    required bool isCash,
    required Color borderCol,
    required Color softBorder,
    required Color headerBg,
    required Color ink,
    required Color mutedInk,
  }) {
    final items = entry.effectiveItems;
    final isMultiItem = items.length > 1;
    final breakdown = InvoiceCalculator.computeBreakdown(entry);
    final totalQty = breakdown.totalQty;
    String fmtQty(double q) => q > 0
        ? (q % 1 == 0 ? q.toStringAsFixed(0) : q.toStringAsFixed(2))
        : '-';

    final discPctStr = breakdown.discountPercentLabel;
    final gstPctStr = breakdown.gstPercentLabel;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderCol)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final tableW =
                  constraints.maxWidth >= 920 ? constraints.maxWidth : 920.0;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableW,
                  child: Table(
                    border: TableBorder(
                      horizontalInside: BorderSide(color: softBorder),
                      verticalInside: BorderSide(color: softBorder),
                    ),
                    columnWidths: const {
                      0: FixedColumnWidth(88), // Ch. #
                      1: FixedColumnWidth(96), // Design No.
                      2: FlexColumnWidth(3), // Description / Size
                      3: FixedColumnWidth(68), // Qty
                      4: FixedColumnWidth(96), // Rate
                      5: FixedColumnWidth(112), // Challan Amt
                      6: FixedColumnWidth(104), // Discount
                      7: FixedColumnWidth(104), // GST
                      8: FixedColumnWidth(135), // Final Amt
                    },
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: headerBg),
                        children: [
                          _cellHeader('Ch. #', color: AppColors.primary),
                          _cellHeader('Design No.', color: AppColors.primary),
                          _cellHeader('Description / Size', color: AppColors.primary),
                          _cellHeader('Qty', align: TextAlign.right, color: AppColors.primary),
                          _cellHeader('Rate (₹)', align: TextAlign.right, color: AppColors.primary),
                          _cellHeader('Challan Amt', align: TextAlign.right, color: AppColors.primary),
                          _cellHeader('Discount', align: TextAlign.right, color: AppColors.primary),
                          _cellHeader('GST', align: TextAlign.right, color: AppColors.primary),
                          _cellHeader('Final Amt (₹)', align: TextAlign.right, color: AppColors.primary),
                        ],
                      ),
                      if (!isMultiItem)
                        TableRow(
                          children: [
                            _cellBody('#${entry.challanNo}', bold: true, color: ink),
                            _cellBody(
                              entry.designNo.trim().isNotEmpty ? entry.designNo : '-',
                              bold: entry.designNo.trim().isNotEmpty,
                              color: entry.designNo.trim().isNotEmpty
                                  ? AppColors.infoBlue
                                  : mutedInk,
                            ),
                            _cellBody(
                              entry.description.trim().isNotEmpty ? entry.description : '-',
                              bold: entry.description.trim().isNotEmpty,
                              color: entry.description.trim().isNotEmpty
                                  ? ink
                                  : mutedInk,
                            ),
                            _cellBody(fmtQty(entry.qty), align: TextAlign.right, bold: entry.qty > 0, color: entry.qty > 0 ? ink : mutedInk),
                            _cellBody(entry.rate > 0 ? Formatters.currency(entry.rate) : '-', align: TextAlign.right, color: entry.rate > 0 ? ink : mutedInk),
                            _cellBody(
                              Formatters.currency(entry.challanAmount),
                              align: TextAlign.right,
                              bold: true,
                              color: ink,
                            ),
                            _cellBody(
                              entry.discountAmount > 0
                                  ? '-${Formatters.currency(entry.discountAmount)}'
                                  : '₹ 0',
                              align: TextAlign.right,
                              color: entry.discountAmount > 0
                                  ? AppColors.amberAccent
                                  : mutedInk,
                            ),
                            _cellBody(
                              entry.gstAmount > 0
                                  ? '+${Formatters.currency(entry.gstAmount)}'
                                  : '₹ 0',
                              align: TextAlign.right,
                              color: entry.gstAmount > 0
                                  ? AppColors.primary
                                  : mutedInk,
                            ),
                            _cellBody(
                              Formatters.currency(entry.finalAmount),
                              align: TextAlign.right,
                              bold: true,
                              color: AppColors.primary,
                            ),
                          ],
                        )
                      else ...[
                        for (int i = 0; i < items.length; i++)
                          TableRow(
                            children: [
                              _cellBody(
                                i == 0 ? '#${entry.challanNo}' : 'Item ${i + 1}',
                                bold: i == 0,
                                color: i == 0 ? ink : mutedInk,
                              ),
                              _cellBody(
                                items[i].designNo.trim().isNotEmpty ? items[i].designNo : '-',
                                bold: items[i].designNo.trim().isNotEmpty,
                                color: items[i].designNo.trim().isNotEmpty
                                    ? AppColors.infoBlue
                                    : mutedInk,
                              ),
                              _cellBody(
                                items[i].description.trim().isNotEmpty ? items[i].description : '-',
                                bold: items[i].description.trim().isNotEmpty,
                                color: items[i].description.trim().isNotEmpty
                                    ? ink
                                    : mutedInk,
                              ),
                              _cellBody(
                                fmtQty(items[i].qty),
                                align: TextAlign.right,
                                bold: items[i].qty > 0,
                                color: items[i].qty > 0 ? ink : mutedInk,
                              ),
                              _cellBody(
                                items[i].rate > 0 ? Formatters.currency(items[i].rate) : '-',
                                align: TextAlign.right,
                                color: items[i].rate > 0 ? ink : mutedInk,
                              ),
                              _cellBody(
                                Formatters.currency(items[i].amount),
                                align: TextAlign.right,
                                bold: true,
                                color: ink,
                              ),
                              _cellBody('-', align: TextAlign.right, color: mutedInk),
                              _cellBody('-', align: TextAlign.right, color: mutedInk),
                              _cellBody('-', align: TextAlign.right, color: mutedInk),
                            ],
                          ),
                        TableRow(
                          decoration: BoxDecoration(color: headerBg),
                          children: [
                            _cellBody('TOTAL', bold: true, color: ink),
                            _cellBody('${items.length} Items', bold: true, color: AppColors.primary),
                            _cellBody('-', color: mutedInk),
                            _cellBody(fmtQty(totalQty), align: TextAlign.right, bold: true, color: ink),
                            _cellBody('-', align: TextAlign.right, color: mutedInk),
                            _cellBody(
                              Formatters.currency(entry.challanAmount),
                              align: TextAlign.right,
                              bold: true,
                              color: ink,
                            ),
                            _cellBody(
                              entry.discountAmount > 0
                                  ? '-${Formatters.currency(entry.discountAmount)}'
                                  : '₹ 0',
                              align: TextAlign.right,
                              bold: true,
                              color: entry.discountAmount > 0
                                  ? AppColors.amberAccent
                                  : mutedInk,
                            ),
                            _cellBody(
                              entry.gstAmount > 0
                                  ? '+${Formatters.currency(entry.gstAmount)}'
                                  : '₹ 0',
                              align: TextAlign.right,
                              bold: true,
                              color: entry.gstAmount > 0
                                  ? AppColors.primary
                                  : mutedInk,
                            ),
                            _cellBody(
                              Formatters.currency(entry.finalAmount),
                              align: TextAlign.right,
                              bold: true,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),

          // COMPLETE CALCULATION BREAKDOWN ROWS (ALL FIELDS ALWAYS SHOWN)
          _summaryRow(
            'Challan Amount (Gross):',
            Formatters.currency(entry.challanAmount),
            borderCol: softBorder,
            ink: ink,
            mutedInk: mutedInk,
          ),
          _summaryRow(
            'Less: Discount ($discPctStr):',
            entry.discountAmount > 0
                ? '-${Formatters.currency(entry.discountAmount)}'
                : '₹ 0',
            borderCol: softBorder,
            ink: ink,
            mutedInk: mutedInk,
            valueColor: entry.discountAmount > 0
                ? AppColors.amberAccent
                : mutedInk,
          ),
          _summaryRow(
            'After Discount (Taxable Value):',
            Formatters.currency(breakdown.taxableValue),
            borderCol: softBorder,
            ink: ink,
            mutedInk: mutedInk,
          ),
          _summaryRow(
            entry.gstBillNo.trim().isNotEmpty
                ? 'Add: GST ($gstPctStr • ${entry.gstBillNo}):'
                : 'Add: GST ($gstPctStr):',
            entry.gstAmount > 0
                ? '+${Formatters.currency(entry.gstAmount)}'
                : '₹ 0',
            borderCol: softBorder,
            ink: ink,
            mutedInk: mutedInk,
            valueColor: entry.gstAmount > 0 ? AppColors.primary : mutedInk,
          ),
          _summaryRow(
            'Final Bill Amount:',
            Formatters.currency(entry.finalAmount),
            borderCol: softBorder,
            ink: ink,
            mutedInk: mutedInk,
            bold: true,
            bg: headerBg,
            valueColor: AppColors.primary,
            fontSize: 14,
          ),
          if (isCash) ...[
            _summaryRow(
              'Cash Received / Paid:',
              Formatters.currency(entry.paidAmount),
              borderCol: softBorder,
              ink: ink,
              mutedInk: mutedInk,
              valueColor: entry.isFullyPaid
                  ? AppColors.successText
                  : AppColors.pendingText,
            ),
            _summaryRow(
              'Remaining Balance Due:',
              Formatters.currency(entry.remainingAmount),
              borderCol: softBorder,
              ink: ink,
              mutedInk: mutedInk,
              bold: true,
              isLast: true,
              valueColor: entry.remainingAmount > 0
                  ? AppColors.warningText
                  : AppColors.successText,
            ),
          ] else if (entry.chequeDetails != null)
            _summaryRow(
              'Cheque Amount (${entry.chequeDetails!.status.label}):',
              Formatters.currency(entry.chequeDetails!.chequeAmount),
              borderCol: softBorder,
              ink: ink,
              mutedInk: mutedInk,
              bold: true,
              isLast: true,
            ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    required Color borderCol,
    required Color ink,
    required Color mutedInk,
    bool bold = false,
    bool isLast = false,
    Color? bg,
    Color? valueColor,
    double fontSize = 12.5,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          top: BorderSide(color: borderCol),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Text(
                label,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: fontSize - 0.5,
                  fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                  color: bold ? ink : mutedInk,
                ),
              ),
            ),
          ),
          Container(
            width: 145,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: borderCol)),
            ),
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                color: valueColor ?? ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cellHeader(
    String text, {
    TextAlign align = TextAlign.left,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _cellBody(
    String text, {
    TextAlign align = TextAlign.left,
    bool bold = false,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: bold ? FontWeight.bold : FontWeight.w500,
          color: color,
        ),
      ),
    );
  }

}
