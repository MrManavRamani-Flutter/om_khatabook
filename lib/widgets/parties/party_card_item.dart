import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../models/party.dart';
import '../../providers/auth_provider.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/app_ui.dart';
import 'party_stats_summary.dart';

/// Card view item for Parties Directory (responsive mobile & desktop).
class PartyCardItem extends StatelessWidget {
  final Party party;
  final PartyLedgerStats stats;
  final VoidCallback onOpenLedger;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const PartyCardItem({
    super.key,
    required this.party,
    required this.stats,
    required this.onOpenLedger,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
    final isMobileCard = MediaQuery.of(context).size.width < 700;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppCard(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: EdgeInsets.all(isMobileCard ? 12 : 16),
      onTap: onOpenLedger,
      child: isMobileCard
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                      foregroundColor: AppColors.primary,
                      child: Text(
                        party.name.isNotEmpty ? party.name[0].toUpperCase() : 'P',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            provider.formatCasedText(party.name),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (party.phone.isNotEmpty ||
                              party.gstNumber.isNotEmpty ||
                              party.address.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (party.gstNumber.isNotEmpty)
                                  AppStatusBadge(
                                    label: 'GST: ${party.gstNumber}',
                                    color: AppColors.primary,
                                    compact: true,
                                  ),
                                if (party.phone.isNotEmpty)
                                  Text(
                                    party.phone,
                                    style: TextStyle(fontSize: 11.5, color: AppColors.mutedBodyText(context)),
                                  ),
                                if (party.address.isNotEmpty)
                                  Text(
                                    provider.formatCasedText(party.address),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.mutedBodyText(context, alpha: 0.75),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (auth.canManageParties)
                      PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        icon: const Icon(Icons.more_vert, size: 20),
                        onSelected: (val) {
                          if (val == 'edit') onEdit();
                          if (val == 'delete') onDelete();
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 18),
                                SizedBox(width: 10),
                                Text('Edit Party'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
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
                    Icon(Icons.chevron_right, size: 20, color: AppColors.primary),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.white.withValues(alpha: 0.03) : AppColors.lightScaffold,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.dividerLine(context, alpha: 0.12)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              AppStrings.colEntriesCount,
                              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppColors.grey),
                            ),
                            const SizedBox(height: 2),
                            Text('${stats.challanCount}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Text(
                              AppStrings.colTotalBilled,
                              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppColors.grey),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              Formatters.currency(stats.totalBilled),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              AppStrings.colBalanceDue,
                              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppColors.grey),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              stats.totalDue > 0 ? Formatters.currency(stats.totalDue) : 'Settled',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: stats.totalDue > 0 ? AppColors.warningText : AppColors.successText,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                  foregroundColor: AppColors.primary,
                  child: Text(
                    party.name.isNotEmpty ? party.name[0].toUpperCase() : 'P',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        provider.formatCasedText(party.name),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (party.phone.isNotEmpty)
                            Text('📞 ${party.phone}', style: TextStyle(fontSize: 12, color: AppColors.mutedBodyText(context))),
                          if (party.address.isNotEmpty)
                            Text(
                              '📍 ${provider.formatCasedText(party.address)}',
                              style: TextStyle(fontSize: 12, color: AppColors.mutedBodyText(context)),
                            ),
                          if (party.gstNumber.isNotEmpty)
                            AppStatusBadge(label: 'GSTIN: ${party.gstNumber}', color: AppColors.primary, compact: true),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Formatters.currency(stats.totalBilled),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      stats.totalDue > 0
                          ? '${stats.challanCount} Challans • Due: ${Formatters.currency(stats.totalDue)}'
                          : '${stats.challanCount} Challans • Settled',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: stats.totalDue > 0 ? AppColors.warningText : AppColors.grey,
                      ),
                    ),
                  ],
                ),
                if (auth.canManageParties) ...[
                  const SizedBox(width: 12),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    tooltip: 'Edit Party',
                    onPressed: onEdit,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.warningText),
                    tooltip: AppStrings.delete,
                    onPressed: onDelete,
                  ),
                ],
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 20, color: AppColors.primary),
              ],
            ),
    );
  }
}

/// Compact row item for Parties Directory using [AppListTile].
class PartyCompactItem extends StatelessWidget {
  final Party party;
  final PartyLedgerStats stats;
  final VoidCallback onOpenLedger;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const PartyCompactItem({
    super.key,
    required this.party,
    required this.stats,
    required this.onOpenLedger,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
    final subtitleParts = <String>[
      if (party.phone.isNotEmpty) '📞 ${party.phone}',
      if (party.address.isNotEmpty) '📍 ${provider.formatCasedText(party.address)}',
      if (party.gstNumber.isNotEmpty) 'GST: ${party.gstNumber}',
    ];

    return AppListTile(
      dense: true,
      borderColor: stats.totalDue > 0 ? AppColors.warningBorder : null,
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: AppColors.primary.withValues(alpha: 0.12),
        foregroundColor: AppColors.primary,
        child: Text(
          party.name.isNotEmpty ? party.name[0].toUpperCase() : 'P',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ),
      title: provider.formatCasedText(party.name),
      subtitle: subtitleParts.join(' • '),
      onTap: onOpenLedger,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                Formatters.currency(stats.totalBilled),
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
              Text(
                stats.totalDue > 0
                    ? 'Due: ${Formatters.currency(stats.totalDue)}'
                    : '${stats.challanCount} Challans • Settled',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: stats.totalDue > 0 ? AppColors.warningText : AppColors.grey,
                ),
              ),
            ],
          ),
          if (auth.canManageParties) ...[
            const SizedBox(width: 8),
            IconButton(
              icon: Icon(Icons.edit_outlined, size: 16, color: AppColors.primary),
              tooltip: 'Edit Party',
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(5),
              onPressed: onEdit,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.warningText),
              tooltip: AppStrings.moveToBin,
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(5),
              onPressed: onDelete,
            ),
          ],
        ],
      ),
    );
  }
}

