import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../models/payment_receive_entry.dart';
import '../models/repeated_design.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/app_snack_bar.dart';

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
  int _selectedPaymentIdx = -1;
  int _selectedDesignIdx = -1;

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
    for (final pr in provider.deletedPaymentReceives) {
      rows.add([
        '${idx++}',
        'Payment',
        '${pr.partyName} (${pr.gstBillNo.isEmpty ? pr.paymentMode.toUpperCase() : pr.gstBillNo})',
        'Rs. ${Formatters.currencyPdf(pr.effectiveFinalAmount)}',
        pr.deletedAt != null ? _dateFormat.format(pr.deletedAt!) : '-',
      ]);
    }
    for (final rd in provider.deletedRepeatedDesigns) {
      rows.add([
        '${idx++}',
        'Design',
        '${rd.designNo} - ${rd.partyName}',
        'Rs. ${Formatters.currencyPdf(rd.fixedRate)}',
        rd.deletedAt != null ? _dateFormat.format(rd.deletedAt!) : '-',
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
      AppSnackBar.showRaw(context, 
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
      AppSnackBar.showRaw(context, 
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
      AppSnackBar.showRaw(context, 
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
    final auth = context.read<AuthProvider>();
    final deletedChallans = provider.deletedChallans;
    final deletedParties = provider.deletedParties;
    final deletedPayments = provider.deletedPaymentReceives;
    final deletedDesigns = provider.deletedRepeatedDesigns;
    final totalDeleted = deletedChallans.length +
        deletedParties.length +
        deletedPayments.length +
        deletedDesigns.length;
    final isMobile = MediaQuery.of(context).size.width < 600;

    return DefaultTabController(
      length: 4,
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
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.payments_outlined, size: 18),
                    const SizedBox(width: 8),
                    Text('Deleted Payments (${deletedPayments.length})'),
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.design_services_outlined, size: 18),
                    const SizedBox(width: 8),
                    Text('Deleted Designs (${deletedDesigns.length})'),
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
                persistenceKey: 'recycle_bin_challans_v1',
                fitToWidth: true,
                items: deletedChallans,
                minWidth: 720,
                selectedIndex: _selectedChallanIdx,
                onSelectIndex: (i) => setState(() => _selectedChallanIdx = i),
                onActivate: auth.canRestoreFromBin
                    ? (c) async {
                        await provider.restoreChallan(c.id);
                        if (context.mounted) {
                          AppSnackBar.showRaw(context, 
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
                                AppSnackBar.showRaw(context, 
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
                persistenceKey: 'recycle_bin_parties_v1',
                fitToWidth: true,
                items: deletedParties,
                minWidth: 680,
                selectedIndex: _selectedPartyIdx,
                onSelectIndex: (i) => setState(() => _selectedPartyIdx = i),
                onActivate: auth.canRestoreFromBin
                    ? (p) async {
                        await provider.restoreParty(p.id);
                        if (context.mounted) {
                          AppSnackBar.showRaw(context, 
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
                                AppSnackBar.showRaw(context, 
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
            Padding(
              padding: EdgeInsets.all(isMobile ? 10 : 16),
              child: AppExcelDataGrid<PaymentReceiveEntry>(
                persistenceKey: 'recycle_bin_payments_v1',
                fitToWidth: true,
                items: deletedPayments,
                minWidth: 720,
                selectedIndex: _selectedPaymentIdx,
                onSelectIndex: (i) => setState(() => _selectedPaymentIdx = i),
                emptyMessage: 'No deleted Payment Receive entries in Recycle Bin.',
                columns: [
                  AppExcelColumn<PaymentReceiveEntry>(
                    label: '#',
                    fixedWidth: 42,
                    align: TextAlign.center,
                    cellBuilder: (_, _, i) => Text('${i + 1}', style: const TextStyle(fontSize: 12)),
                  ),
                  AppExcelColumn<PaymentReceiveEntry>(
                    label: 'DATE',
                    fixedWidth: 96,
                    cellBuilder: (_, pr, _) => Text(
                      Formatters.shortDate(pr.aavelDate),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  AppExcelColumn<PaymentReceiveEntry>(
                    label: 'PARTY',
                    flex: 3,
                    cellBuilder: (_, pr, _) => Text(
                      pr.partyName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                  AppExcelColumn<PaymentReceiveEntry>(
                    label: 'GST / CHALLAN',
                    flex: 2,
                    cellBuilder: (_, pr, _) => Text(
                      pr.linkedChallanNos.isNotEmpty
                          ? '${pr.gstBillNo} (Ch #${pr.linkedChallanNos.join(', #')})'
                          : (pr.gstBillNo.isEmpty ? '-' : pr.gstBillNo),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  AppExcelColumn<PaymentReceiveEntry>(
                    label: 'FINAL AMT',
                    fixedWidth: 110,
                    align: TextAlign.right,
                    cellBuilder: (_, pr, _) => Text(
                      Formatters.currency(pr.effectiveFinalAmount, showDecimals: true),
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  AppExcelColumn<PaymentReceiveEntry>(
                    label: 'DELETED ON',
                    fixedWidth: 120,
                    cellBuilder: (_, pr, _) => Text(
                      pr.deletedAt != null ? _dateTimeFormat.format(pr.deletedAt!) : '-',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  AppExcelColumn<PaymentReceiveEntry>(
                    label: 'ACTIONS',
                    fixedWidth: 90,
                    cellBuilder: (_, pr, _) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (auth.canRestoreFromBin)
                          IconButton(
                            tooltip: 'Restore',
                            icon: Icon(Icons.restore, size: 17, color: AppColors.primary),
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            onPressed: () async {
                              await provider.restorePaymentReceiveEntry(pr.id);
                              if (context.mounted) {
                                AppSnackBar.show(
                                  context,
                                  message: 'Payment Receive for "${pr.partyName}" restored.',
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
                            onPressed: () async {
                              final ok = await promptPasswordConfirmation(
                                context,
                                title: 'Permanently Erase Payment Receive',
                                message:
                                    'Permanently delete payment for "${pr.partyName}" (${Formatters.currency(pr.effectiveFinalAmount)})?',
                                actionLabel: 'Delete Permanently',
                                icon: Icons.delete_forever,
                                iconColor: AppColors.warningText,
                              );
                              if (!ok || !context.mounted) return;
                              await provider.permanentlyDeletePaymentReceiveEntry(pr.id);
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(isMobile ? 10 : 16),
              child: AppExcelDataGrid<RepeatedDesign>(
                persistenceKey: 'recycle_bin_designs_v1',
                fitToWidth: true,
                items: deletedDesigns,
                minWidth: 720,
                selectedIndex: _selectedDesignIdx,
                onSelectIndex: (i) => setState(() => _selectedDesignIdx = i),
                emptyMessage: 'No deleted Repeated Designs in Recycle Bin.',
                columns: [
                  AppExcelColumn<RepeatedDesign>(
                    label: '#',
                    fixedWidth: 42,
                    align: TextAlign.center,
                    cellBuilder: (_, _, i) => Text('${i + 1}', style: const TextStyle(fontSize: 12)),
                  ),
                  AppExcelColumn<RepeatedDesign>(
                    label: 'PARTY',
                    flex: 2,
                    cellBuilder: (_, rd, _) => Text(
                      rd.partyName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                  AppExcelColumn<RepeatedDesign>(
                    label: 'DESIGN NO.',
                    flex: 2,
                    cellBuilder: (_, rd, _) => Text(
                      rd.size.isNotEmpty ? '${rd.designNo} (${rd.size})' : rd.designNo,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  AppExcelColumn<RepeatedDesign>(
                    label: 'RATE',
                    fixedWidth: 96,
                    align: TextAlign.right,
                    cellBuilder: (_, rd, _) => Text(
                      Formatters.currency(rd.fixedRate),
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  AppExcelColumn<RepeatedDesign>(
                    label: 'DELETED ON',
                    fixedWidth: 120,
                    cellBuilder: (_, rd, _) => Text(
                      rd.deletedAt != null ? _dateTimeFormat.format(rd.deletedAt!) : '-',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  AppExcelColumn<RepeatedDesign>(
                    label: 'ACTIONS',
                    fixedWidth: 90,
                    cellBuilder: (_, rd, _) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (auth.canRestoreFromBin)
                          IconButton(
                            tooltip: 'Restore',
                            icon: Icon(Icons.restore, size: 17, color: AppColors.primary),
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            onPressed: () async {
                              await provider.restoreRepeatedDesign(rd.id);
                              if (context.mounted) {
                                AppSnackBar.show(
                                  context,
                                  message: 'Design "${rd.designNo}" restored.',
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
                            onPressed: () async {
                              final ok = await promptPasswordConfirmation(
                                context,
                                title: 'Permanently Erase Design',
                                message:
                                    'Permanently delete Repeated Design "${rd.designNo}" for "${rd.partyName}"?',
                                actionLabel: 'Delete Permanently',
                                icon: Icons.delete_forever,
                                iconColor: AppColors.warningText,
                              );
                              if (!ok || !context.mounted) return;
                              await provider.permanentlyDeleteRepeatedDesign(rd.id);
                            },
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
