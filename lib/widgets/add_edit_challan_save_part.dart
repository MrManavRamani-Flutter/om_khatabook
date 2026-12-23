part of 'add_edit_challan_dialog.dart';

extension _AddEditChallanSaveExt on _AddEditChallanDialogState {
  Future<void> _saveEntry({bool addNext = false}) async {
    if (!_formKey.currentState!.validate()) return;

    final partyName = (_selectedParty != null
            ? _selectedParty!.name
            : _partySearchController.text)
        .trim();
    if (partyName.isEmpty) {
      AppSnackBar.showRaw(context, 
        const SnackBar(
          content: Text('Please select or enter a Party name'),
          backgroundColor: AppColors.warningText,
        ),
      );
      return;
    }

    final provider = context.read<ChallanProvider>();
    final formattedPartyName = provider.formatCasedText(partyName);

    Party? matchingParty = provider.parties.cast<Party?>().firstWhere(
      (p) =>
          p?.name.trim().toLowerCase() == partyName.toLowerCase() ||
          p?.name.trim().toLowerCase() == formattedPartyName.toLowerCase(),
      orElse: () => null,
    );
    if (matchingParty == null) {
      final choice = await _promptNewPartyConfirmation(formattedPartyName);
      if (!mounted || choice == null) return;

      if (choice == 'edit') {
        final created = await showDialog<Party>(
          context: context,
          builder: (_) => AddEditPartyDialog(initialName: formattedPartyName),
        );
        if (!mounted || created == null) return;
        matchingParty = created;
      } else if (choice == 'quick_add') {
        matchingParty = await provider.addParty(name: formattedPartyName);
        if (!mounted) return;
      } else {
        return;
      }

      final cased = provider.formatCasedText(matchingParty.name);
      _updateState(() {
        _selectedParty = matchingParty;
        _partySearchController.text = cased;
        _partyTextEditingController?.text = cased;
      });
    }
    _selectedParty = matchingParty;

    final challanAmt =
        double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    final discountPct =
        (double.tryParse(_discountController.text.trim()) ?? 0.0)
            .clamp(0.0, 100.0);
    final discountAmt = _computeDiscountAmount(challanAmt);
    final finalAmt =
        double.tryParse(_finalAmountController.text.trim()) ?? 0.0;
    final gstAmt =
        _hasGst ? (double.tryParse(_gstAmountController.text.trim()) ?? 0.0) : 0.0;
    final formattedGstBillNo =
        _hasGst ? _gstBillNoController.text.trim().toUpperCase() : '';

    double paidAmt = 0.0;
    bool cashPaidBool = false;

    if (_paymentOption == PaymentOption.cash) {
      if (_cashPaymentMode == CashPaymentMode.fullyPaid) {
        paidAmt = finalAmt;
        cashPaidBool = true;
      } else if (_cashPaymentMode == CashPaymentMode.unpaid) {
        paidAmt = 0.0;
        cashPaidBool = false;
      } else {
        paidAmt = double.tryParse(_paidAmountController.text.trim()) ?? 0.0;
        if (paidAmt >= finalAmt) {
          paidAmt = finalAmt;
          cashPaidBool = true;
        } else if (paidAmt <= 0) {
          paidAmt = 0.0;
          cashPaidBool = false;
        } else {
          cashPaidBool = false;
        }
      }
    }

    final formattedChallanNo = _challanNoController.text.trim().toUpperCase();
    final duplicateChallan = provider.challans.cast<ChallanEntry?>().firstWhere(
      (c) =>
          c != null &&
          c.id != widget.entryToEdit?.id &&
          c.challanNo.trim().toUpperCase() == formattedChallanNo,
      orElse: () => null,
    );
    if (duplicateChallan != null) {
      final proceed =
          await _promptDuplicateChallanConfirmation(duplicateChallan);
      if (!proceed || !mounted) return;
    }

    final formattedDesignNo = _designNoController.text.trim().toUpperCase();
    final formattedDescription = provider.formatCasedText(
      combineDescriptionAndSize(
        _descriptionController.text,
        _sizeController.text,
      ),
    );
    final qtyVal = double.tryParse(_qtyController.text.trim()) ?? 0.0;
    final rateVal = double.tryParse(_rateController.text.trim()) ?? 0.0;

    final List<ChallanLineItem> lineItems = [];
    if (_extraItems.isNotEmpty) {
      final primaryAmt =
          double.tryParse(_primaryItemAmountController.text.trim()) ??
              (qtyVal > 0 && rateVal > 0 ? _roundHalfUp(qtyVal * rateVal) : 0.0);
      if (formattedDesignNo.isNotEmpty ||
          formattedDescription.isNotEmpty ||
          qtyVal > 0 ||
          rateVal > 0 ||
          primaryAmt > 0) {
        lineItems.add(
          ChallanLineItem(
            designNo: formattedDesignNo,
            description: formattedDescription,
            qty: qtyVal,
            rate: rateVal,
            amount: primaryAmt,
          ),
        );
      }
      for (final extra in _extraItems) {
        final dNo = extra.designNoController.text.trim().toUpperCase();
        final desc = provider.formatCasedText(
          combineDescriptionAndSize(
            extra.descriptionController.text,
            extra.sizeController.text,
          ),
        );
        final q = double.tryParse(extra.qtyController.text.trim()) ?? 0.0;
        final r = double.tryParse(extra.rateController.text.trim()) ?? 0.0;
        final a = double.tryParse(extra.amountController.text.trim()) ??
            (q > 0 && r > 0 ? _roundHalfUp(q * r) : 0.0);
        if (dNo.isNotEmpty || desc.isNotEmpty || q > 0 || r > 0 || a > 0) {
          lineItems.add(
            ChallanLineItem(
              designNo: dNo,
              description: desc,
              qty: q,
              rate: r,
              amount: a,
            ),
          );
        }
      }
    }

    final totalQtyVal = lineItems.length > 1
        ? lineItems.fold<double>(0.0, (sum, item) => sum + item.qty)
        : qtyVal;
    final effectiveDesignNo = formattedDesignNo.isNotEmpty
        ? formattedDesignNo
        : (lineItems.isNotEmpty ? lineItems.first.designNo : '');
    final effectiveDescription = formattedDescription.isNotEmpty
        ? formattedDescription
        : (lineItems.isNotEmpty ? lineItems.first.description : '');
    final effectiveRateVal = lineItems.length > 1
        ? (lineItems.first.rate > 0 ? lineItems.first.rate : rateVal)
        : rateVal;
    final savedItems = lineItems.length > 1 ? lineItems : const <ChallanLineItem>[];
    final formattedNotes =
        provider.formatCasedText(_notesController.text.trim());
    final formattedBankName =
        provider.formatCasedText(_bankNameController.text.trim());

    ChequeDetails? cheque;
    if (_paymentOption == PaymentOption.cheque) {
      final parsedChk =
          double.tryParse(_chequeAmountController.text.trim()) ?? 0.0;
      final chkAmt = parsedChk > 0 ? parsedChk : finalAmt;
      cheque = ChequeDetails(
        chequeDate: _chequeDate,
        chequeNo: _chequeNoController.text.trim(),
        bankName: formattedBankName,
        chequeAmount: chkAmt,
        status: _chequeStatus,
      );
    }

    final partyId = _selectedParty?.id ??
        provider.parties
            .firstWhere(
              (p) => p.name.toLowerCase() == formattedPartyName.toLowerCase(),
              orElse: () => Party(
                id: '',
                name: formattedPartyName,
                createdAt: DateTime.now(),
              ),
            )
            .id;

    final duplicate = provider.findDuplicateChallan(
      date: _selectedDate,
      challanNo: formattedChallanNo,
      partyId: partyId,
      partyName: formattedPartyName,
      excludeId: widget.entryToEdit?.id,
    );
    if (duplicate != null && mounted) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.warningAccent),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Duplicate Challan Detected',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Text(
            'A challan already exists with the same Date, Party & Challan No.:\n\n'
            '• Challan #: ${duplicate.challanNo}\n'
            '• Party: ${duplicate.partyName}\n'
            '• Date: ${Formatters.date(duplicate.date)}\n'
            '• Final Amount: ${Formatters.currency(duplicate.finalAmount)}\n\n'
            'Do you still want to save this entry?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(AppStrings.cancel),
            ),
            AppPrimaryButton(
              label: 'Save Anyway',
              backgroundColor: AppColors.warningAccent,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
    }

    const uName = 'OM MAVTAR';
    const uRole = 'MASTER';

    if (widget.entryToEdit != null) {
      final confirmed = await promptPasswordConfirmation(
        context,
        title: 'Confirm Update Challan',
        message:
            'Enter password to confirm updating Challan #$formattedChallanNo for $formattedPartyName.',
        actionLabel: 'Update Entry',
        icon: Icons.edit_note,
        iconColor: AppColors.primary,
      );

      if (!confirmed) {
        if (mounted) {
          AppSnackBar.showRaw(context, 
            SnackBar(
              content: const Text(
                'Password verification cancelled. Your form details are preserved.',
              ),
              backgroundColor: AppColors.primaryDark,
              duration: const Duration(seconds: 2),
            ),
          );
        }
        return;
      }
    }

    final dueDateToSave = (_paymentOption == PaymentOption.cash &&
            _cashPaymentMode == CashPaymentMode.fullyPaid)
        ? null
        : (_paymentOption == PaymentOption.cheque &&
                cheque?.status == ChequeStatus.cleared)
            ? null
            : _paymentDueDate;

    if (widget.entryToEdit != null) {
      final updated = widget.entryToEdit!.copyWith(
        date: _selectedDate,
        challanNo: formattedChallanNo,
        partyId: partyId.isNotEmpty ? partyId : widget.entryToEdit!.partyId,
        partyName: formattedPartyName,
        designNo: effectiveDesignNo,
        description: effectiveDescription,
        qty: totalQtyVal,
        rate: effectiveRateVal,
        challanAmount: challanAmt,
        discountAmount: discountAmt,
        discountPercent: discountPct,
        finalAmount: finalAmt,
        paidAmount: paidAmt,
        gstBillNo: formattedGstBillNo,
        gstAmount: gstAmt,
        paymentOption: _paymentOption,
        isCashPaid: cashPaidBool,
        chequeDetails: cheque,
        paymentDueDate: dueDateToSave,
        clearPaymentDueDate: dueDateToSave == null,
        notes: formattedNotes,
        items: savedItems,
      );
      await provider.updateChallan(
        updated,
        performedBy: uName,
        userRole: uRole,
      );
    } else {
      await provider.addChallan(
        date: _selectedDate,
        challanNo: formattedChallanNo,
        partyId: partyId,
        partyName: formattedPartyName,
        designNo: effectiveDesignNo,
        description: effectiveDescription,
        qty: totalQtyVal,
        rate: effectiveRateVal,
        challanAmount: challanAmt,
        discountAmount: discountAmt,
        discountPercent: discountPct,
        finalAmount: finalAmt,
        paidAmount: paidAmt,
        gstBillNo: formattedGstBillNo,
        gstAmount: gstAmt,
        paymentOption: _paymentOption,
        isCashPaid: cashPaidBool,
        chequeDetails: cheque,
        paymentDueDate: dueDateToSave,
        notes: formattedNotes,
        items: savedItems,
        performedBy: uName,
        userRole: uRole,
      );
    }

    if (addNext && widget.entryToEdit == null) {
      if (mounted) {
        AppSnackBar.showRaw(context, 
          SnackBar(
            content: Text(
              'Challan #$formattedChallanNo saved! Ready for next entry.',
            ),
            backgroundColor: AppColors.primary,
            duration: const Duration(seconds: 2),
          ),
        );
        _resetForNextEntry();
      }
      return;
    }

    if (mounted) Navigator.of(context).pop(true);
  }

  Widget _buildDialog(BuildContext context) {
    final isEdit = widget.entryToEdit != null;
    final provider = context.read<ChallanProvider>();
    final parties = provider.parties;
    final casingStyle = provider.textCasingStyle;
    final isDark =
        provider.isDarkMode || Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;
    final useExcelRow = screenWidth >= 920;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): _handleEnterKey,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _handleEnterKey,
        const SingleActivator(LogicalKeyboardKey.enter, control: true):
            _saveEntry,
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): _saveEntry,
        ...AppShortcuts.bothModifiers(LogicalKeyboardKey.keyS, _saveEntry),
        ...AppShortcuts.bothModifiers(LogicalKeyboardKey.keyI, _addExtraItem),
        if (!isEdit)
          ...AppShortcuts.bothModifiers(
            LogicalKeyboardKey.keyS,
            () => _saveEntry(addNext: true),
            shift: true,
          ),
        const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () =>
            _updateState(() => _paymentOption = PaymentOption.cash),
        const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
            _updateState(() => _paymentOption = PaymentOption.cheque),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: FocusScope(
        autofocus: true,
        child: Dialog.fullscreen(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Row(
              children: [
                Text(
                  isEdit ? 'Edit Challan & Bill Entry' : 'New Challan & Bill Entry',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                if (useExcelRow) ...[
                  const SizedBox(width: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _shortcutHintChip('${AppShortcuts.primaryModifierLabel}+I', 'Add Item'),
                          const SizedBox(width: 6),
                          _shortcutHintChip('${AppShortcuts.primaryModifierLabel}+S', 'Save'),
                          if (!isEdit) ...[
                            const SizedBox(width: 6),
                            _shortcutHintChip('${AppShortcuts.primaryModifierLabel}+⇧+S', 'Save & Next'),
                          ],
                          const SizedBox(width: 6),
                          _shortcutHintChip('Alt+1/2', 'Cash/Cheque'),
                          const SizedBox(width: 6),
                          _shortcutHintChip('Enter/Tab', 'Next Field'),
                          const SizedBox(width: 6),
                          _shortcutHintChip('Esc', 'Close'),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1680),
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 12 : 20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: FocusTraversalGroup(
                          policy: OrderedTraversalPolicy(),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.only(top: 8, bottom: 4),
                            child: _buildResponsiveBody(
                              context: context,
                              isEdit: isEdit,
                              isMobile: isMobile,
                              useExcelRow: useExcelRow,
                              isDark: isDark,
                              parties: parties,
                              casingStyle: casingStyle,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      AnimatedBuilder(
                        animation: Listenable.merge([
                          _finalAmountController,
                          _challanAmountController,
                        ]),
                        builder: (ctx, _) {
                          final finalAmt =
                              double.tryParse(_finalAmountController.text.trim()) ??
                                  0.0;
                          final challanAmt = double.tryParse(
                                  _challanAmountController.text.trim()) ??
                              0.0;
                          final amt = finalAmt > 0 ? finalAmt : challanAmt;
                          final matches = ctx
                              .read<ChallanProvider>()
                              .findChallanDateAmountMatches(
                                _selectedDate,
                                amt,
                                excludeId: widget.entryToEdit?.id,
                              );
                          if (matches.isEmpty) return const SizedBox.shrink();
                          final preview = matches
                              .take(2)
                              .map((m) => '#${m.challanNo} (${m.partyName})')
                              .join(', ');
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: AppAlertBanner(
                              icon: Icons.warning_amber_rounded,
                              title:
                                  'Duplicate Match Alert (${Formatters.shortDate(_selectedDate)} • ${Formatters.currency(amt)}): Already exists in $preview',
                              color: AppColors.amberAccent,
                              backgroundColor: AppColors.amberAccent
                                  .withValues(alpha: isDark ? 0.18 : 0.10),
                              borderColor: AppColors.amberAccent,
                            ),
                          );
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('${AppStrings.cancel} (Esc)'),
                          ),
                          if (!isEdit) ...[
                            const SizedBox(width: 10),
                            AppSecondaryButton(
                              icon: Icons.add_circle_outline,
                              label:
                                  '${AppStrings.saveAndAddNext} (${AppShortcuts.primaryModifierLabel}+⇧+S)',
                              foregroundColor: AppColors.primary,
                              borderColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              onPressed: () => _saveEntry(addNext: true),
                            ),
                          ],
                          const SizedBox(width: 12),
                          AppPrimaryButton(
                            focusNode: _saveButtonFocusNode,
                            icon: Icons.save,
                            label: isEdit
                                ? 'Update Entry (${AppShortcuts.primaryModifierLabel}+S)'
                                : 'Save Challan Entry (${AppShortcuts.primaryModifierLabel}+S)',
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 14,
                            ),
                            onPressed: () => _saveEntry(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

}
