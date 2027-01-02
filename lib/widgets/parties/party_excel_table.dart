import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../models/party.dart';
import '../../providers/auth_provider.dart';
import '../../providers/challan_provider.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/app_ui.dart';
import '../google_drive/cloud_sync_record_icon.dart';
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
  final Set<String> hiddenColumns;
  final List<String> columnOrder;

  static const List<String> defaultColumnOrder = [
    AppStrings.colHash,
    AppStrings.colPartyName,
    AppStrings.colPhone,
    AppStrings.colCityAddress,
    AppStrings.colGstNumber,
    AppStrings.colTotalBilled,
    AppStrings.colBalanceDue,
    AppStrings.colEntriesCount,
    AppStrings.colMore,
  ];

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
    this.hiddenColumns = const {},
    this.columnOrder = const [],
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.read<AuthProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    StorageService? storage;
    try {
      storage = context.read<StorageService>();
    } catch (_) {}

    if (storage != null) {
      return ValueListenableBuilder<int>(
        valueListenable: storage.gridLayoutRevision,
        builder: (context, _, _) => _buildTable(
          context,
          provider,
          auth,
          isDark,
          storage!.loadGridColumnWidths('parties_table_v1'),
        ),
      );
    }
    return _buildTable(context, provider, auth, isDark, const {});
  }

  Widget _buildTable(
    BuildContext context,
    ChallanProvider provider,
    AuthProvider auth,
    bool isDark,
    Map<String, double> customWidths,
  ) {
    double colW(String col, double def) =>
        (customWidths[col] ?? def).clamp(24.0, 400.0);
    int colFlex(String col, int def) => customWidths.containsKey(col)
        ? (customWidths[col]! / 28.0).round().clamp(1, 16)
        : def;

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

    final effectiveOrder = <String>[
      for (final c in columnOrder)
        if (defaultColumnOrder.contains(c)) c,
      for (final c in defaultColumnOrder)
        if (!columnOrder.contains(c)) c,
    ];
    final visibleCols = effectiveOrder
        .where((c) => !hiddenColumns.contains(c))
        .toList(growable: false);
    final activeCols = visibleCols.isEmpty ? effectiveOrder : visibleCols;

    Widget buildHeaderCol(String col) {
      switch (col) {
        case AppStrings.colHash:
          return SizedBox(
            width: colW(AppStrings.colHash, 44),
            child: const AppTableHeaderCell(
              AppStrings.colHash,
              alignment: Alignment.center,
            ),
          );
        case AppStrings.colPartyName:
          return Expanded(
            flex: colFlex(AppStrings.colPartyName, 4),
            child: const AppTableHeaderCell(AppStrings.colPartyName),
          );
        case AppStrings.colPhone:
          return Expanded(
            flex: colFlex(AppStrings.colPhone, 3),
            child: const AppTableHeaderCell(AppStrings.colPhone),
          );
        case AppStrings.colCityAddress:
          return Expanded(
            flex: colFlex(AppStrings.colCityAddress, 3),
            child: const AppTableHeaderCell(AppStrings.colCityAddress),
          );
        case AppStrings.colGstNumber:
          return Expanded(
            flex: colFlex(AppStrings.colGstNumber, 3),
            child: const AppTableHeaderCell(AppStrings.colGstNumber),
          );
        case AppStrings.colTotalBilled:
          return Expanded(
            flex: colFlex(AppStrings.colTotalBilled, 3),
            child: const AppTableHeaderCell(
              AppStrings.colTotalBilled,
              alignment: Alignment.centerRight,
            ),
          );
        case AppStrings.colBalanceDue:
          return Expanded(
            flex: colFlex(AppStrings.colBalanceDue, 3),
            child: const AppTableHeaderCell(
              AppStrings.colBalanceDue,
              alignment: Alignment.centerRight,
            ),
          );
        case AppStrings.colEntriesCount:
          return SizedBox(
            width: colW(AppStrings.colEntriesCount, 75),
            child: const AppTableHeaderCell(
              AppStrings.colEntriesCount,
              alignment: Alignment.center,
            ),
          );
        case AppStrings.colMore:
        default:
          return SizedBox(
            width: colW(AppStrings.colMore, 54),
            child: const AppTableHeaderCell(
              AppStrings.colMore,
              alignment: Alignment.center,
            ),
          );
      }
    }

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
          for (final col in activeCols) buildHeaderCol(col),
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
                    for (final col in activeCols)
                      if (col == AppStrings.colHash)
                        SizedBox(
                          width: colW(AppStrings.colHash, 44),
                          child: Center(
                            child: Text(
                              '${startSerialIndex + index + 1}',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.grey),
                            ),
                          ),
                        )
                      else if (col == AppStrings.colPartyName)
                        Expanded(
                          flex: colFlex(AppStrings.colPartyName, 4),
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  provider.formatCasedText(party.name),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              CloudSyncRecordIcon(
                                recordId: party.id,
                                timestamp: party.createdAt,
                                size: 12,
                              ),
                            ],
                          ),
                        )
                      else if (col == AppStrings.colPhone)
                        Expanded(
                          flex: colFlex(AppStrings.colPhone, 3),
                          child: Text(
                            party.phone.isNotEmpty ? party.phone : '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: party.phone.isNotEmpty ? null : AppColors.grey,
                            ),
                          ),
                        )
                      else if (col == AppStrings.colCityAddress)
                        Expanded(
                          flex: colFlex(AppStrings.colCityAddress, 3),
                          child: Text(
                            party.address.isNotEmpty ? provider.formatCasedText(party.address) : '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: party.address.isNotEmpty ? null : AppColors.grey,
                            ),
                          ),
                        )
                      else if (col == AppStrings.colGstNumber)
                        Expanded(
                          flex: colFlex(AppStrings.colGstNumber, 3),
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
                        )
                      else if (col == AppStrings.colTotalBilled)
                        Expanded(
                          flex: colFlex(AppStrings.colTotalBilled, 3),
                          child: AppTableAmountCell(
                            text: stats.totalBilled > 0 ? Formatters.currency(stats.totalBilled) : '-',
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      else if (col == AppStrings.colBalanceDue)
                        Expanded(
                          flex: colFlex(AppStrings.colBalanceDue, 3),
                          child: AppTableAmountCell(
                            text: stats.totalDue > 0 ? Formatters.currency(stats.totalDue) : '-',
                            fontWeight: FontWeight.bold,
                            color: stats.totalDue > 0 ? AppColors.warningText : AppColors.grey,
                          ),
                        )
                      else if (col == AppStrings.colEntriesCount)
                        SizedBox(
                          width: colW(AppStrings.colEntriesCount, 75),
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
                        )
                      else if (col == AppStrings.colMore)
                        SizedBox(
                          width: colW(AppStrings.colMore, 54),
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

