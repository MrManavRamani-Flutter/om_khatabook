part of 'payment_receive_view.dart';

extension _PaymentReceiveFiltersExt on _PaymentReceiveViewState {
  void _openFiltersDrawer(ChallanProvider provider) {
    showAppRightFilterDrawer(
      context,
      title: 'Payment Filters & Columns',
      onReset: () {
        _refresh(() {
          _modeFilter = 'all';
          _statusFilter = 'all';
          _firmFilter = 'ALL';
          _bankFilter = 'ALL';
        });
      },
      builder: (ctx, setDrawerState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Payment Mode',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                AppFilterChip(
                  label: 'All',
                  selected: _modeFilter == 'all',
                  onSelected: (_) {
                    _refresh(() => _modeFilter = 'all');
                    setDrawerState(() {});
                  },
                ),
                AppFilterChip(
                  label: 'Cash',
                  selected: _modeFilter == 'cash',
                  onSelected: (_) {
                    _refresh(() => _modeFilter = 'cash');
                    setDrawerState(() {});
                  },
                ),
                AppFilterChip(
                  label: 'Cheque',
                  selected: _modeFilter == 'cheque',
                  onSelected: (_) {
                    _refresh(() => _modeFilter = 'cheque');
                    setDrawerState(() {});
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Payment Status',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                AppFilterChip(
                  label: 'All Status',
                  selected: _statusFilter == 'all',
                  onSelected: (_) {
                    _refresh(() => _statusFilter = 'all');
                    setDrawerState(() {});
                  },
                ),
                AppFilterChip(
                  label: 'Paid',
                  selected: _statusFilter == 'paid',
                  onSelected: (_) {
                    _refresh(() => _statusFilter = 'paid');
                    setDrawerState(() {});
                  },
                ),
                AppFilterChip(
                  label: 'Unpaid',
                  selected: _statusFilter == 'unpaid',
                  onSelected: (_) {
                    _refresh(() => _statusFilter = 'unpaid');
                    setDrawerState(() {});
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: (_firmFilter == 'ALL' ||
                      provider.firms.any((f) => f.name == _firmFilter))
                  ? _firmFilter
                  : 'ALL',
              isDense: true,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Firm (${provider.firms.length})',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: [
                const DropdownMenuItem(value: 'ALL', child: Text('All Firms')),
                ...provider.firms.map(
                  (f) => DropdownMenuItem(
                    value: f.name,
                    child: Text(f.name, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (v) {
                _refresh(() => _firmFilter = v ?? 'ALL');
                setDrawerState(() {});
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: (_bankFilter == 'ALL' ||
                      provider.bankAccounts
                          .any((b) => b.bankName == _bankFilter))
                  ? _bankFilter
                  : 'ALL',
              isDense: true,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Deposit Bank',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: [
                const DropdownMenuItem(value: 'ALL', child: Text('All Banks')),
                ...provider.bankAccounts.map(
                  (b) => DropdownMenuItem(
                    value: b.bankName,
                    child: Text(
                      b.displayLabel,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: (v) {
                _refresh(() => _bankFilter = v ?? 'ALL');
                setDrawerState(() {});
              },
            ),
            const Divider(height: 24),
            AppGridColumnsSection(
              allColumns: _columnOrder,
              hiddenColumns: _hiddenColumns,
              persistenceKey: _PaymentReceiveViewState._gridPersistenceKey,
              onToggleColumn: (label) {
                _refresh(() {
                  if (_hiddenColumns.contains(label)) {
                    _hiddenColumns.remove(label);
                  } else {
                    _hiddenColumns.add(label);
                  }
                });
                try {
                  context.read<StorageService>().saveGridHiddenColumns(
                        _PaymentReceiveViewState._gridPersistenceKey,
                        _hiddenColumns.toList(),
                      );
                } catch (_) {}
                setDrawerState(() {});
              },
              onReorderColumn: (oldIndex, newIndex) {
                _refresh(() {
                  if (newIndex > oldIndex) newIndex--;
                  final item = _columnOrder.removeAt(oldIndex);
                  _columnOrder.insert(newIndex, item);
                });
                try {
                  context.read<StorageService>().saveGridColumnOrder(
                        _PaymentReceiveViewState._gridPersistenceKey,
                        _columnOrder,
                      );
                } catch (_) {}
                setDrawerState(() {});
              },
              onResetColumns: () async {
                _refresh(() {
                  _hiddenColumns.clear();
                  _columnOrder
                    ..clear()
                    ..addAll(_PaymentReceiveViewState._allGridColumns);
                  _gridRevision++;
                });
                try {
                  await context
                      .read<StorageService>()
                      .resetGridPreferences(_PaymentReceiveViewState._gridPersistenceKey);
                } catch (_) {}
                setDrawerState(() {});
              },
            ),
          ],
        );
      },
    );
  }
}
