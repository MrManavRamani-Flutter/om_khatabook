import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../models/challan_entry.dart';
import '../../providers/auth_provider.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/app_ui.dart';
import '../selectable_table_row.dart';
import 'challan_status_badge.dart';

/// Shared Excel-style Challan Ledger Table used by both ChallanListView and PartyLedgerDetailView.
class ChallanExcelTable extends StatelessWidget {
  final List<ChallanEntry> entries;
  final int startSerialIndex;
  final int? selectedRowIndex;
  final ChallanSortField sortField;
  final bool sortAscending;
  final bool showPartyColumn;
  final ValueChanged<int> onSelectRow;
  final ValueChanged<ChallanSortField> onToggleSort;
  final ValueChanged<ChallanEntry> onView;
  final ValueChanged<ChallanEntry> onEdit;
  final ValueChanged<ChallanEntry> onPrint;
  final ValueChanged<ChallanEntry> onDelete;

  const ChallanExcelTable({
    super.key,
    required this.entries,
    this.startSerialIndex = 0,
    required this.selectedRowIndex,
    required this.sortField,
    required this.sortAscending,
    this.showPartyColumn = true,
    required this.onSelectRow,
    required this.onToggleSort,
    required this.onView,
    required this.onEdit,
    required this.onPrint,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.read<AuthProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    double sumChallan = 0, sumDiscount = 0, sumGst = 0, sumFinal = 0, sumPaid = 0, sumDue = 0;
    for (final c in entries) {
      sumChallan += c.challanAmount;
      sumDiscount += c.discountAmount;
      sumGst += c.gstAmount;
      sumFinal += c.finalAmount;
      sumPaid += c.paidAmount;
      sumDue += c.paymentOption == PaymentOption.cash
          ? c.remainingAmount
          : (c.chequeDetails?.status != ChequeStatus.cleared ? c.finalAmount : 0.0);
    }

    return AppDataTableShell(
      minWidth: 1050,
      header: Row(
        children: [
          const SizedBox(width: 26, child: AppTableHeaderCell(AppStrings.colHash)),
          SizedBox(
            width: 72,
            child: AppSortableHeaderCell(
              label: AppStrings.colDate,
              isActive: sortField == ChallanSortField.date,
              isAscending: sortAscending,
              onTap: () => onToggleSort(ChallanSortField.date),
            ),
          ),
          SizedBox(
            width: 84,
            child: AppSortableHeaderCell(
              label: AppStrings.colChallanNo,
              isActive: sortField == ChallanSortField.challanNo,
              isAscending: sortAscending,
              onTap: () => onToggleSort(ChallanSortField.challanNo),
            ),
          ),
          if (showPartyColumn) ...[
            const Expanded(flex: 3, child: AppTableHeaderCell(AppStrings.colPartyName)),
            const Expanded(
              flex: 1,
              child: AppTableHeaderCell(
                AppStrings.colNotes,
                padding: EdgeInsets.only(left: 6),
              ),
            ),
          ] else
            const Expanded(flex: 2, child: AppTableHeaderCell(AppStrings.colNotesRemarks)),
          const Expanded(
            flex: 2,
            child: AppTableHeaderCell(
              AppStrings.colChallanAmt,
              alignment: Alignment.centerRight,
              padding: EdgeInsets.symmetric(horizontal: 4),
            ),
          ),
          const Expanded(
            flex: 2,
            child: AppTableHeaderCell(
              AppStrings.colGstBillAmt,
              padding: EdgeInsets.only(left: 8),
            ),
          ),
          const Expanded(
            flex: 1,
            child: AppTableHeaderCell(
              AppStrings.colDesign,
              padding: EdgeInsets.only(left: 4),
            ),
          ),
          const Expanded(
            flex: 2,
            child: AppTableHeaderCell(
              AppStrings.colDiscount,
              alignment: Alignment.centerRight,
              padding: EdgeInsets.symmetric(horizontal: 4),
            ),
          ),
          const Expanded(
            flex: 2,
            child: AppTableHeaderCell(
              AppStrings.colFinalAmt,
              alignment: Alignment.centerRight,
              padding: EdgeInsets.symmetric(horizontal: 4),
            ),
          ),
          const Expanded(
            flex: 2,
            child: AppTableHeaderCell(
              AppStrings.colPaidRecvd,
              alignment: Alignment.centerRight,
              padding: EdgeInsets.symmetric(horizontal: 4),
            ),
          ),
          const Expanded(
            flex: 2,
            child: AppTableHeaderCell(
              AppStrings.colBalanceDue,
              alignment: Alignment.centerRight,
              padding: EdgeInsets.symmetric(horizontal: 4),
            ),
          ),
          const SizedBox(
            width: 80,
            child: AppTableHeaderCell(AppStrings.colStatus, alignment: Alignment.center),
          ),
          const SizedBox(
            width: 54,
            child: AppTableHeaderCell(AppStrings.colMore, alignment: Alignment.center),
          ),
        ],
      ),
      body: KeyboardTableNavigator(
        itemCount: entries.length,
        selectedIndex: selectedRowIndex,
        onSelectIndex: onSelectRow,
        onActivateIndex: (idx) => onView(entries[idx]),
        onEditIndex: auth.canEditChallan ? (idx) => onEdit(entries[idx]) : null,
        onDeleteIndex: auth.canDeleteChallan ? (idx) => onDelete(entries[idx]) : null,
        onPrintIndex: auth.canPrintInvoice ? (idx) => onPrint(entries[idx]) : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(entries.length, (index) {
            final itemWidget = Builder(
              builder: (context) {
            final item = entries[index];
            final isCash = item.paymentOption == PaymentOption.cash;
            final isUnpaidCash = isCash && !item.isCashPaid && !item.isPartiallyPaid;
            final isPartialCash = isCash && item.isPartiallyPaid;
            final isBounced = !isCash && item.chequeDetails?.status == ChequeStatus.bounced;
            final hasWarning = isUnpaidCash || isBounced;
            final rowBg = AppColors.tableRowBg(isDark, index.isEven);
            final dueAmt = isCash
                ? item.remainingAmount
                : (item.chequeDetails?.status != ChequeStatus.cleared ? item.finalAmount : 0.0);

            return SelectableTableRowBox(
              isSelected: selectedRowIndex == index,
              baseColor: rowBg,
              onTap: () {
                onSelectRow(index);
                onView(item);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 26,
                      child: Text(
                        '${startSerialIndex + index + 1}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.mutedBodyText(context, alpha: 0.6),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text(
                        Formatters.shortDate(item.date),
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
                      ),
                    ),
                    SizedBox(
                      width: 84,
                      child: Text(
                        item.challanNo,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: hasWarning ? AppColors.warningText : AppColors.primary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (showPartyColumn) ...[
                      Expanded(
                        flex: 3,
                        child: Text(
                          provider.formatCasedText(item.partyName),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        flex: 1,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: _NotesCell(notes: item.notes),
                        ),
                      ),
                    ] else
                      Expanded(
                        flex: 2,
                        child: _NotesCell(notes: item.notes),
                      ),
                    Expanded(
                      flex: 2,
                      child: AppTableAmountCell(
                        text: Formatters.currency(item.challanAmount),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          item.gstBillNo.isNotEmpty
                              ? '${item.gstBillNo} (${Formatters.currency(item.gstAmount)})'
                              : '-',
                          style: TextStyle(
                            fontSize: 11,
                            color: item.gstBillNo.isNotEmpty ? null : AppColors.grey,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(
                            item.items.length > 1
                                ? (item.designNo.isNotEmpty
                                    ? '${item.designNo} (+${item.items.length - 1})'
                                    : '${item.items.length} Items')
                                : (item.designNo.isNotEmpty ? item.designNo : '-'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: item.designNo.isNotEmpty
                                  ? (isDark ? AppColors.designBlueDark : AppColors.designBlue)
                                  : AppColors.mutedBodyText(context, alpha: 0.4),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: AppTableAmountCell(
                        text: item.discountAmount > 0
                            ? Formatters.currency(item.discountAmount)
                            : '-',
                        fontSize: 11.5,
                        color: item.discountAmount > 0
                            ? (isDark ? AppColors.amberAccentDark : AppColors.amberAccent)
                            : AppColors.grey,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: AppTableAmountCell(
                        text: Formatters.currency(item.finalAmount),
                        fontWeight: FontWeight.bold,
                        color: hasWarning
                            ? provider.getEffectiveWarningTextColor(isDark)
                            : (isPartialCash
                                ? provider.getEffectivePartialTextColor(isDark)
                                : provider.primaryColor),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: AppTableAmountCell(
                        text: Formatters.currency(item.paidAmount),
                        fontWeight: FontWeight.w600,
                        color: item.isFullyPaid
                            ? provider.getEffectiveSuccessTextColor(isDark)
                            : provider.getEffectivePartialTextColor(isDark),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              AppTableAmountCell(
                                padding: EdgeInsets.zero,
                                text: dueAmt > 0 ? Formatters.currency(dueAmt) : '-',
                                fontWeight: FontWeight.bold,
                                color: dueAmt > 0
                                    ? (item.isPaymentOverdue
                                        ? AppColors.overdueRed
                                        : provider.getEffectiveWarningTextColor(isDark))
                                    : AppColors.grey,
                              ),
                              if (!item.isFullyPaid && item.paymentDueDate != null)
                                Container(
                                  margin: const EdgeInsets.only(top: 2),
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: (item.isPaymentOverdue
                                            ? AppColors.overdueRed
                                            : (item.daysUntilPaymentDue == 0 ||
                                                    item.daysUntilPaymentDue == 1
                                                ? AppColors.amberHighlight
                                                : AppColors.primary))
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    item.paymentDueCountdownText,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: item.isPaymentOverdue
                                          ? AppColors.overdueRed
                                          : (item.daysUntilPaymentDue == 0 ||
                                                  item.daysUntilPaymentDue == 1
                                              ? AppColors.amberAccent
                                              : AppColors.primary),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 80,
                      child: Center(child: ChallanStatusBadge(item: item, compact: true)),
                    ),
                    SizedBox(
                      width: 54,
                      child: Center(
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            iconSize: 16,
                            icon: Icon(
                              Icons.more_vert,
                              size: 16,
                              color: isDark ? AppColors.white70 : AppColors.slateText,
                            ),
                          tooltip: 'More Actions',
                          onSelected: (val) {
                            if (val == 'print') onPrint(item);
                            if (val == 'view') onView(item);
                            if (val == 'edit') onEdit(item);
                            if (val == 'delete') onDelete(item);
                          },
                          itemBuilder: (ctx) => [
                            if (ctx.read<AuthProvider>().canPrintInvoice)
                              PopupMenuItem(
                                value: 'print',
                                child: Row(
                                  children: [
                                    Icon(Icons.receipt_long_outlined, size: 18, color: AppColors.primary),
                                    const SizedBox(width: 10),
                                    const Text(AppStrings.printInvoice),
                                  ],
                                ),
                              ),
                            const PopupMenuItem(
                              value: 'view',
                              child: Row(
                                children: [
                                  Icon(Icons.visibility_outlined, size: 18),
                                  SizedBox(width: 10),
                                  Text(AppStrings.viewFullDetails),
                                ],
                              ),
                            ),
                            if (ctx.read<AuthProvider>().canEditChallan)
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined, size: 18, color: AppColors.primary),
                                    const SizedBox(width: 10),
                                    const Text(AppStrings.editEntry),
                                  ],
                                ),
                              ),
                            if (ctx.read<AuthProvider>().canDelete)
                              const PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline, size: 18, color: AppColors.warningText),
                                    SizedBox(width: 10),
                                    Text(
                                      AppStrings.moveToRecycleBin,
                                      style: TextStyle(color: AppColors.warningText),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    ),
                  ],
                ),
              ),
            );
          },
            );
            if (index == 0) return itemWidget;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [Divider(height: 1, thickness: 1, color: AppColors.dividerLine(context, alpha: 0.12)), itemWidget],
            );
          }),
        ),
      ),
      footer: Row(
        children: [
          SizedBox(
            width: 182,
            child: Text(
              AppStrings.totalEntriesLabel(entries.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
          ),
          if (showPartyColumn) ...[
            const Expanded(flex: 3, child: SizedBox()),
            const Expanded(flex: 1, child: SizedBox()),
          ] else
            const Expanded(flex: 2, child: SizedBox()),
          Expanded(
            flex: 2,
            child: AppTableAmountCell(
              text: Formatters.currency(sumChallan),
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            flex: 2,
            child: AppTableAmountCell(
              text: Formatters.currency(sumGst),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.only(left: 8, right: 4),
            ),
          ),
          Expanded(
            flex: 2,
            child: AppTableAmountCell(
              text: sumDiscount > 0 ? Formatters.currency(sumDiscount) : '-',
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: sumDiscount > 0
                  ? (isDark ? AppColors.amberAccentDark : AppColors.amberAccent)
                  : AppColors.grey,
            ),
          ),
          Expanded(
            flex: 2,
            child: AppTableAmountCell(
              text: Formatters.currency(sumFinal),
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
          Expanded(
            flex: 2,
            child: AppTableAmountCell(
              text: Formatters.currency(sumPaid),
              fontWeight: FontWeight.bold,
              color: AppColors.successText,
            ),
          ),
          Expanded(
            flex: 2,
            child: AppTableAmountCell(
              text: Formatters.currency(sumDue),
              fontWeight: FontWeight.bold,
              color: sumDue > 0 ? AppColors.warningText : AppColors.grey,
            ),
          ),
          const SizedBox(width: 168),
        ],
      ),
    );
  }
}

class _NotesCell extends StatelessWidget {
  final String notes;
  const _NotesCell({required this.notes});

  @override
  Widget build(BuildContext context) {
    final trimmed = notes.trim();
    if (trimmed.isEmpty) {
      return const Text('-', style: TextStyle(fontSize: 11, color: AppColors.grey));
    }
    return Tooltip(
      message: trimmed,
      child: Text(
        trimmed,
        style: TextStyle(fontSize: 11, color: AppColors.mutedBodyText(context, alpha: 0.9)),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

