import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/password_confirmation_dialog.dart';

class RecycleBinView extends StatefulWidget {
  const RecycleBinView({super.key});

  @override
  State<RecycleBinView> createState() => _RecycleBinViewState();
}

class _RecycleBinViewState extends State<RecycleBinView> {
  final NumberFormat _currencyFormat =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
  final DateFormat _dateFormat = DateFormat('dd MMM yyyy');
  final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');
  int _selectedChallanIdx = -1;
  int _selectedPartyIdx = -1;

  Future<void> _shareRecycleBinPdf(BuildContext context) async {
    final provider = context.read<ChallanProvider>();
    final rows = <List<String>>[];
    int idx = 1;
    for (final c in provider.deletedChallans) {
      rows.add([
        '${idx++}',
        'Challan',
        '#${c.challanNo} - ${c.partyName}',
        'Rs. ${Formatters.currencyPdf(c.finalAmount)}',
        c.deletedAt != null ? _dateFormat.format(c.deletedAt!) : '-',
      ]);
    }
    for (final p in provider.deletedParties) {
      rows.add([
        '${idx++}',
        'Party',
        p.name,
        p.phone.isNotEmpty ? p.phone : '-',
        p.deletedAt != null ? _dateFormat.format(p.deletedAt!) : '-',
      ]);
    }
    await ExportService.shareGenericTablePdf(
      title: 'RECYCLE BIN ARCHIVE',
      subtitle: '${rows.length} Deleted Items',
      headers: ['#', 'Type', 'Name / Reference', 'Amount / Contact', 'Deleted On'],
      rows: rows,
      filename: 'OM_Mavtar_RecycleBin_${DateTime.now().millisecondsSinceEpoch}.pdf',
      companyName: provider.companyName,
      companyTagline: provider.companyTagline,
    );
  }

