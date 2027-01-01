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

      var perChallanGst = _challanGstControllers[ch.id]?.text.trim() ?? '';
      if (perChallanGst.isNotEmpty &&
          _firmName.isNotEmpty &&
          RegExp(r'^\d+$').hasMatch(perChallanGst)) {
        perChallanGst = '$_firmName-$perChallanGst';
      }

      if (perChallanGst.isNotEmpty && perChallanGst != ch.gstBillNo) {
        updated = updated.copyWith(gstBillNo: perChallanGst);
        changed = true;
      } else if (linkedChallans.length == 1 &&
          finalGstBillNo.isNotEmpty &&
          !finalGstBillNo.contains(',') &&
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
        if (linked.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
              color: AppColors.primary.withValues(alpha: 0.03),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.calculate_outlined,
                        size: 16, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Per-Challan GST Bill No. & Discount % (${linked.length} Challan${linked.length == 1 ? '' : 's'})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    Text(
                      'Set 0% if no discount on a challan',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.mutedBodyText(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    children: [
                      SizedBox(
                        width: 96,
                        child: Text(
                          'CHALLAN',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 82,
                        child: Text(
                          'BILL AMT',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: Text(
                          'GST BILL NO.',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      SizedBox(
                        width: 88,
                        child: Text(
                          'DIS %',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'AFTER DIS',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'GST +5%',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'TDS (-1%)',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'NET FINAL',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                ...linked.map((c) {
                  final gstCtrl = _challanGstControllers.putIfAbsent(
                    c.id,
                    () => TextEditingController(text: c.gstBillNo),
                  );
                  final disCtrl = _challanDisPctControllers.putIfAbsent(
                    c.id,
                    () => TextEditingController(
                      text: _disPctController.text.trim().isNotEmpty
                          ? _disPctController.text.trim()
                          : '5',
                    ),
                  );
                  final cDisPct = _parseNum(disCtrl.text).clamp(0.0, 100.0);
                  final cDisAmt = c.finalAmount * (cDisPct / 100.0);
                  final cAfterDis =
                      (c.finalAmount - cDisAmt).clamp(0.0, double.infinity);
                  final cGst5 = cAfterDis * 0.05;
                  final cTds = _tdsApplied ? (cAfterDis * 0.01) : 0.0;
                  final cFinal =
                      (cAfterDis + cGst5 - cTds).clamp(0.0, double.infinity);

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 96,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ch. #${c.challanNo}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                Formatters.shortDate(c.date),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.mutedBodyText(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 82,
                          child: Text(
                            Formatters.currency(c.finalAmount, showDecimals: false),
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: gstCtrl,
                            style: const TextStyle(fontSize: 12),
                            inputFormatters: const [
                              DynamicCaseTextInputFormatter(
                                TextCasingStyle.uppercase,
                              ),
                            ],
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: 'OM-39',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 7,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            onChanged: (_) {
                              final combined = linked
                                  .map((lc) =>
                                      _challanGstControllers[lc.id]
                                          ?.text
                                          .trim() ??
                                      lc.gstBillNo.trim())
                                  .where((g) => g.isNotEmpty)
                                  .toSet()
                                  .toList();
                              if (combined.isNotEmpty) {
                                _gstBillNoController.text = combined.join(', ');
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 88,
                          child: TextFormField(
                            controller: disCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              suffixText: '%',
                              hintText: '0',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 7,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            onChanged: (_) {
                              _refresh(() {});
                              _recalculateFromLinkedChallans(linked);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: Text(
                            Formatters.currency(cAfterDis, showDecimals: true),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            Formatters.currency(cGst5, showDecimals: true),
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.infoBlue,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            _tdsApplied
                                ? '-${Formatters.currency(cTds, showDecimals: true)}'
                                : '-',
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.amberAccent,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            Formatters.currency(cFinal, showDecimals: true),
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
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

