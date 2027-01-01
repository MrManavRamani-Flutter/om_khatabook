part of 'payment_receive_entry_dialog.dart';

extension _PaymentReceiveFormExt on _PaymentReceiveEntryDialogState {
  Widget _buildDialogBody(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final parties = provider.parties;
    final banks = provider.bankAccounts;
    final firms = provider.firms;
    final effectiveFirm = firms.any((f) => f.name == _firmName)
        ? _firmName
        : (firms.isNotEmpty ? firms.first.name : 'OM');
    final partyBills = _partyFilteredGstChallans(provider);
    final isEdit = widget.entryToEdit != null;
    final isCash = _paymentMode == 'cash';

    return FocusScope(
      autofocus: true,
      child: CallbackShortcuts(
        bindings: {
          ...AppShortcuts.bothModifiers(
            LogicalKeyboardKey.keyS,
            () => _save(addNext: false),
          ),
          ...AppShortcuts.bothModifiers(
            LogicalKeyboardKey.keyS,
            () => _save(addNext: true),
            shift: true,
          ),
          const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () =>
              _setMode('cash'),
          const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
              _setMode('cheque'),
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
        },
        child: Dialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: Row(
                children: [
                  Icon(Icons.payments_outlined, color: AppColors.primary, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    isEdit
                        ? 'Edit Payment Receive Entry'
                        : 'Add Payment Receive',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _shortcutChip('Alt+1/2', 'Cash/Cheque'),
                        _shortcutChip('Ctrl+S', 'Save'),
                        if (!isEdit) _shortcutChip('Ctrl+Shift+S', 'Save & Next'),
                        _shortcutChip('Enter/Tab', 'Next'),
                        _shortcutChip('Esc', 'Close'),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                AppSecondaryButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.of(context).pop(),
                ),
                if (!isEdit) ...[
                  const SizedBox(width: 8),
                  AppSecondaryButton(
                    label: 'Save & Next',
                    icon: Icons.add_circle_outline,
                    onPressed: () => _save(addNext: true),
                  ),
                ],
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: AppPrimaryButton(
                    label: isEdit ? 'Update Entry' : 'Save Entry',
                    icon: Icons.check,
                    onPressed: () => _save(addNext: false),
                  ),
                ),
              ],
            ),
            body: Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_duplicateMatches.isNotEmpty) ...[
                      AppAlertBanner(
                        icon: Icons.warning_amber_rounded,
                        color: AppColors.amberAccent,
                        title:
                            'Date + Amount match found (${_duplicateMatches.length})',
                        subtitle:
                            'Already exists: ${_duplicateMatches.first.partyName} • ${Formatters.currency(_duplicateMatches.first.billAmount)} on ${Formatters.shortDate(_duplicateMatches.first.aavelDate)}',
                      ),
                      const SizedBox(height: 14),
                    ],

                    // SECTION 1: Mode, Aavel Date, Party, GST Bill (Filtered by Party) & Firm
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isCash
                                ? '1. Cash Payment & Party Details'
                                : '1. Cheque Receive, Party & GST Bill Details',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Mode
                              SizedBox(
                                width: 150,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Payment Mode',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    SegmentedButton<String>(
                                      segments: const [
                                        ButtonSegment(
                                          value: 'cash',
                                          label: Text('Cash', style: TextStyle(fontSize: 12)),
                                        ),
                                        ButtonSegment(
                                          value: 'cheque',
                                          label: Text('Cheque', style: TextStyle(fontSize: 12)),
                                        ),
                                      ],
                                      selected: {_paymentMode},
                                      onSelectionChanged: (s) => _setMode(s.first),
                                      showSelectedIcon: false,
                                      style: const ButtonStyle(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Received Date
                              Expanded(
                                flex: 2,
                                child: AppDateInputField(
                                  labelText: 'Received Date *',
                                  compact: true,
                                  selectedDate: _aavelDate,
                                  onDateChanged: (d) {
                                    if (d != null) {
                                      _refresh(() => _aavelDate = d);
                                      _checkDuplicateMatch();
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),

                              // Cheque-only fields: Received Chq No., Received Bank Name & Received Chq Amt
                              if (!isCash) ...[
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: _aavelChqNoController,
                                    textInputAction: TextInputAction.next,
                                    style: const TextStyle(fontSize: 13),
                                    decoration: _deco('Received Chq No.'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 3,
                                  child: _buildBankPicker(
                                    controller: _aavelBankController,
                                    focusNode: _aavelBankFocusNode,
                                    label: 'Received Bank Name',
                                    banks: banks,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: _aavelChqAmtController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    textInputAction: TextInputAction.next,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                    decoration: _deco('Received Chq Amt'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],

                              // Party Name (Autocomplete)
                              Expanded(
                                flex: 4,
                                child: RawAutocomplete<Party>(
                                  textEditingController: _partyController,
                                  focusNode: _partyFocusNode,
                                  displayStringForOption: (p) => p.name,
                                  optionsBuilder: (value) {
                                    final q = value.text.trim().toLowerCase();
                                    if (q.isEmpty) return parties.take(20);
                                    return parties.where(
                                      (p) => p.name.toLowerCase().contains(q),
                                    );
                                  },
                                  onSelected: (p) {
                                    _refresh(() {
                                      _partyController.text = p.name;
                                    });
                                  },
                                  fieldViewBuilder: (ctx, ctrl, focus, onSub) {
                                    return TextFormField(
                                      controller: ctrl,
                                      focusNode: focus,
                                      textInputAction: TextInputAction.next,
                                      onChanged: (_) => _refresh(() {}),
                                      onFieldSubmitted: (_) => onSub(),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty)
                                              ? 'Required'
                                              : null,
                                      style: const TextStyle(fontSize: 13),
                                      decoration: _deco('Party Name *'),
                                    );
                                  },
                                  optionsViewBuilder: (ctx, onSel, opts) {
                                    final highlightedIndex = AutocompleteHighlightedOption.of(ctx);
                                    return Align(
                                      alignment: Alignment.topLeft,
                                      child: Material(
                                        elevation: 6,
                                        borderRadius: BorderRadius.circular(8),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 320,
                                            maxHeight: 240,
                                          ),
                                          child: SingleChildScrollView(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                for (int i = 0; i < opts.length; i++)
                                                  Builder(
                                                    builder: (_) {
                                                      final p = opts.elementAt(i);
                                                      final isHighlighted = i == highlightedIndex;
                                                      return HighlightedScrollOption(
                                                        isHighlighted: isHighlighted,
                                                        child: ListTile(
                                                          dense: true,
                                                          tileColor: isHighlighted
                                                              ? AppColors.primary.withValues(alpha: 0.16)
                                                              : null,
                                                          title: Text(p.name, style: const TextStyle(fontSize: 12.5)),
                                                          onTap: () => onSel(p),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),

                              // GST Bill No. (Strictly filtered to selected Party!)
                              Expanded(
                                flex: 3,
                                child: RawAutocomplete<ChallanEntry>(
                                  textEditingController: _gstBillNoController,
                                  focusNode: _gstBillFocusNode,
                                  displayStringForOption: (c) => c.gstBillNo,
                                  optionsBuilder: (value) {
                                    return _partyFilteredGstChallans(
                                      provider,
                                      billQuery: value.text,
                                    ).take(25);
                                  },
                                  onSelected: (ch) => _onPickChallanBill(ch, firms),
                                  fieldViewBuilder: (ctx, ctrl, focus, onSub) {
                                    return TextFormField(
                                      controller: ctrl,
                                      focusNode: focus,
                                      textInputAction: TextInputAction.next,
                                      onFieldSubmitted: (_) => onSub(),
                                      style: const TextStyle(fontSize: 13),
                                      decoration: _deco(
                                        'GST Bill No.',
                                        hint: _partyController.text.trim().isEmpty
                                            ? 'Select Party first'
                                            : '${partyBills.length} bills',
                                        suffixIcon: partyBills.isEmpty
                                            ? null
                                            : PopupMenuButton<ChallanEntry>(
                                                tooltip: 'Pick Party GST Bill',
                                                icon: const Icon(Icons.arrow_drop_down, size: 20),
                                                onSelected: (ch) => _onPickChallanBill(ch, firms),
                                                itemBuilder: (_) => partyBills
                                                    .map(
                                                      (ch) => PopupMenuItem(
                                                        value: ch,
                                                        child: Text(
                                                          'Bill #${ch.gstBillNo} • ${Formatters.currency(ch.finalAmount)} (${Formatters.shortDate(ch.date)})',
                                                          style: const TextStyle(fontSize: 12.5),
                                                        ),
                                                      ),
                                                    )
                                                    .toList(),
                                              ),
                                      ),
                                    );
                                  },
                                  optionsViewBuilder: (ctx, onSel, opts) {
                                    final highlightedIndex = AutocompleteHighlightedOption.of(ctx);
                                    return Align(
                                      alignment: Alignment.topLeft,
                                      child: Material(
                                        elevation: 6,
                                        borderRadius: BorderRadius.circular(8),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 340,
                                            maxHeight: 240,
                                          ),
                                          child: SingleChildScrollView(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                for (int i = 0; i < opts.length; i++)
                                                  Builder(
                                                    builder: (_) {
                                                      final ch = opts.elementAt(i);
                                                      final isHighlighted = i == highlightedIndex;
                                                      return HighlightedScrollOption(
                                                        isHighlighted: isHighlighted,
                                                        child: ListTile(
                                                          dense: true,
                                                          tileColor: isHighlighted
                                                              ? AppColors.primary.withValues(alpha: 0.16)
                                                              : null,
                                                          title: Text(
                                                            'Bill #${ch.gstBillNo} • ${Formatters.currency(ch.finalAmount)}',
                                                            style: const TextStyle(
                                                              fontSize: 12.5,
                                                              fontWeight: FontWeight.w600,
                                                            ),
                                                          ),
                                                          subtitle: Text(
                                                            '${ch.partyName} • ${Formatters.shortDate(ch.date)}',
                                                            style: const TextStyle(fontSize: 11),
                                                          ),
                                                          onTap: () => onSel(ch),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),

                              // Firm Name (All 18+ Firms)
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<String>(
                                  initialValue: effectiveFirm,
                                  isDense: true,
                                  isExpanded: true,
                                  decoration: _deco('Firm Name'),
                                  items: firms
                                      .map(
                                        (f) => DropdownMenuItem(
                                          value: f.name,
                                          child: Text(
                                            f.defaultBankName.isNotEmpty
                                                ? '${f.name} (${f.defaultBankName})'
                                                : f.name,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v == null) return;
                                    final found = firms.where((f) => f.name == v).firstOrNull;
                                    if (found != null) {
                                      _selectFirm(found);
                                    } else {
                                      _refresh(() => _firmName = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          // MULTI-CHALLAN FINDER & LINKER (FOR 1 CHEQUE = 1, 2, 3+ CHALLANS)
                          _buildMultiChallanLinker(provider, firms),
                          if (!isCash)
                            Builder(
                              builder: (_) {
                                final chqAmt = _parseNum(_aavelChqAmtController.text);
                                final finalAmt = _parseNum(_finalNetAmtController.text);
                                final diff = chqAmt - finalAmt;
                                if (chqAmt <= 0 || finalAmt <= 0 || diff.abs() < 0.01) {
                                  return const SizedBox.shrink();
                                }
                                final isShort = diff < 0;
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    isShort
                                        ? 'Kasar / Short Received: ${Formatters.currency(diff.abs(), showDecimals: true)} (Chq ${Formatters.currency(chqAmt)} vs Final ${Formatters.currency(finalAmt, showDecimals: true)})'
                                        : 'Excess Received: +${Formatters.currency(diff, showDecimals: true)} (Chq ${Formatters.currency(chqAmt)} vs Final ${Formatters.currency(finalAmt, showDecimals: true)})',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isShort
                                          ? AppColors.amberAccent
                                          : AppColors.cashInGreen,
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // SECTION 2: Bill Calculation, Discount, GST (+5%) & TDS (-1%)
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '2. Bill Calculation, Discount, GST (+5%) & TDS (-1%)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _billAmtController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) => _recalculateFromBill(),
                                  validator: (v) => _parseNum(v ?? '') <= 0 ? '> 0' : null,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  decoration: _deco('Bill Amt *'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 1,
                                child: TextFormField(
                                  controller: _disPctController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  textInputAction: TextInputAction.next,
                                  onChanged: (v) {
                                    if (_selectedChallanIds.isNotEmpty) {
                                      for (final id in _selectedChallanIds) {
                                        _challanDisPctControllers[id]?.text = v;
                                      }
                                      final linked = _partyAllChallans(provider)
                                          .where((c) => _selectedChallanIds.contains(c.id))
                                          .toList();
                                      _recalculateFromLinkedChallans(linked);
                                    } else {
                                      _recalculateFromBill();
                                    }
                                  },
                                  style: const TextStyle(fontSize: 13),
                                  decoration: _deco('Dis %'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _disFivePctController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) => _recalculateFromDisFivePct(),
                                  style: const TextStyle(fontSize: 13),
                                  decoration: _deco('Dis. Amt.'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _disNetAmtController,
                                  readOnly: true,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  decoration: _deco('After Dis.'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _gstFivePctController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) => _recalculateFromGstFivePct(),
                                  style: const TextStyle(fontSize: 13),
                                  decoration: _deco('GST +5%'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _gstTotalAmtController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) => _recalculateFromGstTotal(),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: _deco('With GST'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilterChip(
                                label: const Text(
                                  '-1% TDS',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                selected: _tdsApplied,
                                onSelected: _toggleTds,
                                checkmarkColor: Colors.white,
                                selectedColor: AppColors.amberAccent.withValues(alpha: 0.25),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _tdsAmtController,
                                  enabled: _tdsApplied,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) => _recalculateFromTds(),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.amberAccent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: _deco('TDS (-1%)'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _finalNetAmtController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  textInputAction: TextInputAction.next,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context).brightness == Brightness.dark
                                        ? Colors.white
                                        : Colors.black87,
                                  ),
                                  decoration: _deco('Final Amt.'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // SECTION 3: Deposit Bank & Notes
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isCash
                                ? '3. Deposit Date & Notes'
                                : '3. Deposit Bank & Notes',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 2,
                                child: AppDateInputField(
                                  labelText: 'Deposit Date',
                                  compact: true,
                                  requiredField: false,
                                  allowClear: true,
                                  selectedDate: _gaiDate,
                                  onDateChanged: (d) => _refresh(() => _gaiDate = d),
                                ),
                              ),
                              const SizedBox(width: 10),
                              if (!isCash) ...[
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: _gaiChqNoController,
                                    textInputAction: TextInputAction.next,
                                    style: const TextStyle(fontSize: 13),
                                    decoration: _deco('Deposit Chq No.'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 3,
                                  child: _buildBankPicker(
                                    controller: _gaiBankController,
                                    focusNode: _gaiBankFocusNode,
                                    label: 'Deposit Bank',
                                    banks: banks,
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                flex: 5,
                                child: TextFormField(
                                  controller: _notesController,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _save(addNext: false),
                                  style: const TextStyle(fontSize: 13),
                                  decoration: _deco('Notes / Remarks (Optional)'),
                                ),
                              ),
                            ],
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
}