  Future<void> _confirmEmptyBin() async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: AppStrings.emptyRecycleBin,
      message: 'Enter password to permanently erase ALL bin items.',
      actionLabel: 'Empty Permanently',
      icon: Icons.delete_sweep,
      iconColor: AppColors.warningText,
    );

    if (!confirmed || !mounted) return;

    await context.read<ChallanProvider>().emptyRecycleBin();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Recycle Bin emptied permanently.'),
          backgroundColor: AppColors.primaryDark,
        ),
      );
    }
  }

  Future<void> _confirmPermanentDeleteChallan(ChallanEntry challan) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Permanently Erase Challan',
      message: 'Enter password to erase Challan #${challan.challanNo}.',
      actionLabel: 'Erase Permanently',
      icon: Icons.delete_forever,
      iconColor: AppColors.warningText,
    );

    if (!confirmed || !mounted) return;

    await context.read<ChallanProvider>().deletePermanentlyChallan(challan.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Challan #${challan.challanNo} permanently deleted.'),
          backgroundColor: AppColors.warningText,
        ),
      );
    }
  }

  Future<void> _confirmPermanentDeleteParty(Party party) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Permanently Erase Party',
      message: 'Enter password to erase "${party.name}".',
      actionLabel: 'Erase Permanently',
      icon: Icons.delete_forever,
      iconColor: AppColors.warningText,
    );

    if (!confirmed || !mounted) return;

    await context.read<ChallanProvider>().deletePermanentlyParty(party.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Party "${party.name}" permanently deleted.'),
          backgroundColor: AppColors.warningText,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
    final deletedChallans = provider.deletedChallans;
    final deletedParties = provider.deletedParties;
    final totalDeleted = deletedChallans.length + deletedParties.length;
    final isMobile = MediaQuery.of(context).size.width < 600;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                AppStrings.recycleBinTitle,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              Text(
                AppStrings.recycleBinSubtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.mutedBodyText(context),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: Icon(Icons.picture_as_pdf, color: AppColors.primary),
              tooltip: AppStrings.shareRecycleBinPdf,
              onPressed: () => _shareRecycleBinPdf(context),
            ),
            if (totalDeleted > 0 && auth.canPurgeRecycleBin)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: isMobile
                    ? IconButton(
                        icon: const Icon(
                          Icons.delete_forever,
                          color: AppColors.warningText,
                        ),
                        tooltip: AppStrings.emptyRecycleBin,
                        onPressed: _confirmEmptyBin,
                      )
                    : AppDangerButton(
                        icon: Icons.delete_forever,
                        label: AppStrings.emptyRecycleBin,
                        onPressed: _confirmEmptyBin,
                      ),
              ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.receipt_long, size: 18),
                    const SizedBox(width: 8),
                    Text('Deleted Challans (${deletedChallans.length})'),
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.people, size: 18),
                    const SizedBox(width: 8),
                    Text('Deleted Parties (${deletedParties.length})'),
                  ],
                ),
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Padding(
              padding: EdgeInsets.all(isMobile ? 10 : 16),
              child: AppExcelDataGrid<ChallanEntry>(
                items: deletedChallans,
                minWidth: 720,
                selectedIndex: _selectedChallanIdx,
                onSelectIndex: (i) => setState(() => _selectedChallanIdx = i),
                onActivate: auth.canRestoreFromBin
                    ? (c) async {
                        await provider.restoreChallan(c.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Challan #${c.challanNo} restored.'),
                            ),
                          );
                        }
                      }
                    : null,
                onDelete: auth.canPurgeRecycleBin
                    ? _confirmPermanentDeleteChallan
                    : null,
                emptyMessage: AppStrings.recycleBinEmptyTitle,
                columns: [
                  AppExcelColumn<ChallanEntry>(
                    label: '#',
                    fixedWidth: 36,
                    cellBuilder: (ctx, _, idx) => Text(
                      '${idx + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.mutedBodyText(ctx),
                      ),
                    ),
                  ),
                  AppExcelColumn<ChallanEntry>(
                    label: 'Challan #',
                    flex: 2,
                    cellBuilder: (_, c, _) => Text(
                      '#${c.challanNo}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  AppExcelColumn<ChallanEntry>(
                    label: 'Party',
                    flex: 4,
                    cellBuilder: (_, c, _) => Text(
                      c.partyName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  AppExcelColumn<ChallanEntry>(
                    label: 'Date',
                    flex: 2,
                    cellBuilder: (_, c, _) => Text(
                      _dateFormat.format(c.date),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  AppExcelColumn<ChallanEntry>(
                    label: 'Final Amt',
                    flex: 2,
                    align: TextAlign.right,
                    cellBuilder: (_, c, _) => Text(
                      _currencyFormat.format(c.finalAmount),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  AppExcelColumn<ChallanEntry>(
                    label: 'Deleted On',
                    flex: 3,
                    cellBuilder: (ctx, c, _) => Text(
                      c.deletedAt != null
                          ? _dateTimeFormat.format(c.deletedAt!)
                          : 'Recently',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.mutedBodyText(ctx),
                      ),
                    ),
                  ),
                  AppExcelColumn<ChallanEntry>(
                    label: 'Actions',
                    fixedWidth: 104,
                    align: TextAlign.right,
                    cellBuilder: (_, c, _) => Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (auth.canRestoreFromBin)
                          IconButton(
                            tooltip: AppStrings.restore,
                            icon: Icon(
                              Icons.restore_from_trash,
                              size: 17,
                              color: AppColors.primary,
                            ),
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            onPressed: () async {
                              await provider.restoreChallan(c.id);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Challan #${c.challanNo} restored.',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                        if (auth.canPurgeRecycleBin)
                          IconButton(
                            tooltip: AppStrings.deletePermanently,
                            icon: const Icon(
                              Icons.delete_forever,
                              size: 17,
                              color: AppColors.warningText,
                            ),
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            onPressed: () => _confirmPermanentDeleteChallan(c),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(isMobile ? 10 : 16),
              child: AppExcelDataGrid<Party>(
                items: deletedParties,
                minWidth: 680,
                selectedIndex: _selectedPartyIdx,
                onSelectIndex: (i) => setState(() => _selectedPartyIdx = i),
                onActivate: auth.canRestoreFromBin
                    ? (p) async {
                        await provider.restoreParty(p.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('${p.name} restored.')),
                          );
                        }
                      }
                    : null,
                onDelete: auth.canPurgeRecycleBin
                    ? _confirmPermanentDeleteParty
                    : null,
                emptyMessage: AppStrings.noDeletedPartiesTitle,
                columns: [
                  AppExcelColumn<Party>(
                    label: '#',
                    fixedWidth: 36,
                    cellBuilder: (ctx, _, idx) => Text(
                      '${idx + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.mutedBodyText(ctx),
                      ),
                    ),
                  ),
                  AppExcelColumn<Party>(
                    label: 'Party Name',
                    flex: 4,
                    cellBuilder: (_, p, _) => Text(
                      p.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  AppExcelColumn<Party>(
                    label: 'Phone / GST',
                    flex: 3,
                    cellBuilder: (_, p, _) => Text(
                      [
                        if (p.phone.isNotEmpty) p.phone,
                        if (p.gstNumber.isNotEmpty) p.gstNumber,
                      ].join(' • ').isEmpty
                          ? '-'
                          : [
                              if (p.phone.isNotEmpty) p.phone,
                              if (p.gstNumber.isNotEmpty) p.gstNumber,
                            ].join(' • '),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  AppExcelColumn<Party>(
                    label: 'Deleted On',
                    flex: 3,
                    cellBuilder: (ctx, p, _) => Text(
                      p.deletedAt != null
                          ? _dateTimeFormat.format(p.deletedAt!)
                          : 'Recently',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.mutedBodyText(ctx),
                      ),
                    ),
                  ),
                  AppExcelColumn<Party>(
                    label: 'Actions',
                    fixedWidth: 104,
                    align: TextAlign.right,
                    cellBuilder: (_, p, _) => Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (auth.canRestoreFromBin)
                          IconButton(
                            tooltip: AppStrings.restore,
                            icon: Icon(
                              Icons.restore_from_trash,
                              size: 17,
                              color: AppColors.primary,
                            ),
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            onPressed: () async {
                              await provider.restoreParty(p.id);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('${p.name} restored.')),
                                );
                              }
                            },
                          ),
                        if (auth.canPurgeRecycleBin)
                          IconButton(
                            tooltip: AppStrings.deletePermanently,
                            icon: const Icon(
                              Icons.delete_forever,
                              size: 17,
                              color: AppColors.warningText,
                            ),
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            onPressed: () => _confirmPermanentDeleteParty(p),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

}
