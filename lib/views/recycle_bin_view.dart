import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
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
      title: 'Empty Recycle Bin',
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
          content: Text('Recycle Bin emptied permanently.'),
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
          backgroundColor: Colors.red.shade800,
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
          backgroundColor: Colors.red.shade800,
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

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Recycle Bin',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              Text(
                'Recover or permanently purge items',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.color
                      ?.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: Icon(Icons.picture_as_pdf, color: AppColors.primary),
              tooltip: 'Share Recycle Bin PDF',
              onPressed: () => _shareRecycleBinPdf(context),
            ),
            if (totalDeleted > 0 && auth.canPurgeRecycleBin)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: MediaQuery.of(context).size.width < 600
                    ? IconButton(
                        icon: const Icon(Icons.delete_forever, color: AppColors.warningText),
                        tooltip: 'Empty Recycle Bin',
                        onPressed: _confirmEmptyBin,
                      )
                    : OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.warningText,
                          side: const BorderSide(color: AppColors.warningText),
                          padding:
                              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                        icon: const Icon(Icons.delete_forever, size: 18),
                        label: const Text(
                          'Empty Recycle Bin',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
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
            // TAB 1: DELETED CHALLANS
            _buildDeletedChallansTab(context, provider, auth, deletedChallans),

            // TAB 2: DELETED PARTIES
            _buildDeletedPartiesTab(context, provider, auth, deletedParties),
          ],
        ),
      ),
    );
  }

  Widget _buildDeletedChallansTab(
    BuildContext context,
    ChallanProvider provider,
    AuthProvider auth,
    List<ChallanEntry> challans,
  ) {
    if (challans.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.delete_outline,
              size: 64,
              color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            const Text(
              'Recycle Bin is Empty',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'No deleted challan records found. Deleted entries will appear here.',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
          ],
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
                child: Text(
                  '${challans.length} deleted challans',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.all(isMobile ? 10 : 16),
            itemCount: challans.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final c = challans[index];
              final deletedTime = c.deletedAt != null
                  ? _dateTimeFormat.format(c.deletedAt!)
                  : 'Recently';

              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color:
                        Theme.of(context).dividerColor.withValues(alpha: 0.2),
                  ),
                ),
                child: Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: 10),
                  child: Row(
                    children: [
                      if (!isMobile) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.receipt_outlined,
                              color: Colors.grey, size: 24),
                        ),
                        const SizedBox(width: 14),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Challan #${c.challanNo}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.red.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'Deleted',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${c.partyName} • ${_dateFormat.format(c.date)}',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Theme.of(context).textTheme.bodySmall?.color,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_currencyFormat.format(c.finalAmount)} • $deletedTime',
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.color
                                    ?.withValues(alpha: 0.7),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (auth.canRestoreFromBin)
                            isMobile
                                ? IconButton.filled(
                                    style: IconButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.all(8),
                                      minimumSize: const Size(36, 36),
                                    ),
                                    icon: const Icon(Icons.restore_from_trash, size: 18),
                                    tooltip: 'Restore',
                                    onPressed: () async {
                                      await provider.restoreChallan(c.id);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                                'Challan #${c.challanNo} restored.'),
                                          ),
                                        );
                                      }
                                    },
                                  )
                                : FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 8),
                                    ),
                                    icon: const Icon(Icons.restore_from_trash, size: 16),
                                    label: const Text('Restore'),
                                    onPressed: () async {
                                      await provider.restoreChallan(c.id);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                                'Challan #${c.challanNo} restored.'),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                          if (auth.canPurgeRecycleBin) ...[
                            SizedBox(width: isMobile ? 4 : 8),
                            IconButton(
                              icon: const Icon(Icons.delete_forever,
                                  color: AppColors.warningText, size: 20),
                              tooltip: 'Delete Permanently',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                              onPressed: () =>
                                  _confirmPermanentDeleteChallan(c),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDeletedPartiesTab(
    BuildContext context,
    ChallanProvider provider,
    AuthProvider auth,
    List<Party> parties,
  ) {
    if (parties.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.people_outline,
              size: 64,
              color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            const Text(
              'No Deleted Parties',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'All party records are active and present in the Parties Directory.',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
          ],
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
                child: Text(
                  '${parties.length} deleted parties',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.all(isMobile ? 10 : 16),
            itemCount: parties.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final p = parties[index];
              final deletedTime = p.deletedAt != null
                  ? _dateTimeFormat.format(p.deletedAt!)
                  : 'Recently';

              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color:
                        Theme.of(context).dividerColor.withValues(alpha: 0.2),
                  ),
                ),
                child: Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: 10),
                  child: Row(
                    children: [
                      if (!isMobile) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.person_off_outlined,
                              color: Colors.grey, size: 24),
                        ),
                        const SizedBox(width: 14),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  p.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.red.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'Deleted',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              [
                                if (p.phone.isNotEmpty) 'Phone: ${p.phone}',
                                if (p.gstNumber.isNotEmpty) 'GST: ${p.gstNumber}',
                                if (p.address.isNotEmpty) 'Address: ${p.address}',
                              ].join(' • '),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Theme.of(context).textTheme.bodySmall?.color,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Deleted: $deletedTime',
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.color
                                    ?.withValues(alpha: 0.7),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (auth.canRestoreFromBin)
                            isMobile
                                ? IconButton.filled(
                                    style: IconButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.all(8),
                                      minimumSize: const Size(36, 36),
                                    ),
                                    icon: const Icon(Icons.restore_from_trash, size: 18),
                                    tooltip: 'Restore',
                                    onPressed: () async {
                                      await provider.restoreParty(p.id);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content:
                                                Text('${p.name} restored.'),
                                          ),
                                        );
                                      }
                                    },
                                  )
                                : FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 8),
                                    ),
                                    icon: const Icon(Icons.restore_from_trash, size: 16),
                                    label: const Text('Restore'),
                                    onPressed: () async {
                                      await provider.restoreParty(p.id);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content:
                                                Text('${p.name} restored.'),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                          if (auth.canPurgeRecycleBin) ...[
                            SizedBox(width: isMobile ? 4 : 8),
                            IconButton(
                              icon: const Icon(Icons.delete_forever,
                                  color: AppColors.warningText, size: 20),
                              tooltip: 'Delete Permanently',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                              onPressed: () =>
                                  _confirmPermanentDeleteParty(p),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
