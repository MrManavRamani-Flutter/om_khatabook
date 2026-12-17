import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/audit_log_entry.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/common/app_ui.dart';

enum AuditLogPeriod {
  last2Days(AppStrings.filterLast2Days),
  today(AppStrings.filterToday),
  last7Days(AppStrings.filterLast7Days),
  all(AppStrings.filterAllLogs);

  final String label;
  const AuditLogPeriod(this.label);
}

class AuditLogView extends StatefulWidget {
  const AuditLogView({super.key});

  @override
  State<AuditLogView> createState() => _AuditLogViewState();
}

class _AuditLogViewState extends State<AuditLogView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  AuditAction? _selectedAction;
  AuditEntityType? _selectedEntityType;
  AuditLogPeriod _selectedPeriod = AuditLogPeriod.last2Days;
  bool _isExporting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AuditLogEntry> _filterByPeriod(List<AuditLogEntry> logs) {
    if (_selectedPeriod == AuditLogPeriod.all) return logs;
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final cutoff = switch (_selectedPeriod) {
      AuditLogPeriod.today => startOfToday,
      AuditLogPeriod.last2Days => startOfToday.subtract(const Duration(days: 1)),
      AuditLogPeriod.last7Days => startOfToday.subtract(const Duration(days: 6)),
      AuditLogPeriod.all => DateTime.fromMillisecondsSinceEpoch(0),
    };
    return logs.where((l) => !l.timestamp.isBefore(cutoff)).toList();
  }

  Future<void> _exportToExcel(List<AuditLogEntry> logs) async {
    if (logs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.auditNoExportMsg)),
      );
      return;
    }

    setState(() => _isExporting = true);
    try {
      final path = await ExportService.exportAuditLogsToExcel(logs: logs);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: AppColors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text('Audit log exported to:\n$path')),
              ],
            ),
            backgroundColor: AppColors.successText,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export failed: $e'),
            backgroundColor: AppColors.warningText,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _showClearConfirm(BuildContext context, ChallanProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.warningText),
            SizedBox(width: 8),
            Text(AppStrings.auditClearDialogTitle),
          ],
        ),
        content: const Text(AppStrings.auditClearDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          AppDangerButton(
            label: AppStrings.auditClearConfirmBtn,
            filled: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              provider.clearAuditLogs();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(AppStrings.auditClearedMsg),
                  backgroundColor: AppColors.warningText,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showLogDetail(BuildContext context, AuditLogEntry log) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            _buildActionIconBadge(log.action),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                log.action.label,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppInfoRow(label: 'Timestamp', value: Formatters.dateTime(log.timestamp)),
              AppInfoRow(label: 'Entity Type', value: log.entityType.label),
              AppInfoRow(label: 'Entity / Title', value: log.entityTitle),
              AppInfoRow(label: 'Performed By', value: '${log.performedBy} [${log.userRole}]'),
              const Divider(height: 20),
              const Text(
                'Description:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.grey),
              ),
              const SizedBox(height: 4),
              Text(log.description, style: const TextStyle(fontSize: 13.5, height: 1.4)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
    final isMobile = MediaQuery.of(context).size.width < 768;

    final allLogs = provider.auditLogs;
    final periodLogs = _filterByPeriod(allLogs);

    final filteredLogs = periodLogs.where((l) {
      if (_selectedAction != null && l.action != _selectedAction) return false;
      if (_selectedEntityType != null && l.entityType != _selectedEntityType) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchDesc = l.description.toLowerCase().contains(q);
        final matchTitle = l.entityTitle.toLowerCase().contains(q);
        final matchUser = l.performedBy.toLowerCase().contains(q);
        if (!matchDesc && !matchTitle && !matchUser) return false;
      }
      return true;
    }).toList();

    final totalCreates = periodLogs.where((l) => l.action == AuditAction.create).length;
    final totalUpdates = periodLogs.where((l) => l.action == AuditAction.update).length;
    final totalDeletes = periodLogs
        .where((l) => l.action == AuditAction.softDelete || l.action == AuditAction.permanentDelete)
        .length;
    final totalLogins = periodLogs.where((l) => l.action == AuditAction.login).length;

    final headerActions = [
      AppSecondaryButton(
        label: AppStrings.exportExcel,
        icon: Icons.file_download_outlined,
        isLoading: _isExporting,
        onPressed: _isExporting ? null : () => _exportToExcel(filteredLogs),
      ),
      if (auth.canClearAuditLogs)
        AppDangerButton(
          label: AppStrings.clearLogs,
          icon: Icons.delete_sweep_outlined,
          onPressed: allLogs.isEmpty ? null : () => _showClearConfirm(context, provider),
        ),
    ];

    return Scaffold(
      body: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(
              title: AppStrings.auditLogTitle,
              subtitle: _selectedPeriod == AuditLogPeriod.last2Days
                  ? '${AppStrings.auditLogSubtitle} (${AppStrings.auditLogScopeLast2Days})'
                  : AppStrings.auditLogSubtitle,
              actions: headerActions,
            ),
            const SizedBox(height: 16),

            // KPI CARDS
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                AppKpiCard(
                  width: 175,
                  label: '${AppStrings.auditTotalEvents} (${_selectedPeriod.label})',
                  value: '${periodLogs.length}',
                  icon: Icons.history,
                  color: AppColors.primary,
                ),
                AppKpiCard(
                  width: 175,
                  label: AppStrings.auditCreated,
                  value: '$totalCreates',
                  icon: Icons.add_circle_outline,
                  color: AppColors.successText,
                  onTap: () => setState(() => _selectedAction = AuditAction.create),
                ),
                AppKpiCard(
                  width: 175,
                  label: AppStrings.auditModified,
                  value: '$totalUpdates',
                  icon: Icons.edit_note,
                  color: AppColors.infoBlue,
                  onTap: () => setState(() => _selectedAction = AuditAction.update),
                ),
                AppKpiCard(
                  width: 175,
                  label: AppStrings.auditDeletedPurged,
                  value: '$totalDeletes',
                  icon: Icons.delete_outline,
                  color: AppColors.warningText,
                  onTap: () => setState(() => _selectedAction = AuditAction.softDelete),
                ),
                AppKpiCard(
                  width: 175,
                  label: AppStrings.auditLogins,
                  value: '$totalLogins',
                  icon: Icons.login,
                  color: AppColors.purpleAccent,
                  onTap: () => setState(() => _selectedAction = AuditAction.login),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // SEARCH, PERIOD (DEFAULT: LAST 2 DAYS), & ACTION FILTER TOOLBAR
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AppSearchField(
                          controller: _searchController,
                          hintText: AppStrings.auditSearchHint,
                          currentQuery: _searchQuery,
                          onChanged: (val) => setState(() => _searchQuery = val.trim()),
                          onClear: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      DropdownButton<AuditEntityType?>(
                        value: _selectedEntityType,
                        hint: const Text(AppStrings.auditEntityAllHint),
                        isDense: true,
                        underline: const SizedBox(),
                        items: [
                          const DropdownMenuItem(value: null, child: Text(AppStrings.auditAllEntities)),
                          ...AuditEntityType.values.map(
                            (e) => DropdownMenuItem(value: e, child: Text(e.label)),
                          ),
                        ],
                        onChanged: (val) => setState(() => _selectedEntityType = val),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        AppStrings.periodLabel,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.grey),
                      ),
                      for (final period in AuditLogPeriod.values)
                        AppFilterChip(
                          label: period.label,
                          selected: _selectedPeriod == period,
                          onSelected: (_) => setState(() => _selectedPeriod = period),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _buildActionFilterChip(AppStrings.auditAllActions, null),
                      _buildActionFilterChip('Created', AuditAction.create),
                      _buildActionFilterChip('Updated', AuditAction.update),
                      _buildActionFilterChip('Moved to Bin', AuditAction.softDelete),
                      _buildActionFilterChip('Restored', AuditAction.restore),
                      _buildActionFilterChip('Purged', AuditAction.permanentDelete),
                      _buildActionFilterChip('Logins', AuditAction.login),
                      _buildActionFilterChip('Exports', AuditAction.exportReport),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // AUDIT LOG LIST
            Expanded(
              child: filteredLogs.isEmpty
                  ? AppEmptyState(
                      icon: Icons.history_toggle_off,
                      title: AppStrings.auditEmptyTitle,
                      subtitle: AppStrings.auditEmptySubtitle,
                      action: _selectedPeriod != AuditLogPeriod.all
                          ? AppSecondaryButton(
                              label: AppStrings.filterAllLogs,
                              icon: Icons.history,
                              onPressed: () => setState(() => _selectedPeriod = AuditLogPeriod.all),
                            )
                          : null,
                    )
                  : ListView.separated(
                      itemCount: filteredLogs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final log = filteredLogs[index];
                        return _buildLogTile(context, log);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogTile(BuildContext context, AuditLogEntry log) {
    return AppListTile(
      leading: _buildActionIconBadge(log.action),
      title: log.entityTitle.isNotEmpty ? log.entityTitle : log.entityType.label,
      subtitle: log.description,
      titleTrailingBadge: AppStatusBadge(
        label: log.entityType.label,
        color: AppColors.slateText,
        backgroundColor: AppColors.dividerLine(context, alpha: 0.1),
        compact: true,
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppStatusBadge(
            label: '${log.performedBy} [${log.userRole}]',
            color: AppColors.primary,
            compact: true,
          ),
          const SizedBox(height: 4),
          Text(
            Formatters.dateTime(log.timestamp),
            style: TextStyle(fontSize: 11, color: AppColors.mutedBodyText(context)),
          ),
        ],
      ),
      onTap: () => _showLogDetail(context, log),
    );
  }

  Widget _buildActionFilterChip(String label, AuditAction? action) {
    return AppFilterChip(
      label: label,
      selected: _selectedAction == action,
      onSelected: (_) => setState(() => _selectedAction = action),
    );
  }

  Widget _buildActionIconBadge(AuditAction action) {
    final (IconData icon, Color color) = switch (action) {
      AuditAction.create => (Icons.add_circle, AppColors.successText),
      AuditAction.update => (Icons.edit, AppColors.infoBlue),
      AuditAction.softDelete => (Icons.delete_outline, AppColors.amberAccent),
      AuditAction.restore => (Icons.restore, AppColors.successText),
      AuditAction.permanentDelete => (Icons.delete_forever, AppColors.warningText),
      AuditAction.login => (Icons.login, AppColors.purpleAccent),
      AuditAction.logout => (Icons.logout, AppColors.grey),
      AuditAction.exportReport || AuditAction.taxInvoicePrint => (Icons.file_download, AppColors.primary),
      AuditAction.settingsChange => (Icons.settings, AppColors.slateText),
    };

    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}
