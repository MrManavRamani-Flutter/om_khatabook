import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../models/party.dart';
import '../../providers/auth_provider.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/app_ui.dart';
import '../selectable_table_row.dart';
import 'party_stats_summary.dart';

/// Dense Excel-style table view for Parties Directory.
class PartyExcelTable extends StatelessWidget {
  final List<Party> parties;
  final Map<String, PartyLedgerStats> statsByPartyId;
  final int startSerialIndex;
  final int? selectedRowIndex;
  final ValueChanged<int> onSelectRow;
  final ValueChanged<Party> onOpenLedger;
  final ValueChanged<Party> onEdit;
  final ValueChanged<Party> onDelete;
  final Set<String> checkedIds;
  final ValueChanged<Party>? onToggleCheck;
  final ValueChanged<bool>? onToggleSelectAll;

  const PartyExcelTable({
    super.key,
    required this.parties,
    required this.statsByPartyId,
    this.startSerialIndex = 0,
    required this.selectedRowIndex,
    required this.onSelectRow,
    required this.onOpenLedger,
    required this.onEdit,
    required this.onDelete,
    this.checkedIds = const {},
    this.onToggleCheck,
    this.onToggleSelectAll,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.read<AuthProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    double totalBilledGrand = 0.0;
    double totalDueGrand = 0.0;
    for (final p in parties) {
      final st = statsByPartyId[p.id];
      if (st != null) {
        totalBilledGrand += st.totalBilled;
        totalDueGrand += st.totalDue;
      }
    }

    final showCheckboxes = onToggleCheck != null;
    final hideSingleActions = checkedIds.length > 1;
    final allChecked = showCheckboxes &&
        parties.isNotEmpty &&
        parties.every((p) => checkedIds.contains(p.id));

    return AppDataTableShell(
      minWidth: showCheckboxes ? 934 : 900,
      header: Row(
        children: [
          if (showCheckboxes)
            SizedBox(
              width: 34,
              child: Checkbox(
                value: allChecked,
                visualDensity: VisualDensity.compact,
                onChanged: (v) => onToggleSelectAll?.call(v == true),
              ),
            ),
          const SizedBox(width: 44, child: AppTableHeaderCell(AppStrings.colHash, alignment: Alignment.center)),
          Expanded(flex: 4, child: AppTableHeaderCell(AppStrings.colPartyName)),
          Expanded(flex: 3, child: AppTableHeaderCell(AppStrings.colPhone)),
          Expanded(flex: 3, child: AppTableHeaderCell(AppStrings.colCityAddress)),
          Expanded(flex: 3, child: AppTableHeaderCell(AppStrings.colGstNumber)),
          Expanded(
            flex: 3,
            child: AppTableHeaderCell(AppStrings.colTotalBilled, alignment: Alignment.centerRight),
          ),
          Expanded(
            flex: 3,
            child: AppTableHeaderCell(AppStrings.colBalanceDue, alignment: Alignment.centerRight),
          ),
          SizedBox(
            width: 75,
            child: AppTableHeaderCell(AppStrings.colEntriesCount, alignment: Alignment.center),
          ),
          SizedBox(
            width: 54,
            child: AppTableHeaderCell(AppStrings.colMore, alignment: Alignment.center),
          ),
        ],
      ),
      body: KeyboardTableNavigator(
        itemCount: parties.length,
        selectedIndex: selectedRowIndex,
        onSelectIndex: onSelectRow,
        onActivateIndex: (idx) => onOpenLedger(parties[idx]),
        onEditIndex: auth.canManageParties ? (idx) => onEdit(parties[idx]) : null,
        onDeleteIndex: auth.canManageParties ? (idx) => onDelete(parties[idx]) : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(parties.length, (index) {
            final itemWidget = Builder(
              builder: (context) {
            final party = parties[index];
            final stats = statsByPartyId[party.id] ?? const PartyLedgerStats();
            final rowBg = AppColors.tableRowBg(isDark, index.isEven);

            return SelectableTableRowBox(
              isSelected: selectedRowIndex == index,
              baseColor: rowBg,
              onTap: () {
                onSelectRow(index);
                if (!hideSingleActions) {
                  onOpenLedger(party);
                }
              },
              child: Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    if (showCheckboxes)
                      SizedBox(
                        width: 34,
                        child: Checkbox(
                          value: checkedIds.contains(party.id),
                          visualDensity: VisualDensity.compact,
                          onChanged: (_) => onToggleCheck?.call(party),
                        ),
                      ),
                    SizedBox(
                      width: 44,
                      child: Center(
                        child: Text(
                          '${startSerialIndex + index + 1}',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.grey),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Text(
                        provider.formatCasedText(party.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        party.phone.isNotEmpty ? party.phone : '-',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: party.phone.isNotEmpty ? null : AppColors.grey,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        party.address.isNotEmpty ? provider.formatCasedText(party.address) : '-',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: party.address.isNotEmpty ? null : AppColors.grey,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        party.gstNumber.isNotEmpty ? party.gstNumber : '-',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: party.gstNumber.isNotEmpty ? FontWeight.w600 : FontWeight.normal,
                          color: party.gstNumber.isNotEmpty ? AppColors.primary : AppColors.grey,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: AppTableAmountCell(
                        text: stats.totalBilled > 0 ? Formatters.currency(stats.totalBilled) : '-',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: AppTableAmountCell(
                        text: stats.totalDue > 0 ? Formatters.currency(stats.totalDue) : '-',
                        fontWeight: FontWeight.bold,
                        color: stats.totalDue > 0 ? AppColors.warningText : AppColors.grey,
                      ),
                    ),
                    SizedBox(
                      width: 75,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: stats.challanCount > 0
                                ? AppColors.primary.withValues(alpha: 0.12)
                                : AppColors.dividerLine(context, alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${stats.challanCount}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: stats.challanCount > 0 ? AppColors.primary : AppColors.grey,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 54,
                      child: Center(
                        child: PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          icon: Icon(
                            Icons.more_vert,
                            size: 18,
                            color: isDark ? AppColors.white70 : AppColors.slateText,
                          ),
                          tooltip: 'More Actions',
                          onSelected: (val) {
                            if (val == 'view') onOpenLedger(party);
                            if (val == 'edit') onEdit(party);
                            if (val == 'delete') onDelete(party);
                          },
                          itemBuilder: (ctx) => [
                            if (!hideSingleActions)
                              const PopupMenuItem(
                                value: 'view',
                                child: Row(
                                  children: [
                                    Icon(Icons.visibility_outlined, size: 18),
                                    SizedBox(width: 10),
                                    Text('Open Party Ledger'),
                                  ],
                                ),
                              ),
                            if (ctx.read<AuthProvider>().canManageParties) ...[
                              if (!hideSingleActions)
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Row(
                                    children: [
                                      Icon(Icons.edit_outlined, size: 18, color: AppColors.primary),
                                      const SizedBox(width: 10),
                                      const Text('Edit Party Details'),
                                    ],
                                  ),
                                ),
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
                          ],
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
            width: 44,
            child: Center(
              child: Text(
                'TOTAL',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.mutedBodyText(context),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 13,
            child: Text(
              '${parties.length} Registered Parties',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            flex: 3,
            child: AppTableAmountCell(
              text: Formatters.currency(totalBilledGrand),
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            flex: 3,
            child: AppTableAmountCell(
              text: Formatters.currency(totalDueGrand),
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: totalDueGrand > 0 ? AppColors.warningText : AppColors.successText,
            ),
          ),
          const SizedBox(width: 129),
        ],
      ),
    );
  }
}

