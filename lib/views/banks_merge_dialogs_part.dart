part of 'banks_view.dart';

extension _BanksViewMergeExt on _BanksViewState {
  Future<void> _openMergeFirmsDialog(ChallanProvider provider) async {
    final firms = provider.firms;
    if (firms.length < 2) return;
    String sourceId = firms.last.id;
    String targetId = firms.first.id;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.merge_type, color: AppColors.amberAccent),
              SizedBox(width: 8),
              Text('Merge Duplicate Firms'),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'All Payment Receives and Challan GST Bill prefixes from Source Firm will move into Target Firm. You can Undo anytime.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.grey),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: sourceId,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Source Firm (Will be removed)',
                    isDense: true,
                  ),
                  items: firms
                      .map((f) => DropdownMenuItem(value: f.id, child: Text(f.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => sourceId = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: targetId,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Target Firm (Will be kept)',
                    isDense: true,
                  ),
                  items: firms
                      .map((f) => DropdownMenuItem(value: f.id, child: Text(f.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => targetId = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            AppPrimaryButton(
              label: 'Merge Firms',
              icon: Icons.merge_type,
              onPressed: sourceId == targetId
                  ? null
                  : () async {
                      final res = await provider.mergeFirms(
                        sourceFirmId: sourceId,
                        targetFirmId: targetId,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (!mounted) return;
                      AppSnackBar.show(
                        context,
                        message:
                            'Merged! ${res.paymentReceivesUpdated} Payments, ${res.challansUpdated} Challans updated.',
                        action: SnackBarAction(
                          label: 'UNDO',
                          textColor: AppColors.amberAccentDark,
                          onPressed: () => _performUndoMerge(provider),
                        ),
                      );
                    },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMergeBanksDialog(ChallanProvider provider) async {
    final banks = provider.bankAccounts;
    if (banks.length < 2) return;
    String sourceId = banks.last.id;
    String targetId = banks.first.id;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.merge_type, color: AppColors.amberAccent),
              SizedBox(width: 8),
              Text('Merge Duplicate Banks'),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'All Payment Receive banks, Challan cheque banks, and Firm linked banks from Source Bank will move into Target Bank. You can Undo anytime.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.grey),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: sourceId,
                  isDense: true,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Source Bank (Will be removed)',
                    isDense: true,
                  ),
                  items: banks
                      .map((b) => DropdownMenuItem(value: b.id, child: Text(b.displayLabel, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => sourceId = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: targetId,
                  isDense: true,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Target Bank (Will be kept)',
                    isDense: true,
                  ),
                  items: banks
                      .map((b) => DropdownMenuItem(value: b.id, child: Text(b.displayLabel, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => targetId = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            AppPrimaryButton(
              label: 'Merge Banks',
              icon: Icons.merge_type,
              onPressed: sourceId == targetId
                  ? null
                  : () async {
                      final res = await provider.mergeBanks(
                        sourceBankId: sourceId,
                        targetBankId: targetId,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (!mounted) return;
                      AppSnackBar.show(
                        context,
                        message:
                            'Merged! ${res.paymentReceivesUpdated} Payments, ${res.challansUpdated} Challans, ${res.firmsUpdated} Firms updated.',
                        action: SnackBarAction(
                          label: 'UNDO',
                          textColor: AppColors.amberAccentDark,
                          onPressed: () => _performUndoMerge(provider),
                        ),
                      );
                    },
            ),
          ],
        ),
      ),
    );
  }
}

