import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/bank_account.dart';
import '../../models/challan_entry.dart';
import '../../models/party.dart';
import '../../models/payment_receive_entry.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_design_tokens.dart';
import '../../utils/app_shortcuts.dart';
import '../../utils/formatters.dart';
import '../app_snack_bar.dart';
import '../common/app_ui.dart';

class PaymentReceiveEntryDialog extends StatefulWidget {
  final PaymentReceiveEntry? entryToEdit;

  const PaymentReceiveEntryDialog({super.key, this.entryToEdit});

  @override
  State<PaymentReceiveEntryDialog> createState() =>
      _PaymentReceiveEntryDialogState();
}

class _PaymentReceiveEntryDialogState extends State<PaymentReceiveEntryDialog> {
  final _formKey = GlobalKey<FormState>();

  late String _paymentMode;
  late DateTime _aavelDate;
  DateTime? _gaiDate;
  late String _firmName;

  late final TextEditingController _aavelChqNoController;
  late final TextEditingController _aavelBankController;
  late final TextEditingController _partyController;
  late final TextEditingController _gstBillNoController;
  late final TextEditingController _billAmtController;
  late final TextEditingController _disFivePctController;
  late final TextEditingController _disNetAmtController;
  late final TextEditingController _gaiChqNoController;
  late final TextEditingController _gaiBankController;
  late final TextEditingController _gstFivePctController;
  late final TextEditingController _gstTotalAmtController;
  late final TextEditingController _notesController;

  bool _isUpdatingMath = false;
  List<PaymentReceiveEntry> _duplicateMatches = const [];

  static const List<String> _firmOptions = ['JK', 'OM', 'MK', 'KK'];

