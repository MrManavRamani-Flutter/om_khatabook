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
            _buildDeletedTab<ChallanEntry>(
              context: context,
              items: deletedChallans,
              countText: '${deletedChallans.length} deleted challans',
              emptyIcon: Icons.delete_outline,
              emptyTitle: AppStrings.recycleBinEmptyTitle,
              emptySubtitle: AppStrings.recycleBinEmptySubtitle,
              itemBuilder: (c, isNarrow) {
                final deletedTime = c.deletedAt != null
                    ? _dateTimeFormat.format(c.deletedAt!)
                    : 'Recently';
                return _buildTrashItemTile(
                  context: context,
                  auth: auth,
                  isMobile: isNarrow,
                  leadingIcon: Icons.receipt_outlined,
                  title: 'Challan #${c.challanNo}',
                  subtitle:
                      '${c.partyName} • ${_dateFormat.format(c.date)}\n${_currencyFormat.format(c.finalAmount)} • $deletedTime',
                  onRestore: () async {
                    await provider.restoreChallan(c.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Challan #${c.challanNo} restored.')),
                      );
                    }
                  },
                  onDeleteForever: () => _confirmPermanentDeleteChallan(c),
                );
              },
            ),
            _buildDeletedTab<Party>(
              context: context,
              items: deletedParties,
              countText: '${deletedParties.length} deleted parties',
              emptyIcon: Icons.people_outline,
              emptyTitle: AppStrings.noDeletedPartiesTitle,
              emptySubtitle: AppStrings.noDeletedPartiesSubtitle,
              itemBuilder: (p, isNarrow) {
                final deletedTime = p.deletedAt != null
                    ? _dateTimeFormat.format(p.deletedAt!)
                    : 'Recently';
                final meta = [
                  if (p.phone.isNotEmpty) 'Phone: ${p.phone}',
                  if (p.gstNumber.isNotEmpty) 'GST: ${p.gstNumber}',
                  if (p.address.isNotEmpty) 'Address: ${p.address}',
                ].join(' • ');
                return _buildTrashItemTile(
                  context: context,
                  auth: auth,
                  isMobile: isNarrow,
                  leadingIcon: Icons.person_off_outlined,
                  title: p.name,
                  subtitle:
                      '${meta.isNotEmpty ? "$meta\n" : ""}Deleted: $deletedTime',
                  onRestore: () async {
                    await provider.restoreParty(p.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${p.name} restored.')),
                      );
                    }
                  },
                  onDeleteForever: () => _confirmPermanentDeleteParty(p),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeletedTab<T>({
    required BuildContext context,
    required List<T> items,
    required String countText,
    required IconData emptyIcon,
    required String emptyTitle,
    required String emptySubtitle,
    required Widget Function(T item, bool isMobile) itemBuilder,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AppEmptyState(
            icon: emptyIcon,
            title: emptyTitle,
            subtitle: emptySubtitle,
          ),
        ),
      );
    }

    final isMobile = MediaQuery.of(context).size.width < 600;

    return Column(
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20, vertical: 10),
          color: Theme.of(context).cardColor,
          child: Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(countText, style: const TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.all(isMobile ? 10 : 16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, index) => itemBuilder(items[index], isMobile),
          ),
        ),
      ],
    );
  }

  Widget _buildTrashItemTile({
    required BuildContext context,
    required AuthProvider auth,
    required bool isMobile,
    required IconData leadingIcon,
    required String title,
    required String subtitle,
    required VoidCallback onRestore,
    required VoidCallback onDeleteForever,
  }) {
    return AppListTile(
      leadingIcon: isMobile ? null : leadingIcon,
      leadingColor: AppColors.grey,
      title: title,
      subtitle: subtitle,
      titleTrailingBadge: const AppStatusBadge(
        label: AppStrings.deletedTag,
        color: AppColors.warningAccent,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (auth.canRestoreFromBin)
            isMobile
                ? IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      padding: const EdgeInsets.all(8),
                      minimumSize: const Size(36, 36),
                    ),
                    icon: const Icon(Icons.restore_from_trash, size: 18),
                    tooltip: AppStrings.restore,
                    onPressed: onRestore,
                  )
                : AppPrimaryButton(
                    icon: Icons.restore_from_trash,
                    label: AppStrings.restore,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    onPressed: onRestore,
                  ),
          if (auth.canPurgeRecycleBin) ...[
            SizedBox(width: isMobile ? 4 : 8),
            IconButton(
              icon: const Icon(
                Icons.delete_forever,
                color: AppColors.warningText,
                size: 20,
              ),
              tooltip: AppStrings.deletePermanently,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: onDeleteForever,
            ),
          ],
        ],
      ),
    );
  }
}
