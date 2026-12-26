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
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. DUE DAYS / DUE DATE
              if (needsDueDate) ...[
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
                const SizedBox(width: 12),
              ],

              // 2. NOTES / REMARKS (SINGLE LINE)
              Expanded(
                child: ordered(
                  20,
                  TextFormField(
                    validator: (_) => null,
                    controller: _notesController,
                    textInputAction: TextInputAction.next,
                    onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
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
    final firmNames = context
        .watch<ChallanProvider>()
        .firms
        .map((f) => f.name.trim().toUpperCase())
        .where((s) => s.isNotEmpty)
        .toList();
    final selectedFirm = (_activePrefix != null && firmNames.contains(_activePrefix))
        ? _activePrefix
        : null;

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
            width: 92,
            child: DropdownButtonFormField<String>(
              initialValue: selectedFirm,
              isDense: true,
              isExpanded: true,
              icon: const SizedBox.shrink(),
              iconSize: 0,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.white : AppColors.lightText,
              ),
              decoration: const InputDecoration(
                labelText: 'Firm',
                isDense: true,
                labelStyle: lbl,
                floatingLabelStyle: flt,
                contentPadding: pad,
              ),
              items: firmNames
                  .map(
                    (p) => DropdownMenuItem(
                      value: p,
                      child: Text(
                        p,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (p) {
                if (p != null) _selectPrefix(p);
              },
            ),
          ),
        ),
        const SizedBox(width: 6),
        ordered(
          12,
          SizedBox(
            width: 126,
            child: Autocomplete<String>(
              initialValue: TextEditingValue(text: _gstBillNoController.text),
              optionsBuilder: (TextEditingValue textVal) {
                final q = textVal.text.trim().toUpperCase();
                if (q.isEmpty) return firmNames;
                return firmNames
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
