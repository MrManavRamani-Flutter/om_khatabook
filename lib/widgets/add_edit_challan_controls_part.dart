part of 'add_edit_challan_dialog.dart';

extension _AddEditChallanControlsExt on _AddEditChallanDialogState {
  Widget _buildDesktopCompactRow2({
    required BuildContext context,
    required bool isDark,
    required TextCasingStyle casingStyle,
    required bool needsDueDate,
    required Widget Function(double order, Widget child) ordered,
  }) {
    const pad = EdgeInsets.symmetric(horizontal: 9, vertical: 10);
    const lbl = TextStyle(fontSize: 12);
    const flt = TextStyle(fontSize: 11);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.dividerLine(context, alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // PAYMENT OPTION (CASH / CHEQUE)
                ordered(
                  16,
                  SegmentedButton<PaymentOption>(
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: PaymentOption.cash,
                        label: Text('Cash'),
                      ),
                      ButtonSegment(
                        value: PaymentOption.cheque,
                        label: Text('Cheque'),
                      ),
                    ],
                    selected: {_paymentOption},
                    onSelectionChanged: (s) =>
                        _updateState(() => _paymentOption = s.first),
                  ),
                ),

                // 3. CASH PAYMENT MODE (PAID / PARTIAL / DUE) + PARTIAL AMOUNT
                if (_paymentOption == PaymentOption.cash) ...[
                  const SizedBox(width: 8),
                  ordered(
                    17,
                    SegmentedButton<CashPaymentMode>(
                      style: SegmentedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        textStyle: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: CashPaymentMode.fullyPaid,
                          label: Text('Paid'),
                        ),
                        ButtonSegment(
                          value: CashPaymentMode.partiallyPaid,
                          label: Text('Partial'),
                        ),
                        ButtonSegment(
                          value: CashPaymentMode.unpaid,
                          label: Text('Due'),
                        ),
                      ],
                      selected: {_cashPaymentMode},
                      onSelectionChanged: (s) {
                        _updateState(() {
                          _cashPaymentMode = s.first;
                          final finalAmt = double.tryParse(
                                _finalAmountController.text.trim(),
                              ) ??
                              0.0;
                          if (_cashPaymentMode == CashPaymentMode.fullyPaid) {
                            _paidAmountController.text =
                                finalAmt > 0 ? _formatCleanAmount(finalAmt) : '';
                          } else if (_cashPaymentMode == CashPaymentMode.unpaid) {
                            _paidAmountController.text = '0';
                          } else if (_paidAmountController.text == '0' ||
                              _paidAmountController.text.isEmpty) {
                            _paidAmountController.text = '';
                          }
                        });
                      },
                    ),
                  ),
                  if (_cashPaymentMode == CashPaymentMode.partiallyPaid) ...[
                    const SizedBox(width: 8),
                    ordered(
                      18,
                      SizedBox(
                        width: 110,
                        child: TextFormField(
                          controller: _paidAmountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          onFieldSubmitted: (_) =>
                              FocusScope.of(context).nextFocus(),
                          style: const TextStyle(fontSize: 12),
                          decoration: const InputDecoration(
                            labelText: 'Paid ₹ *',
                            hintText: '0',
                            isDense: true,
                            labelStyle: lbl,
                            floatingLabelStyle: flt,
                            contentPadding: pad,
                          ),
                          onChanged: (_) => _updateState(() {}),
                          validator: (v) {
                            if (_paymentOption != PaymentOption.cash ||
                                _cashPaymentMode !=
                                    CashPaymentMode.partiallyPaid) {
                              return null;
                            }
                            final paid = double.tryParse((v ?? '').trim());
                            if (paid == null || paid <= 0) return '> 0';
                            return null;
                          },
                        ),
                      ),
                    ),
                  ],
                ],

                // 4. COMPACT DUE DAYS (AUTO-CALC FROM CHALLAN DATE)
                if (needsDueDate) ...[
                  const SizedBox(width: 10),
                  ordered(
                    19,
                    PaymentDueDateSection(
                      isDark: isDark,
                      compact: true,
                      selectedDate: _selectedDate,
                      paymentDueDate: _paymentDueDate,
                      customDaysController: _customDaysController,
                      onPaymentDueDateChanged: (d) => _updateState(() {
                        _dueDateManuallyEdited = true;
                        _paymentDueDate = d;
                      }),
                    ),
                  ),
                ],

                // 5. NOTES / REMARKS (SINGLE LINE)
                const SizedBox(width: 10),
                ordered(
                  20,
                  SizedBox(
                    width: 240,
                    child: TextFormField(
                      validator: (_) => null,
                      controller: _notesController,
                      textInputAction: TextInputAction.next,
                      onFieldSubmitted: (_) =>
                          FocusScope.of(context).nextFocus(),
                      style: const TextStyle(fontSize: 12),
                      inputFormatters: [
                        DynamicCaseTextInputFormatter(casingStyle),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Notes / Remarks',
                        hintText: casingStyle.apply('Optional remarks'),
                        isDense: true,
                        labelStyle: lbl,
                        floatingLabelStyle: flt,
                        contentPadding: pad,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // COMPACT SINGLE-LINE CHEQUE ROW (ONLY WHEN CHEQUE IS SELECTED)
          if (_paymentOption == PaymentOption.cheque) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ordered(
                    21,
                    AppDateInputField(
                      labelText: 'Cheque Date *',
                      compact: true,
                      selectedDate: _chequeDate,
                      onDateChanged: (d) {
                        if (d != null) _updateState(() => _chequeDate = d);
                      },
                      onFieldSubmitted: (_) =>
                          FocusScope.of(context).nextFocus(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: ordered(
                    22,
                    TextFormField(
                      controller: _chequeNoController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      onFieldSubmitted: (_) =>
                          FocusScope.of(context).nextFocus(),
                      style: const TextStyle(fontSize: 12),
                      decoration: const InputDecoration(
                        labelText: 'Cheque No. *',
                        isDense: true,
                        labelStyle: lbl,
                        floatingLabelStyle: flt,
                        contentPadding: pad,
                      ),
                      validator: (v) {
                        if (_paymentOption == PaymentOption.cheque &&
                            (v == null || v.trim().isEmpty)) {
                          return 'Required';
                        }
                        return null;
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 4,
                  child: ordered(
                    23,
                    BankAccountAutocompleteField(
                      bankAccounts:
                          context.watch<ChallanProvider>().bankAccounts,
                      controller: _bankNameController,
                      casingStyle: casingStyle,
                      compact: true,
                      requiredField: _paymentOption == PaymentOption.cheque,
                      onFieldSubmitted: (_) =>
                          FocusScope.of(context).nextFocus(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: ordered(
                    24,
                    TextFormField(
                      controller: _chequeAmountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      onFieldSubmitted: (_) =>
                          FocusScope.of(context).nextFocus(),
                      style: const TextStyle(fontSize: 12),
                      decoration: const InputDecoration(
                        labelText: 'Cheque ₹',
                        isDense: true,
                        labelStyle: lbl,
                        floatingLabelStyle: flt,
                        contentPadding: pad,
                      ),
                      validator: (v) {
                        if (_paymentOption != PaymentOption.cheque) return null;
                        if (v == null || v.trim().isEmpty) return null;
                        final n = double.tryParse(v.trim());
                        if (n == null || n < 0) return 'Invalid';
                        return null;
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: ordered(
                    25,
                    DropdownButtonFormField<ChequeStatus>(
                      initialValue: _chequeStatus,
                      isDense: true,
                      icon: const SizedBox.shrink(),
                      iconSize: 0,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? AppColors.white : AppColors.lightText,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        isDense: true,
                        labelStyle: lbl,
                        floatingLabelStyle: flt,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      items: ChequeStatus.values
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(
                                s.label,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (s) {
                        if (s != null) _updateState(() => _chequeStatus = s);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildInlineGstAfterDiscount({
    required BuildContext context,
    required bool isDark,
    required Widget Function(double order, Widget child) ordered,
  }) {
    const pad = EdgeInsets.symmetric(horizontal: 9, vertical: 10);
    const lbl = TextStyle(fontSize: 12);
    const flt = TextStyle(fontSize: 11);

    return [
      ordered(
        10,
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _toggleGst(!_hasGst),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: _hasGst
                  ? AppColors.primary.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _hasGst
                    ? AppColors.primary.withValues(alpha: 0.5)
                    : AppColors.dividerLine(context, alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: Checkbox(
                    value: _hasGst,
                    activeColor: AppColors.primary,
                    onChanged: (v) => _toggleGst(v ?? false),
                  ),
                ),
                const SizedBox(width: 5),
                const Text(
                  'GST',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ),
      if (_hasGst) ...[
        const SizedBox(width: 6),
        ordered(
          11,
          SizedBox(
            width: 122,
            child: Autocomplete<String>(
              initialValue: TextEditingValue(text: _gstBillNoController.text),
              optionsBuilder: (TextEditingValue textVal) {
                final q = textVal.text.trim().toUpperCase();
                if (q.isEmpty) return _AddEditChallanDialogState._gstPrefixes;
                return _AddEditChallanDialogState._gstPrefixes
                    .where((p) => p.startsWith(q) || q.startsWith(p));
              },
              onSelected: _selectPrefix,
              fieldViewBuilder: (ctx, ctrl, node, onEditingComplete) {
                _gstBillTextController = ctrl;
                _gstAutocompleteFocusNode = node;
                _gstOnEditingComplete = onEditingComplete;
                return TextFormField(
                  validator: (_) => null,
                  controller: ctrl,
                  focusNode: node,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) {
                    onEditingComplete();
                    FocusScope.of(context).nextFocus();
                  },
                  style: const TextStyle(fontSize: 12.5),
                  inputFormatters: const [
                    DynamicCaseTextInputFormatter(TextCasingStyle.uppercase),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'GST Bill No.',
                    hintText: 'JK-01',
                    isDense: true,
                    labelStyle: lbl,
                    floatingLabelStyle: flt,
                    contentPadding: pad,
                  ),
                  onChanged: (val) {
                    if (_gstBillNoController.text != val) {
                      _gstBillNoController.text = val;
                      _updateState(() {});
                    }
                  },
                );
              },
            ),
          ),
        ),
        const SizedBox(width: 6),
        ordered(
          13,
          SizedBox(
            width: 64,
            child: TextFormField(
              validator: (_) => null,
              controller: _gstPercentageController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
              style: const TextStyle(fontSize: 12.5),
              decoration: const InputDecoration(
                labelText: 'GST %',
                hintText: '5',
                isDense: true,
                labelStyle: lbl,
                floatingLabelStyle: flt,
                contentPadding: pad,
              ),
              onChanged: (_) => _updateState(() => _recalculateGst()),
            ),
          ),
        ),
        const SizedBox(width: 6),
        ordered(
          14,
          SizedBox(
            width: 88,
            child: TextFormField(
              validator: (_) => null,
              controller: _gstAmountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
              style: const TextStyle(fontSize: 12.5),
              decoration: const InputDecoration(
                labelText: 'GST ₹',
                hintText: '0',
                isDense: true,
                labelStyle: lbl,
                floatingLabelStyle: flt,
                contentPadding: pad,
              ),
              onChanged: _onManualGstAmountChanged,
            ),
          ),
        ),
      ],
    ];
  }

  Widget _shortcutHintChip(String keys, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            keys,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: AppColors.mutedBodyText(context),
            ),
          ),
        ],
      ),
    );
  }

}
