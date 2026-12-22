part of 'profit_loss_entry_dialog.dart';

extension _ProfitLossEntryFilterExt on _ProfitLossEntryDialogState {
  Widget _buildIncomeChallanFilterBar(
    ChallanProvider provider,
    Color accentColor,
    bool isDark,
  ) {
    final filtered = _filteredIncomeChallans(provider);
    double totalFinal = 0.0;
    double totalReceived = 0.0;
    double totalPending = 0.0;
    for (final c in filtered) {
      totalFinal += c.finalAmount;
      final isRealized = c.paymentOption == PaymentOption.cash ||
          c.chequeDetails?.status == ChequeStatus.cleared;
      if (isRealized) totalReceived += c.paidAmount;
      totalPending += c.remainingAmount;
    }

    final months = provider.availableProfitLossMonths;
    final summaryTag = _activeFilterSummaryLabel();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: isDark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () => _openMultiPartyPicker(provider),
                icon: const Icon(Icons.groups_outlined, size: 16),
                label: Text(
                  _selectedParties.isEmpty
                      ? 'Multi Party (All)'
                      : 'Parties (${_selectedParties.length})',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              ChoiceChip(
                label: const Text('All Dates', style: TextStyle(fontSize: 11.5)),
                selected: _incomeFilterMode == 'all',
                onSelected: (_) => _updateState(() => _incomeFilterMode = 'all'),
              ),
              ChoiceChip(
                label: Text(
                  _incomeFilterMode == 'month' && _selectedMonthKey != null
                      ? 'Month: $_selectedMonthKey'
                      : 'Pick Month',
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: _incomeFilterMode == 'month',
                onSelected: (_) {
                  _updateState(() {
                    _incomeFilterMode = 'month';
                    _selectedMonthKey ??= months.isNotEmpty
                        ? months.first
                        : '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}';
                  });
                },
              ),
              if (_incomeFilterMode == 'month' && months.isNotEmpty)
                SizedBox(
                  width: 128,
                  child: DropdownButtonFormField<String>(
                    initialValue: months.contains(_selectedMonthKey)
                        ? _selectedMonthKey
                        : months.first,
                    isDense: true,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    ),
                    items: months
                        .map((m) => DropdownMenuItem(
                              value: m,
                              child: Text(m, style: const TextStyle(fontSize: 12)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) _updateState(() => _selectedMonthKey = v);
                    },
                  ),
                ),
              ChoiceChip(
                label: Text(
                  _incomeFilterMode == 'range' && _selectedDateRange != null
                      ? '${DateFormat('dd/MM').format(_selectedDateRange!.start)} - ${DateFormat('dd/MM').format(_selectedDateRange!.end)}'
                      : 'Date Range',
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: _incomeFilterMode == 'range',
                onSelected: (_) async {
                  final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                    initialDateRange: _selectedDateRange ??
                        DateTimeRange(
                          start: DateTime.now().subtract(const Duration(days: 30)),
                          end: DateTime.now(),
                        ),
                  );
                  if (picked != null && mounted) {
                    _updateState(() {
                      _incomeFilterMode = 'range';
                      _selectedDateRange = picked;
                    });
                  }
                },
              ),
              ChoiceChip(
                label: Text(
                  _incomeFilterMode == 'single' && _selectedSingleDate != null
                      ? 'Date: ${DateFormat('dd/MM/yy').format(_selectedSingleDate!)}'
                      : 'Single Date',
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: _incomeFilterMode == 'single',
                onSelected: (_) async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedSingleDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null && mounted) {
                    _updateState(() {
                      _incomeFilterMode = 'single';
                      _selectedSingleDate = picked;
                    });
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Filtered (${filtered.length} Challans):  Final ${Formatters.currency(totalFinal)}  •  Received ${Formatters.currency(totalReceived)}  •  Pending ${Formatters.currency(totalPending)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              if (totalReceived > 0)
                ActionChip(
                  avatar: Icon(Icons.lock_outline, size: 14, color: accentColor),
                  label: Text(
                    'Use Received (${Formatters.currency(totalReceived)})',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: accentColor),
                  ),
                  onPressed: () => _applyAutoFetchedChallanAmount(
                    label: '$summaryTag • Challan Income',
                    category: 'Challan Income',
                    amount: totalReceived,
                  ),
                ),
              if (totalPending > 0)
                ActionChip(
                  avatar: const Icon(Icons.lock_outline, size: 14, color: AppColors.amberAccent),
                  label: Text(
                    'Use Pending (${Formatters.currency(totalPending)})',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.amberAccent),
                  ),
                  onPressed: () => _applyAutoFetchedChallanAmount(
                    label: '$summaryTag • Challan Pending',
                    category: 'Challan Pending',
                    amount: totalPending,
                  ),
                ),
              if (totalFinal > 0)
                ActionChip(
                  avatar: Icon(Icons.lock_outline, size: 14, color: AppColors.primary),
                  label: Text(
                    'Use Final (${Formatters.currency(totalFinal)})',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                  ),
                  onPressed: () => _applyAutoFetchedChallanAmount(
                    label: '$summaryTag • Challan Final',
                    category: 'Challan Income',
                    amount: totalFinal,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<LedgerCategoryItem> _buildIncomeSuggestions(
    ChallanProvider provider,
    List<LedgerCategoryItem> baseItems,
  ) {
    final out = <LedgerCategoryItem>[];
    final partyPending = <String, ({String name, double amount})>{};
    final partyReceived = <String, ({String name, double amount})>{};
    final filteredChallans = _filteredIncomeChallans(provider);

    for (final c in filteredChallans) {
      final pName = c.partyName.trim();
      final key = pName.toLowerCase();
      if (c.remainingAmount > 0) {
        final prev = partyPending[key];
        partyPending[key] = (
          name: prev?.name ?? pName,
          amount: (prev?.amount ?? 0.0) + c.remainingAmount,
        );
      }
      final isRealized = c.paymentOption == PaymentOption.cash ||
          c.chequeDetails?.status == ChequeStatus.cleared;
      if (isRealized && c.paidAmount > 0) {
        final prev = partyReceived[key];
        partyReceived[key] = (
          name: prev?.name ?? pName,
          amount: (prev?.amount ?? 0.0) + c.paidAmount,
        );
      }
    }

    for (final entry in partyPending.values) {
      out.add(
        LedgerCategoryItem(
          id: 'challan_pending_${entry.name}',
          name: '${entry.name} (Challan Pending)',
          type: EntryType.income,
          category: 'Challan Pending',
          defaultAmount: entry.amount,
          createdAt: DateTime.now(),
        ),
      );
    }
    for (final entry in partyReceived.values) {
      out.add(
        LedgerCategoryItem(
          id: 'challan_income_${entry.name}',
          name: '${entry.name} (Challan Income)',
          type: EntryType.income,
          category: 'Challan Income',
          defaultAmount: entry.amount,
          createdAt: DateTime.now(),
        ),
      );
    }
    for (final c in filteredChallans.take(50)) {
      final amt = c.remainingAmount > 0 ? c.remainingAmount : c.finalAmount;
      if (amt <= 0) continue;
      final tag = c.remainingAmount > 0 ? 'Pending' : 'Received';
      out.add(
        LedgerCategoryItem(
          id: 'challan_entry_${c.id}',
          name: 'Challan #${c.challanNo} • ${c.partyName} ($tag)',
          type: EntryType.income,
          category: c.remainingAmount > 0 ? 'Challan Pending' : 'Challan Income',
          defaultAmount: amt,
          createdAt: c.date,
        ),
      );
    }
    out.addAll(baseItems);
    return out;
  }

}