  @override
  void initState() {
    super.initState();
    final e = widget.entryToEdit;
    _paymentMode = e?.paymentMode ?? 'cheque';
    _aavelDate = e?.aavelDate ?? DateTime.now();
    _gaiDate = e?.gaiDate;
    _firmName = _firmOptions.contains(e?.firmName) ? e!.firmName : 'OM';

    _aavelChqNoController = TextEditingController(text: e?.aavelChqNo ?? '');
    _aavelBankController = TextEditingController(text: e?.aavelBankName ?? '');
    _partyController = TextEditingController(text: e?.partyName ?? '');
    _gstBillNoController = TextEditingController(text: e?.gstBillNo ?? '');

    final double bill = e?.billAmount ?? 0.0;
    final double dis5 = e?.discountAmount ?? 0.0;
    final double disNet = (bill - dis5).clamp(0.0, double.infinity).toDouble();
    final gst5 = e?.gstFivePctAmount ?? 0;
    final gstTotal = e?.gstTotalAmount ?? 0;

    _billAmtController = TextEditingController(
      text: e != null ? _fmtNum(bill) : '',
    );
    _disFivePctController = TextEditingController(
      text: e != null ? _fmtNum(dis5) : '',
    );
    _disNetAmtController = TextEditingController(
      text: e != null ? _fmtNum(disNet) : '',
    );
    _gaiChqNoController = TextEditingController(text: e?.gaiChqNo ?? '');
    _gaiBankController = TextEditingController(text: e?.gaiBankName ?? '');
    _gstFivePctController = TextEditingController(
      text: e != null ? _fmtNum(gst5) : '',
    );
    _gstTotalAmtController = TextEditingController(
      text: e != null ? _fmtNum(gstTotal) : '',
    );
    _notesController = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _aavelChqNoController.dispose();
    _aavelBankController.dispose();
    _partyController.dispose();
    _gstBillNoController.dispose();
    _billAmtController.dispose();
    _disFivePctController.dispose();
    _disNetAmtController.dispose();
    _gaiChqNoController.dispose();
    _gaiBankController.dispose();
    _gstFivePctController.dispose();
    _gstTotalAmtController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _fmtNum(double v) {
    if (v == 0) return '0';
    if (v % 1 == 0) return v.toStringAsFixed(0);
    return v.toStringAsFixed(2);
  }

  double _parseNum(String s) =>
      double.tryParse(s.replaceAll(',', '').trim()) ?? 0.0;

  void _recalculateFromBill() {
    if (_isUpdatingMath) return;
    _isUpdatingMath = true;
    final bill = _parseNum(_billAmtController.text);
    final dis5 = bill * 0.05;
    final disNet = bill - dis5;
    final gst5 = disNet * 0.05;
    final gstTotal = disNet + gst5;
    _disFivePctController.text = bill == 0 ? '' : _fmtNum(dis5);
    _disNetAmtController.text = bill == 0 ? '' : _fmtNum(disNet);
    _gstFivePctController.text = bill == 0 ? '' : _fmtNum(gst5);
    _gstTotalAmtController.text = bill == 0 ? '' : _fmtNum(gstTotal);
    _isUpdatingMath = false;
    _checkDuplicateMatch();
  }

  void _recalculateFromDisFivePct() {
    if (_isUpdatingMath) return;
    _isUpdatingMath = true;
    final bill = _parseNum(_billAmtController.text);
    final dis5 = _parseNum(_disFivePctController.text);
    final disNet = (bill - dis5).clamp(0.0, double.infinity);
    final gst5 = disNet * 0.05;
    final gstTotal = disNet + gst5;
    _disNetAmtController.text = _fmtNum(disNet);
    _gstFivePctController.text = _fmtNum(gst5);
    _gstTotalAmtController.text = _fmtNum(gstTotal);
    _isUpdatingMath = false;
  }

  void _recalculateFromGstFivePct() {
    if (_isUpdatingMath) return;
    _isUpdatingMath = true;
    final disNet = _parseNum(_disNetAmtController.text);
    final gst5 = _parseNum(_gstFivePctController.text);
    _gstTotalAmtController.text = _fmtNum(disNet + gst5);
    _isUpdatingMath = false;
  }

  void _checkDuplicateMatch() {
    final bill = _parseNum(_billAmtController.text);
    if (bill <= 0) {
      if (_duplicateMatches.isNotEmpty) {
        setState(() => _duplicateMatches = const []);
      }
      return;
    }
    final provider = context.read<ChallanProvider>();
    final matches = provider.findPaymentReceiveDateAmountMatches(
      _aavelDate,
      bill,
      excludeId: widget.entryToEdit?.id,
    );
    setState(() => _duplicateMatches = matches);
  }

  void _onPickChallanBill(ChallanEntry challan) {
    _gstBillNoController.text = challan.gstBillNo;
    if (_partyController.text.trim().isEmpty) {
      _partyController.text = challan.partyName;
    }
    for (final f in _firmOptions) {
      if (challan.gstBillNo.toUpperCase().startsWith(f)) {
        setState(() => _firmName = f);
        break;
      }
    }
    if (challan.finalAmount > 0) {
      _billAmtController.text = _fmtNum(challan.finalAmount);
      _recalculateFromBill();
    }
  }

  void _setMode(String mode) {
    setState(() => _paymentMode = mode);
  }

  Future<void> _save({required bool addNext}) async {
    if (!_formKey.currentState!.validate()) return;

    final billAmt = _parseNum(_billAmtController.text);
    if (billAmt <= 0) {
      AppSnackBar.show(
        context,
        message: 'Bill Amount must be greater than 0',
        backgroundColor: AppColors.overdueRed,
      );
      return;
    }

    final dis5 = _parseNum(_disFivePctController.text);
    final gst5 = _parseNum(_gstFivePctController.text);
    final gstTotal = _parseNum(_gstTotalAmtController.text);
    final disPct = billAmt > 0 ? (dis5 / billAmt) * 100.0 : 5.0;

    final provider = context.read<ChallanProvider>();
    final isEdit = widget.entryToEdit != null;

    final entry = PaymentReceiveEntry(
      id: widget.entryToEdit?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      paymentMode: _paymentMode,
      aavelDate: _aavelDate,
      aavelChqNo: _paymentMode == 'cash'
          ? ''
          : _aavelChqNoController.text.trim(),
      aavelBankName: _paymentMode == 'cash'
          ? ''
          : _aavelBankController.text.trim(),
      partyName: _partyController.text.trim(),
      gstBillNo: _gstBillNoController.text.trim(),
      billAmount: billAmt,
      discountPct: disPct,
      discountAmount: dis5,
      gaiDate: _gaiDate,
      gaiChqNo: _gaiChqNoController.text.trim(),
      gaiBankName: _gaiBankController.text.trim(),
      gstFivePctAmount: gst5,
      gstTotalAmount: gstTotal,
      firmName: _firmName,
      notes: _notesController.text.trim(),
      createdAt: widget.entryToEdit?.createdAt ?? DateTime.now(),
    );

    if (isEdit) {
      await provider.updatePaymentReceiveEntry(entry);
    } else {
      await provider.addPaymentReceiveEntry(entry);
    }

    if (!mounted) return;
    AppSnackBar.show(
      context,
      message: isEdit ? 'Payment Receive updated' : 'Payment Receive added',
    );

    if (addNext && !isEdit) {
      _aavelChqNoController.clear();
      _aavelBankController.clear();
      _partyController.clear();
      _gstBillNoController.clear();
      _billAmtController.clear();
      _disFivePctController.clear();
      _disNetAmtController.clear();
      _gaiChqNoController.clear();
      _gaiBankController.clear();
      _gstFivePctController.clear();
      _gstTotalAmtController.clear();
      _notesController.clear();
      setState(() {
        _gaiDate = null;
        _duplicateMatches = const [];
      });
      return;
    }

    Navigator.of(context).pop(true);
  }

  Widget _shortcutChip(String keys, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            keys,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  InputDecoration _compactDeco(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
    );
  }

  Widget _buildBankAutocomplete({
    required TextEditingController controller,
    required String label,
    required List<BankAccount> banks,
    bool enabled = true,
  }) {
    final names = banks.map((b) => b.bankName.trim()).where((s) => s.isNotEmpty).toSet().toList();
    return RawAutocomplete<String>(
      textEditingController: controller,
      focusNode: FocusNode(),
      optionsBuilder: (value) {
        final q = value.text.trim().toLowerCase();
        if (q.isEmpty) return names;
        return names.where((n) => n.toLowerCase().contains(q));
      },
      fieldViewBuilder: (ctx, ctrl, focusNode, onFieldSubmitted) {
        return TextFormField(
          controller: ctrl,
          focusNode: focusNode,
          enabled: enabled,
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) => onFieldSubmitted(),
          style: const TextStyle(fontSize: 12),
          decoration: _compactDeco(label),
        );
      },
      optionsViewBuilder: (ctx, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220, maxHeight: 180),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (c, i) {
                  final opt = options.elementAt(i);
                  return ListTile(
                    dense: true,
                    title: Text(opt, style: const TextStyle(fontSize: 12)),
                    onTap: () => onSelected(opt),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final parties = provider.parties;
    final banks = provider.bankAccounts;
    final allGstChallans = provider.challans
        .where((c) => c.gstBillNo.trim().isNotEmpty)
        .toList();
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
        child: Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDesignTokens.radiusXl),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1420),
            child: Form(
              key: _formKey,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header + Shortcuts
                    Row(
                      children: [
                        Icon(
                          Icons.payments_outlined,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isEdit
                              ? 'Edit Payment Receive Entry'
                              : 'Add Payment Receive (Single-Row Entry)',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _shortcutChip('Alt+1/2', 'Cash/Cheque'),
                              _shortcutChip('Ctrl+S', 'Save'),
                              if (!isEdit)
                                _shortcutChip('Ctrl+Shift+S', 'Save & Next'),
                              _shortcutChip('Enter/Tab', 'Next'),
                              _shortcutChip('Esc', 'Close'),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Duplicate Date + Amount warning
                    if (_duplicateMatches.isNotEmpty) ...[
                      AppAlertBanner(
                        icon: Icons.warning_amber_rounded,
                        color: AppColors.amberAccent,
                        title:
                            'Date + Amount match found (${_duplicateMatches.length})',
                        subtitle:
                            'Already exists: ${_duplicateMatches.first.partyName} • ${Formatters.currency(_duplicateMatches.first.billAmount)} on ${Formatters.shortDate(_duplicateMatches.first.aavelDate)}',
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Single-row Excel-style entry strip (all fields in 1 row)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.dividerLine(context, alpha: 0.25),
                        ),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: 1360,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Mode: Cash / Cheque
                              SizedBox(
                                width: 132,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Mode',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    SegmentedButton<String>(
                                      segments: const [
                                        ButtonSegment(
                                          value: 'cash',
                                          label: Text(
                                            'Cash',
                                            style: TextStyle(fontSize: 11),
                                          ),
                                        ),
                                        ButtonSegment(
                                          value: 'cheque',
                                          label: Text(
                                            'Chq',
                                            style: TextStyle(fontSize: 11),
                                          ),
                                        ),
                                      ],
                                      selected: {_paymentMode},
                                      onSelectionChanged: (s) =>
                                          _setMode(s.first),
                                      showSelectedIcon: false,
                                      style: const ButtonStyle(
                                        visualDensity: VisualDensity.compact,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        padding: WidgetStatePropertyAll(
                                          EdgeInsets.symmetric(horizontal: 6),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Aavel Date
                              SizedBox(
                                width: 118,
                                child: AppDateInputField(
                                  labelText: 'Aavel Date *',
                                  compact: true,
                                  selectedDate: _aavelDate,
                                  onDateChanged: (d) {
                                    if (d != null) {
                                      setState(() => _aavelDate = d);
                                      _checkDuplicateMatch();
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Aavel Chq No.
                              SizedBox(
                                width: 84,
                                child: TextFormField(
                                  controller: _aavelChqNoController,
                                  enabled: !isCash,
                                  textInputAction: TextInputAction.next,
                                  style: const TextStyle(fontSize: 12),
                                  decoration: _compactDeco(
                                    'Chq No.',
                                    hint: isCash ? 'Cash' : '',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Aavel Bank Name
                              SizedBox(
                                width: 108,
                                child: _buildBankAutocomplete(
                                  controller: _aavelBankController,
                                  label: 'Bank Name',
                                  banks: banks,
                                  enabled: !isCash,
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Party Name (Autocomplete)
                              SizedBox(
                                width: 135,
                                child: RawAutocomplete<Party>(
                                  textEditingController: _partyController,
                                  focusNode: FocusNode(),
                                  displayStringForOption: (p) => p.name,
                                  optionsBuilder: (value) {
                                    final q = value.text.trim().toLowerCase();
                                    if (q.isEmpty) return parties.take(15);
                                    return parties.where(
                                      (p) => p.name.toLowerCase().contains(q),
                                    );
                                  },
                                  onSelected: (p) {
                                    _partyController.text = p.name;
                                  },
                                  fieldViewBuilder: (ctx, ctrl, focus, onSub) {
                                    return TextFormField(
                                      controller: ctrl,
                                      focusNode: focus,
                                      textInputAction: TextInputAction.next,
                                      onFieldSubmitted: (_) => onSub(),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty)
                                              ? 'Required'
                                              : null,
                                      style: const TextStyle(fontSize: 12),
                                      decoration: _compactDeco('Party Name *'),
                                    );
                                  },
                                  optionsViewBuilder: (ctx, onSel, opts) {
                                    return Align(
                                      alignment: Alignment.topLeft,
                                      child: Material(
                                        elevation: 6,
                                        borderRadius: BorderRadius.circular(8),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 250,
                                            maxHeight: 200,
                                          ),
                                          child: ListView.builder(
                                            padding: EdgeInsets.zero,
                                            shrinkWrap: true,
                                            itemCount: opts.length,
                                            itemBuilder: (c, i) {
                                              final p = opts.elementAt(i);
                                              return ListTile(
                                                dense: true,
                                                title: Text(
                                                  p.name,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                onTap: () => onSel(p),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 6),

                              // GST Bill No. (Autocomplete from Party's GST Challans)
                              SizedBox(
                                width: 92,
                                child: RawAutocomplete<ChallanEntry>(
                                  textEditingController: _gstBillNoController,
                                  focusNode: FocusNode(),
                                  displayStringForOption: (c) =>
                                      c.gstBillNo,
                                  optionsBuilder: (value) {
                                    final partyQ =
                                        _partyController.text.trim().toLowerCase();
                                    final billQ =
                                        value.text.trim().toLowerCase();
                                    return allGstChallans.where((c) {
                                      final partyMatch = partyQ.isEmpty ||
                                          c.partyName
                                              .toLowerCase()
                                              .contains(partyQ);
                                      final billMatch = billQ.isEmpty ||
                                          c.gstBillNo
                                              .toLowerCase()
                                              .contains(billQ);
                                      return partyMatch && billMatch;
                                    }).take(20);
                                  },
                                  onSelected: _onPickChallanBill,
                                  fieldViewBuilder: (ctx, ctrl, focus, onSub) {
                                    return TextFormField(
                                      controller: ctrl,
                                      focusNode: focus,
                                      textInputAction: TextInputAction.next,
                                      onFieldSubmitted: (_) => onSub(),
                                      style: const TextStyle(fontSize: 12),
                                      decoration: _compactDeco('GST Bill No.'),
                                    );
                                  },
                                  optionsViewBuilder: (ctx, onSel, opts) {
                                    return Align(
                                      alignment: Alignment.topLeft,
                                      child: Material(
                                        elevation: 6,
                                        borderRadius: BorderRadius.circular(8),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 280,
                                            maxHeight: 200,
                                          ),
                                          child: ListView.builder(
                                            padding: EdgeInsets.zero,
                                            shrinkWrap: true,
                                            itemCount: opts.length,
                                            itemBuilder: (c, i) {
                                              final ch = opts.elementAt(i);
                                              return ListTile(
                                                dense: true,
                                                title: Text(
                                                  'Bill #${ch.gstBillNo} • ${Formatters.currency(ch.finalAmount)}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                subtitle: Text(
                                                  ch.partyName,
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                  ),
                                                ),
                                                onTap: () => onSel(ch),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Bill Amt.
                              SizedBox(
                                width: 88,
                                child: TextFormField(
                                  controller: _billAmtController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) => _recalculateFromBill(),
                                  validator: (v) {
                                    final n = _parseNum(v ?? '');
                                    return n <= 0 ? '> 0' : null;
                                  },
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: _compactDeco('Bill Amt *'),
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Dis -5%
                              SizedBox(
                                width: 72,
                                child: TextFormField(
                                  controller: _disFivePctController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) =>
                                      _recalculateFromDisFivePct(),
                                  style: const TextStyle(fontSize: 12),
                                  decoration: _compactDeco('Dis -5%'),
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Dis. Amt. (Net after 5%)
                              SizedBox(
                                width: 82,
                                child: TextFormField(
                                  controller: _disNetAmtController,
                                  readOnly: true,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: _compactDeco('Dis. Amt.'),
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Gai Date
                              SizedBox(
                                width: 118,
                                child: AppDateInputField(
                                  labelText: 'Gai Date',
                                  compact: true,
                                  requiredField: false,
                                  allowClear: true,
                                  selectedDate: _gaiDate,
                                  onDateChanged: (d) =>
                                      setState(() => _gaiDate = d),
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Gai Chq No.
                              SizedBox(
                                width: 82,
                                child: TextFormField(
                                  controller: _gaiChqNoController,
                                  textInputAction: TextInputAction.next,
                                  style: const TextStyle(fontSize: 12),
                                  decoration: _compactDeco('Gai Chq'),
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Gai Bank
                              SizedBox(
                                width: 102,
                                child: _buildBankAutocomplete(
                                  controller: _gaiBankController,
                                  label: 'Gai Bank',
                                  banks: banks,
                                ),
                              ),
                              const SizedBox(width: 6),

                              // GST +5%
                              SizedBox(
                                width: 74,
                                child: TextFormField(
                                  controller: _gstFivePctController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) =>
                                      _recalculateFromGstFivePct(),
                                  style: const TextStyle(fontSize: 12),
                                  decoration: _compactDeco('GST +5%'),
                                ),
                              ),
                              const SizedBox(width: 6),

                              // GST Amt. (Total)
                              SizedBox(
                                width: 86,
                                child: TextFormField(
                                  controller: _gstTotalAmtController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textInputAction: TextInputAction.next,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                  decoration: _compactDeco('GST Amt.'),
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Firm Name (JK, OM, MK, KK)
                              SizedBox(
                                width: 72,
                                child: DropdownButtonFormField<String>(
                                  initialValue: _firmName,
                                  isDense: true,
                                  decoration: _compactDeco('Firm'),
                                  items: _firmOptions
                                      .map(
                                        (f) => DropdownMenuItem(
                                          value: f,
                                          child: Text(
                                            f,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => _firmName = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Optional Notes + Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _notesController,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _save(addNext: false),
                            style: const TextStyle(fontSize: 12),
                            decoration: _compactDeco(
                              'Notes / Remarks (Optional)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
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
                        AppPrimaryButton(
                          label: isEdit ? 'Update Entry' : 'Save Entry',
                          icon: Icons.check,
                          onPressed: () => _save(addNext: false),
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
    );
  }
}
