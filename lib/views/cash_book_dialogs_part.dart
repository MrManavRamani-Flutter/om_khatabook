part of 'cash_book_view.dart';

extension _CashBookDialogsExt on _CashBookViewState {
  void _openViewDialog(BuildContext context, CashBookEntry entry) {
    final isIn = entry.isCashIn;
    final color = isIn ? AppColors.cashInGreen : AppColors.warningAccent;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            title: Row(
              children: [
                Icon(
                  isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                  color: color,
                ),
                const SizedBox(width: 8),
                Text(
                  isIn ? 'Cash In (Green) Details' : 'Cash Out (Red) Details',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            actions: [
              AppSecondaryButton(
                label: 'Share',
                icon: Icons.share_outlined,
                onPressed: () {
                  WhatsAppShareService.shareCashBookEntry(ctx, entry);
                },
              ),
              const SizedBox(width: 8),
              AppSecondaryButton(
                label: AppStrings.edit,
                icon: Icons.edit,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  CashBookEntryDialog.show(
                    context,
                    initialType: entry.type,
                    entryToEdit: entry,
                  );
                },
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: AppDangerButton(
                  label: AppStrings.delete,
                  icon: Icons.delete_outline,
                  filled: true,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _confirmDelete(context, entry);
                  },
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      borderColor: color.withValues(alpha: 0.45),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              isIn
                                  ? Icons.arrow_downward_rounded
                                  : Icons.arrow_upward_rounded,
                              color: color,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isIn ? 'CASH IN (RECEIVED)' : 'CASH OUT (EXPENSE / PAID)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.6,
                                    color: color,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  Formatters.currency(entry.amount),
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                Formatters.date(entry.date),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  entry.effectiveSection,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Transaction Information',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Divider(height: 24),
                          AppInfoRow(
                            label: 'Date',
                            value: Formatters.date(entry.date),
                            labelWidth: 140,
                          ),
                          AppInfoRow(
                            label: 'Section / Khata',
                            value: entry.effectiveSection,
                            labelWidth: 140,
                          ),
                          AppInfoRow(
                            label: 'Description',
                            value: entry.description,
                            labelWidth: 140,
                          ),
                          AppInfoRow(
                            label: 'Amount',
                            value: Formatters.currency(entry.amount),
                            labelWidth: 140,
                          ),
                          AppInfoRow(
                            label: 'Notes / Remarks',
                            value: entry.notes.trim().isNotEmpty ? entry.notes : '-',
                            labelWidth: 140,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, CashBookEntry entry) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Delete Entry',
      message:
          'Enter password to permanently delete "${entry.description}" (${Formatters.currency(entry.amount)}).',
      actionLabel: AppStrings.delete,
      icon: Icons.delete_forever,
      iconColor: AppColors.warningText,
    );
    if (!confirmed || !context.mounted) return;
    await context.read<ChallanProvider>().deleteCashBookEntry(entry.id);
  }

  void _openSetAlertLimitDialog(BuildContext context, ChallanProvider provider) {
    final ctrl = TextEditingController(
      text: provider.cashBookAlertLimit > 0
          ? provider.cashBookAlertLimit.toStringAsFixed(0)
          : '',
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.notifications_active_outlined, color: AppColors.amberAccent),
            SizedBox(width: 8),
            Text('Set Low Balance Alert Limit'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'You will receive a Low Balance Alert whenever your Cash Balance drops to or below this amount (0 = alert off).',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Minimum Balance Limit (₹)',
                hintText: 'e.g. 1000',
                prefixText: '₹ ',
              ),
              onSubmitted: (_) async {
                final val = double.tryParse(ctrl.text.trim()) ?? 0.0;
                await provider.setCashBookAlertLimit(val);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          AppPrimaryButton(
            label: 'Save Limit',
            onPressed: () async {
              final val = double.tryParse(ctrl.text.trim()) ?? 0.0;
              await provider.setCashBookAlertLimit(val);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    ).then((_) => ctrl.dispose());
  }

  Future<void> _confirmDeleteSection(
    BuildContext context,
    ChallanProvider provider,
    String sectionName,
    int entryCount,
  ) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Delete Section "$sectionName"',
      message:
          'Enter password to delete section "$sectionName" ($entryCount entries). You can restore it anytime from Restore Sections.',
      actionLabel: AppStrings.delete,
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );
    if (!confirmed || !context.mounted) return;
    await provider.deleteCashBookSection(sectionName);
    if (mounted &&
        _selectedSection?.toLowerCase() == sectionName.toLowerCase()) {
      _refresh(() {
        _selectedSection = null;
        _isDetailView = false;
      });
    }
    if (context.mounted) {
      AppSnackBar.show(
        context,
        message: 'Section "$sectionName" moved to Restore Sections.',
        icon: Icons.restore_from_trash_outlined,
        backgroundColor: AppColors.warningAccent,
      );
    }
  }

  void _openDeletedSectionsDialog(
    BuildContext context,
    ChallanProvider provider,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => Consumer<ChallanProvider>(
        builder: (c, prov, _) {
          final deleted = prov.deletedCashBookSections;
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: const Row(
              children: [
                Icon(Icons.restore_from_trash_outlined,
                    color: AppColors.cashInGreen),
                SizedBox(width: 8),
                Text(
                  'Deleted Cash Book Sections',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: deleted.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No deleted sections in trash.'),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 360),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (int idx = 0; idx < deleted.length; idx++) ...[
                              if (idx > 0) const Divider(height: 1),
                              Builder(
                                builder: (_) {
                                  final item = deleted[idx];
                                  return ListTile(
                                    dense: true,
                                    title: Text(
                                      item.sectionName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    subtitle: Text(
                                      '${item.entries.length} entries • Deleted ${Formatters.shortDate(item.deletedAt)}',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AppPrimaryButton(
                                          label: 'Restore',
                                          icon: Icons.restore,
                                          backgroundColor: AppColors.cashInGreen,
                                          onPressed: () async {
                                            await prov.restoreCashBookSection(
                                                item.sectionName);
                                            if (ctx.mounted &&
                                                prov.deletedCashBookSections
                                                    .isEmpty) {
                                              Navigator.of(ctx).pop();
                                            }
                                          },
                                        ),
                                        const SizedBox(width: 6),
                                        IconButton(
                                          tooltip: 'Delete Forever',
                                          icon: const Icon(Icons.delete_forever,
                                              color: AppColors.warningText,
                                              size: 18),
                                          onPressed: () async {
                                            final ok =
                                                await promptPasswordConfirmation(
                                              ctx,
                                              title: 'Delete Forever',
                                              message:
                                                  'Permanently erase "${item.sectionName}" (${item.entries.length} entries)? This cannot be undone.',
                                              actionLabel: 'Delete Forever',
                                              icon: Icons.delete_forever,
                                              iconColor: AppColors.warningText,
                                            );
                                            if (!ok) return;
                                            await prov
                                                .permanentlyDeleteCashBookSection(
                                                    item.sectionName);
                                          },
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(AppStrings.close),
              ),
            ],
          );
        },
      ),
    );
  }
}

