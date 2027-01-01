import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/repeated_design.dart';
import '../providers/challan_provider.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_design_tokens.dart';
import '../utils/app_shortcuts.dart';
import '../utils/formatters.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/repeated_design_dialog.dart';

class RepeatedDesignsView extends StatefulWidget {
  const RepeatedDesignsView({super.key});

  @override
  State<RepeatedDesignsView> createState() => _RepeatedDesignsViewState();
}

class _RepeatedDesignsViewState extends State<RepeatedDesignsView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _partyFilter = 'ALL';
  int? _selectedIdx;
  final Set<String> _checkedIds = {};
  static const String _gridPersistenceKey = 'repeated_designs_grid_v1';
  static const List<String> _allGridColumns = [
    'SEL',
    '#',
    'PARTY NAME',
    'DESIGN NO.',
    'SIZE',
    'DESCRIPTION',
    'FIXED RATE',
    'ACTIONS',
  ];
  final Set<String> _hiddenColumns = {};
  final List<String> _columnOrder = List<String>.of(_allGridColumns);
  int _gridRevision = 0;

  @override
  void initState() {
    super.initState();
    try {
      final storage = context.read<StorageService>();
      final savedHidden = storage.loadGridHiddenColumns(_gridPersistenceKey);
      if (savedHidden != null) {
        _hiddenColumns.addAll(savedHidden);
      }
      final savedOrder = storage.loadGridColumnOrder(_gridPersistenceKey);
      if (savedOrder != null && savedOrder.isNotEmpty) {
        final merged = <String>[
          for (final l in savedOrder)
            if (_allGridColumns.contains(l)) l,
          for (final l in _allGridColumns)
            if (!savedOrder.contains(l)) l,
        ];
        _columnOrder
          ..clear()
          ..addAll(merged);
      }
    } catch (_) {}
  }

  int get _activeFilterCount =>
      (_query.trim().isNotEmpty ? 1 : 0) + (_partyFilter != 'ALL' ? 1 : 0);

  void _openFiltersDrawer(List<String> partyNames) {
    showAppRightFilterDrawer(
      context,
      title: 'Design Filters & Columns',
      onReset: () {
        setState(() {
          _searchCtrl.clear();
          _query = '';
          _partyFilter = 'ALL';
        });
      },
      builder: (ctx, setDrawerState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSearchField(
              controller: _searchCtrl,
              hintText: 'Search party, design no, size, desc...',
              currentQuery: _query,
              onChanged: (v) {
                setState(() => _query = v);
                setDrawerState(() {});
              },
              onClear: () {
                _searchCtrl.clear();
                setState(() => _query = '');
                setDrawerState(() {});
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue:
                  partyNames.contains(_partyFilter) ? _partyFilter : 'ALL',
              isDense: true,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Filter by Party',
                isDense: true,
              ),
              items: [
                const DropdownMenuItem(
                  value: 'ALL',
                  child: Text('All Parties'),
                ),
                ...partyNames.map(
                  (p) => DropdownMenuItem(
                    value: p,
                    child: Text(p, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (v) {
                setState(() => _partyFilter = v ?? 'ALL');
                setDrawerState(() {});
              },
            ),
            const Divider(height: 24),
            AppGridColumnsSection(
              allColumns: _columnOrder,
              hiddenColumns: _hiddenColumns,
              onToggleColumn: (label) {
                setState(() {
                  if (_hiddenColumns.contains(label)) {
                    _hiddenColumns.remove(label);
                  } else {
                    _hiddenColumns.add(label);
                  }
                });
                try {
                  context.read<StorageService>().saveGridHiddenColumns(
                        _gridPersistenceKey,
                        _hiddenColumns.toList(),
                      );
                } catch (_) {}
                setDrawerState(() {});
              },
              onReorderColumn: (oldIndex, newIndex) {
                setState(() {
                  if (newIndex > oldIndex) newIndex--;
                  final item = _columnOrder.removeAt(oldIndex);
                  _columnOrder.insert(newIndex, item);
                });
                try {
                  context.read<StorageService>().saveGridColumnOrder(
                        _gridPersistenceKey,
                        _columnOrder,
                      );
                } catch (_) {}
                setDrawerState(() {});
              },
              onResetColumns: () async {
                setState(() {
                  _hiddenColumns.clear();
                  _columnOrder
                    ..clear()
                    ..addAll(_allGridColumns);
                  _gridRevision++;
                });
                try {
                  await context
                      .read<StorageService>()
                      .resetGridPreferences(_gridPersistenceKey);
                } catch (_) {}
                setDrawerState(() {});
              },
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openDialog([RepeatedDesign? design]) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RepeatedDesignDialog(designToEdit: design),
    );
  }

  Future<void> _deleteSingle(RepeatedDesign design) async {
    final ok = await promptPasswordConfirmation(
      context,
      title: 'Move Design to Recycle Bin',
      message:
          'Move Repeated Design "${design.designNo}" for "${design.partyName}" to Recycle Bin?',
      actionLabel: 'Move to Bin',
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );
    if (!ok || !mounted) return;
    await context.read<ChallanProvider>().deleteRepeatedDesign(design.id);
    if (mounted) {
      setState(() => _checkedIds.remove(design.id));
      AppSnackBar.show(context, message: 'Moved to Recycle Bin');
    }
  }

  Future<void> _bulkDelete() async {
    final ids = _checkedIds.toList();
    if (ids.isEmpty) return;
    final ok = await promptPasswordConfirmation(
      context,
      title: 'Move ${ids.length} Designs to Recycle Bin',
      message:
          'Move ${ids.length} selected Repeated Designs to Recycle Bin? You can restore them anytime.',
      actionLabel: 'Move to Bin',
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );
    if (!ok || !mounted) return;
    await context.read<ChallanProvider>().deleteMultipleRepeatedDesigns(ids);
    if (mounted) {
      setState(() => _checkedIds.clear());
      AppSnackBar.show(
        context,
        message: 'Moved ${ids.length} designs to Recycle Bin',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final all = provider.repeatedDesigns;

    final partyNames = <String>{
      for (final d in all)
        if (d.partyName.trim().isNotEmpty) d.partyName.trim(),
    }.toList()
      ..sort();

    final q = _query.trim().toLowerCase();
    final filtered = all.where((d) {
      if (_partyFilter != 'ALL' &&
          d.partyName.trim().toLowerCase() != _partyFilter.toLowerCase()) {
        return false;
      }
      if (q.isNotEmpty) {
        return d.partyName.toLowerCase().contains(q) ||
            d.designNo.toLowerCase().contains(q) ||
            d.size.toLowerCase().contains(q) ||
            d.description.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final avgRate = filtered.isEmpty
        ? 0.0
        : filtered.fold<double>(0.0, (s, d) => s + d.fixedRate) /
            filtered.length;

    return Focus(
      autofocus: false,
      child: CallbackShortcuts(
        bindings: {
          ...AppShortcuts.bothModifiers(
            LogicalKeyboardKey.keyN,
            () => _openDialog(),
            shift: true,
          ),
        },
        child: Padding(
          padding: const EdgeInsets.all(AppDesignTokens.gapLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSectionHeader(
                title: 'Party-Wise Repeated Designs',
                subtitle:
                    'Fixed Party -> Design -> Size -> Description -> Rate templates for auto-suggestion in Challan Entry',
                actions: [
                  AppRightFilterButton(
                    activeCount: _activeFilterCount,
                    onPressed: () => _openFiltersDrawer(partyNames),
                  ),
                  AppPrimaryButton(
                    label: 'Add Repeated Design',
                    icon: Icons.add,
                    onPressed: () => _openDialog(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: 220,
                    child: AppKpiCard(
                      label: 'TOTAL DESIGNS',
                      value: '${filtered.length}',
                      subtitle: '${partyNames.length} Parties covered',
                      icon: Icons.design_services_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: AppKpiCard(
                      label: 'AVERAGE FIXED RATE',
                      value: Formatters.currency(avgRate, showDecimals: true),
                      subtitle: 'Per-piece / meter master rate',
                      icon: Icons.currency_rupee,
                      color: AppColors.cashInGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_checkedIds.isNotEmpty) ...[
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  borderColor: AppColors.warningText.withValues(alpha: 0.45),
                  child: Row(
                    children: [
                      Icon(Icons.checklist_rounded, size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Text(
                        '${_checkedIds.length} Design(s) selected',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setState(() => _checkedIds.clear()),
                        child: const Text('Clear', style: TextStyle(fontSize: 12)),
                      ),
                      const SizedBox(width: 8),
                      AppDangerButton(
                        label: 'Delete Selected (${_checkedIds.length})',
                        icon: Icons.delete_outline,
                        filled: true,
                        onPressed: _bulkDelete,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Expanded(
                child: AppExcelDataGrid<RepeatedDesign>(
                  key: ValueKey('rd_grid_$_gridRevision'),
                  persistenceKey: _gridPersistenceKey,
                  fitToWidth: true,
                  externalHiddenColumns: _hiddenColumns,
                  externalColumnOrder: _columnOrder,
                  items: filtered,
                  selectedIndex: _selectedIdx,
                  onSelectIndex: (i) => setState(() => _selectedIdx = i),
                  onActivate: (d) =>
                      _checkedIds.length > 1 ? null : _openDialog(d),
                  onEdit: (d) =>
                      _checkedIds.length > 1 ? null : _openDialog(d),
                  onDelete: _deleteSingle,
                  minWidth: 960,
                  emptyMessage:
                      'No Repeated Designs saved yet. Click "Add Repeated Design" to create party-wise fixed templates.',
                    columns: [
                      AppExcelColumn<RepeatedDesign>(
                        label: 'SEL',
                        fixedWidth: 40,
                        align: TextAlign.center,
                        cellBuilder: (_, d, _) => Checkbox(
                          value: _checkedIds.contains(d.id),
                          visualDensity: VisualDensity.compact,
                          onChanged: (v) {
                            setState(() {
                              if (v == true) {
                                _checkedIds.add(d.id);
                              } else {
                                _checkedIds.remove(d.id);
                              }
                            });
                          },
                        ),
                      ),
                      AppExcelColumn<RepeatedDesign>(
                        label: '#',
                        fixedWidth: 42,
                        align: TextAlign.center,
                        cellBuilder: (_, _, i) => Text('${i + 1}',
                            style: const TextStyle(fontSize: 11.5)),
                      ),
                      AppExcelColumn<RepeatedDesign>(
                        label: 'PARTY NAME',
                        flex: 2,
                        cellBuilder: (_, d, _) => Text(
                          d.partyName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                      AppExcelColumn<RepeatedDesign>(
                        label: 'DESIGN NO.',
                        fixedWidth: 130,
                        cellBuilder: (_, d, _) => Text(
                          d.designNo,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      AppExcelColumn<RepeatedDesign>(
                        label: 'SIZE',
                        fixedWidth: 110,
                        cellBuilder: (_, d, _) => Text(
                          d.size.isEmpty ? '-' : d.size,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      AppExcelColumn<RepeatedDesign>(
                        label: 'DESCRIPTION',
                        flex: 3,
                        cellBuilder: (_, d, _) => Text(
                          d.description,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      AppExcelColumn<RepeatedDesign>(
                        label: 'FIXED RATE',
                        fixedWidth: 110,
                        align: TextAlign.right,
                        cellBuilder: (_, d, _) => Text(
                          Formatters.currency(d.fixedRate, showDecimals: true),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.cashInGreen,
                          ),
                        ),
                      ),
                      AppExcelColumn<RepeatedDesign>(
                        label: 'ACTIONS',
                        fixedWidth: 74,
                        cellBuilder: (_, d, _) {
                          final hideEdit = _checkedIds.length > 1;
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!hideEdit)
                                InkWell(
                                  onTap: () => _openDialog(d),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(Icons.edit_outlined,
                                        size: 16, color: AppColors.primary),
                                  ),
                                ),
                              InkWell(
                                onTap: () => _deleteSingle(d),
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(Icons.delete_outline,
                                      size: 16, color: AppColors.overdueRed),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

