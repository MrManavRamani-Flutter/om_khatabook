part of 'payment_receive_entry_dialog.dart';

extension _PaymentReceiveChallanLinkerExt on _PaymentReceiveEntryDialogState {
  Future<void> _syncLinkedChallansOnSave({
    required ChallanProvider provider,
    required List<ChallanEntry> linkedChallans,
    required List<FirmAccount> firms,
    required String finalGstBillNo,
    required bool isCash,
  }) async {
    if (linkedChallans.isEmpty) return;
    final depChq = _gaiChqNoController.text.trim();
    final recChq = _aavelChqNoController.text.trim();
    final chqNo = depChq.isNotEmpty ? depChq : recChq;
    final depBank = _gaiBankController.text.trim();
    final recBank = _aavelBankController.text.trim();
    final bankName = depBank.isNotEmpty ? depBank : recBank;
    final isDeposited = _gaiDate != null || depBank.isNotEmpty || depChq.isNotEmpty;

    for (final ch in linkedChallans) {
      var updated = ch;
      bool changed = false;

      if (finalGstBillNo.isNotEmpty &&
          _isOnlyFirmPrefixOrEmpty(ch.gstBillNo, firms)) {
        updated = updated.copyWith(gstBillNo: finalGstBillNo);
        changed = true;
      }

      if (_markLinkedChallansPaid) {
        if (isCash) {
          if (updated.paidAmount < updated.finalAmount || !updated.isCashPaid) {
            updated = updated.copyWith(
              paymentOption: PaymentOption.cash,
              paidAmount: updated.finalAmount,
              isCashPaid: true,
            );
            changed = true;
          }
        } else {
          final targetStatus =
              isDeposited ? ChequeStatus.cleared : ChequeStatus.pending;
          final existingChq = updated.chequeDetails;
          updated = updated.copyWith(
            paymentOption: PaymentOption.cheque,
            paidAmount:
                targetStatus == ChequeStatus.cleared ? updated.finalAmount : 0.0,
            isCashPaid: false,
            chequeDetails: ChequeDetails(
              chequeNo: chqNo.isNotEmpty ? chqNo : (existingChq?.chequeNo ?? ''),
              chequeDate: _gaiDate ?? _aavelDate,
              bankName: bankName.isNotEmpty
                  ? bankName
                  : (existingChq?.bankName ?? ''),
              chequeAmount: updated.finalAmount,
              status: targetStatus,
            ),
          );
          changed = true;
        }
      }

      if (changed) {
        await provider.updateChallan(updated);
      }
    }
  }

  Widget _buildMultiChallanLinker(
    ChallanProvider provider,
    List<FirmAccount> firms,
  ) {
    final allPartyCh = _partyAllChallans(provider);
    if (_partyController.text.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final filteredCh = _partyAllChallans(
      provider,
      query: _challanSearchCtrl.text,
    );
    final linked =
        allPartyCh.where((c) => _selectedChallanIds.contains(c.id)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ActionChip(
              avatar: Icon(
                _showChallanLinker ? Icons.expand_less : Icons.link_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              label: Text(
                linked.isEmpty
                    ? 'Find / Link Party Challans (${allPartyCh.length})'
                    : '${linked.length} Challan(s) Linked • ${Formatters.currency(linked.fold(0.0, (s, c) => s + c.finalAmount))}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              onPressed: () =>
                  _refresh(() => _showChallanLinker = !_showChallanLinker),
            ),
            if (linked.isNotEmpty)
              FilterChip(
                label: const Text(
                  'Mark Challan(s) Paid / Cleared',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                ),
                selected: _markLinkedChallansPaid,
                visualDensity: VisualDensity.compact,
                selectedColor: AppColors.cashInGreen.withValues(alpha: 0.2),
                onSelected: (v) => _refresh(() => _markLinkedChallansPaid = v),
              ),
            for (final c in linked)
              InputChip(
                label: Text(
                  '#${c.challanNo} (${Formatters.currency(c.finalAmount)})',
                  style: const TextStyle(fontSize: 11),
                ),
                onDeleted: () => _toggleLinkedChallan(c, allPartyCh, firms),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        if (_showChallanLinker) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
              color: AppColors.primary.withValues(alpha: 0.04),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _challanSearchCtrl,
                  style: const TextStyle(fontSize: 12),
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search, size: 16),
                    hintText:
                        'Search Party Challans by Ch. #, GST Bill, Date, or Amount...',
                  ),
                  onChanged: (_) => _refresh(() {}),
                ),
                const SizedBox(height: 8),
                if (filteredCh.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      'No matching challans found for this party.',
                      style: TextStyle(fontSize: 12, color: AppColors.grey),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 170),
                    child: SingleChildScrollView(
                      child: Column(
                        children: filteredCh.take(30).map((c) {
                          final isSel = _selectedChallanIds.contains(c.id);
                          final gstLabel = c.gstBillNo.trim().isEmpty
                              ? 'GST: Not Set'
                              : 'GST: ${c.gstBillNo}';
                          return CheckboxListTile(
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: EdgeInsets.zero,
                            value: isSel,
                            onChanged: (_) =>
                                _toggleLinkedChallan(c, allPartyCh, firms),
                            title: Text(
                              'Ch. #${c.challanNo}  •  ${Formatters.shortDate(c.date)}  •  $gstLabel',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            secondary: Text(
                              Formatters.currency(c.finalAmount),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

