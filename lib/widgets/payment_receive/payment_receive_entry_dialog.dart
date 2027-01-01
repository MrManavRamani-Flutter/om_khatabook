import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/bank_account.dart';
import '../../models/challan_entry.dart';
import '../../models/firm_account.dart';
import '../../models/party.dart';
import '../../models/payment_receive_entry.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/app_shortcuts.dart';
import '../../utils/formatters.dart';
import '../app_snack_bar.dart';
import '../challan_form/challan_party_autocomplete.dart';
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
  late bool _tdsApplied;
  bool _showChallanLinker = false;
  final Set<String> _selectedChallanIds = {};

  late final TextEditingController _challanSearchCtrl;
  late final TextEditingController _aavelChqNoController;
  late final TextEditingController _aavelBankController;
  late final TextEditingController _aavelChqAmtController;
  late final TextEditingController _partyController;
  late final TextEditingController _gstBillNoController;
  late final TextEditingController _billAmtController;
  late final TextEditingController _disPctController;
  late final TextEditingController _disFivePctController;
  late final TextEditingController _disNetAmtController;
  late final TextEditingController _gaiChqNoController;
  late final TextEditingController _gaiBankController;
  late final TextEditingController _gstFivePctController;
  late final TextEditingController _gstTotalAmtController;
  late final TextEditingController _tdsAmtController;
  late final TextEditingController _finalNetAmtController;
  late final TextEditingController _notesController;

  late final FocusNode _aavelBankFocusNode;
  late final FocusNode _partyFocusNode;
  late final FocusNode _gstBillFocusNode;
  late final FocusNode _gaiBankFocusNode;

  bool _isUpdatingMath = false;
  List<PaymentReceiveEntry> _duplicateMatches = const [];

  @override
  void initState() {
    super.initState();
    final e = widget.entryToEdit;
    _paymentMode = e?.paymentMode ?? 'cheque';
    _aavelDate = e?.aavelDate ?? DateTime.now();
    _gaiDate = e?.gaiDate;
    _firmName = (e?.firmName.trim().isNotEmpty ?? false) ? e!.firmName.trim() : '';
    _tdsApplied = e?.tdsApplied ?? false;
    if (e != null) {
      _selectedChallanIds.addAll(e.linkedChallanIds);
      _showChallanLinker = e.linkedChallanIds.isNotEmpty;
    }

    _challanSearchCtrl = TextEditingController();
    _aavelChqNoController = TextEditingController(text: e?.aavelChqNo ?? '');
    _aavelBankController = TextEditingController(text: e?.aavelBankName ?? '');
    _aavelChqAmtController = TextEditingController(
      text: (e != null && e.aavelChqAmount > 0) ? _fmtNum(e.aavelChqAmount) : '',
    );
    _partyController = TextEditingController(text: e?.partyName ?? '');
    _gstBillNoController = TextEditingController(text: e?.gstBillNo ?? '');

    final double bill = e?.billAmount ?? 0.0;
    final double dis5 = e?.discountAmount ?? 0.0;
    final double disNet = (bill - dis5).clamp(0.0, double.infinity).toDouble();
    final double gst5 = e?.gstFivePctAmount ?? 0.0;
    final double gstTotal = e?.gstTotalAmount ?? 0.0;
    final double tdsAmt = e?.tdsAmount ?? 0.0;
    final double finalNet = e?.effectiveFinalAmount ?? 0.0;

    _billAmtController = TextEditingController(
      text: e != null ? _fmtNum(bill) : '',
    );
    _disPctController = TextEditingController(
      text: e != null ? _fmtNum(e.discountPct) : '5',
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
    _tdsAmtController = TextEditingController(
      text: e != null && tdsAmt > 0 ? _fmtNum(tdsAmt) : '',
    );
    _finalNetAmtController = TextEditingController(
      text: e != null ? _fmtNum(finalNet) : '',
    );
    _notesController = TextEditingController(text: e?.notes ?? '');
    _aavelBankFocusNode = FocusNode();
    _partyFocusNode = FocusNode();
    _gstBillFocusNode = FocusNode();
    _gaiBankFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _aavelBankFocusNode.dispose();
    _partyFocusNode.dispose();
    _gstBillFocusNode.dispose();
    _gaiBankFocusNode.dispose();
    _challanSearchCtrl.dispose();
    _aavelChqNoController.dispose();
    _aavelBankController.dispose();
    _aavelChqAmtController.dispose();
    _partyController.dispose();
    _gstBillNoController.dispose();
    _billAmtController.dispose();
    _disPctController.dispose();
    _disFivePctController.dispose();
    _disNetAmtController.dispose();
    _gaiChqNoController.dispose();
    _gaiBankController.dispose();
    _gstFivePctController.dispose();
    _gstTotalAmtController.dispose();
    _tdsAmtController.dispose();
    _finalNetAmtController.dispose();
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

  void _syncTdsAndFinal(double disNet, double gstTotal, {bool clearIfZero = false}) {
    final tdsAmt = _tdsApplied ? (disNet * 0.01) : 0.0;
    final finalNet = (gstTotal - tdsAmt).clamp(0.0, double.infinity);
    _tdsAmtController.text =
        (clearIfZero && disNet == 0) || !_tdsApplied ? '' : _fmtNum(tdsAmt);
    _finalNetAmtController.text =
        (clearIfZero && gstTotal == 0) ? '' : _fmtNum(finalNet);
  }

  void _recalculateFromBill() {
    if (_isUpdatingMath) return;
    _isUpdatingMath = true;
    final bill = _parseNum(_billAmtController.text);
    final disPct = _parseNum(_disPctController.text).clamp(0.0, 100.0);
    final disAmt = bill * (disPct / 100.0);
    final disNet = (bill - disAmt).clamp(0.0, double.infinity);
    final gst5 = disNet * 0.05;
    final gstTotal = disNet + gst5;
    _disFivePctController.text = bill == 0 ? '' : _fmtNum(disAmt);
    _disNetAmtController.text = bill == 0 ? '' : _fmtNum(disNet);
    _gstFivePctController.text = bill == 0 ? '' : _fmtNum(gst5);
    _gstTotalAmtController.text = bill == 0 ? '' : _fmtNum(gstTotal);
    _syncTdsAndFinal(disNet, gstTotal, clearIfZero: bill == 0);
    _isUpdatingMath = false;
    _checkDuplicateMatch();
  }

  void _recalculateFromDisFivePct() {
    if (_isUpdatingMath) return;
    _isUpdatingMath = true;
    final bill = _parseNum(_billAmtController.text);
    final disAmt = _parseNum(_disFivePctController.text);
    final disNet = (bill - disAmt).clamp(0.0, double.infinity);
    final gst5 = disNet * 0.05;
    final gstTotal = disNet + gst5;
    if (bill > 0) {
      _disPctController.text = _fmtNum((disAmt / bill) * 100.0);
    }
    _disNetAmtController.text = _fmtNum(disNet);
    _gstFivePctController.text = _fmtNum(gst5);
    _gstTotalAmtController.text = _fmtNum(gstTotal);
    _syncTdsAndFinal(disNet, gstTotal);
    _isUpdatingMath = false;
  }

  void _recalculateFromGstFivePct() {
    if (_isUpdatingMath) return;
    _isUpdatingMath = true;
    final disNet = _parseNum(_disNetAmtController.text);
    final gst5 = _parseNum(_gstFivePctController.text);
    final gstTotal = disNet + gst5;
    _gstTotalAmtController.text = _fmtNum(gstTotal);
    _syncTdsAndFinal(disNet, gstTotal);
    _isUpdatingMath = false;
  }

  void _recalculateFromGstTotal() {
    if (_isUpdatingMath) return;
    _isUpdatingMath = true;
    final disNet = _parseNum(_disNetAmtController.text);
    final gstTotal = _parseNum(_gstTotalAmtController.text);
    _syncTdsAndFinal(disNet, gstTotal);
    _isUpdatingMath = false;
  }

  void _recalculateFromTds() {
    if (_isUpdatingMath) return;
    _isUpdatingMath = true;
    final gstTotal = _parseNum(_gstTotalAmtController.text);
    final tdsAmt = _parseNum(_tdsAmtController.text);
    final finalNet = (gstTotal - tdsAmt).clamp(0.0, double.infinity);
    _finalNetAmtController.text = _fmtNum(finalNet);
    _isUpdatingMath = false;
  }

  void _toggleTds(bool applied) {
    setState(() => _tdsApplied = applied);
    _isUpdatingMath = true;
    final disNet = _parseNum(_disNetAmtController.text);
    final gstTotal = _parseNum(_gstTotalAmtController.text);
    _syncTdsAndFinal(disNet, gstTotal, clearIfZero: gstTotal == 0);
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

  List<ChallanEntry> _partyFilteredGstChallans(
    ChallanProvider provider, {
    String billQuery = '',
  }) {
    final partyQ = _partyController.text.trim().toLowerCase();
    final billQ = billQuery.trim().toLowerCase();
    final allGst = provider.challans
        .where((c) => c.gstBillNo.trim().isNotEmpty)
        .toList();

    if (partyQ.isEmpty) {
      return const [];
    }

    final exactMatches = allGst.where((c) {
      final pMatch = c.partyName.trim().toLowerCase() == partyQ;
      final bMatch =
          billQ.isEmpty || c.gstBillNo.toLowerCase().contains(billQ);
      return pMatch && bMatch;
    }).toList();

    if (exactMatches.isNotEmpty) return exactMatches;

    return allGst.where((c) {
      final pMatch = c.partyName.trim().toLowerCase().contains(partyQ);
      final bMatch =
          billQ.isEmpty || c.gstBillNo.toLowerCase().contains(billQ);
      return pMatch && bMatch;
    }).toList();
  }

  void _onPickChallanBill(ChallanEntry challan, List<FirmAccount> firms) {
    _gstBillNoController.text = challan.gstBillNo;
    if (_partyController.text.trim().isEmpty) {
      _partyController.text = challan.partyName;
    }
    for (final f in firms) {
      if (challan.gstBillNo.toUpperCase().startsWith(f.name.toUpperCase())) {
        _selectFirm(f);
        break;
      }
    }
    if (challan.finalAmount > 0) {
      _billAmtController.text = _fmtNum(challan.finalAmount);
      _recalculateFromBill();
    }
  }

  List<ChallanEntry> _partyAllChallans(
    ChallanProvider provider, {
    String query = '',
  }) {
    final partyQ = _partyController.text.trim().toLowerCase();
    if (partyQ.isEmpty) return const [];
    final q = query.trim().toLowerCase();

    final exact = provider.challans
        .where((c) => c.partyName.trim().toLowerCase() == partyQ)
        .toList();
    final base = exact.isNotEmpty
        ? exact
        : provider.challans
            .where((c) => c.partyName.trim().toLowerCase().contains(partyQ))
            .toList();

    final filtered = q.isEmpty
        ? base
        : base.where((c) {
            return c.challanNo.toLowerCase().contains(q) ||
                c.gstBillNo.toLowerCase().contains(q) ||
                c.designNo.toLowerCase().contains(q) ||
                c.notes.toLowerCase().contains(q) ||
                Formatters.shortDate(c.date).toLowerCase().contains(q) ||
                c.finalAmount.toString().contains(q);
          }).toList();

    filtered.sort((a, b) => b.date.compareTo(a.date));
    return filtered;
  }

  void _toggleLinkedChallan(
    ChallanEntry ch,
    List<ChallanEntry> allPartyChallans,
    List<FirmAccount> firms,
  ) {
    setState(() {
      if (_selectedChallanIds.contains(ch.id)) {
        _selectedChallanIds.remove(ch.id);
      } else {
        _selectedChallanIds.add(ch.id);
      }
      final selected = allPartyChallans
          .where((c) => _selectedChallanIds.contains(c.id))
          .toList();
      if (selected.isNotEmpty) {
        final totalAmt = selected.fold<double>(0.0, (s, c) => s + c.finalAmount);
        _billAmtController.text = _fmtNum(totalAmt);
        _recalculateFromBill();

        final gstList = selected
            .map((c) => c.gstBillNo.trim())
            .where((g) => g.isNotEmpty)
            .toSet()
            .toList();
        if (gstList.isNotEmpty) {
          _gstBillNoController.text = gstList.join(', ');
          for (final f in firms) {
            if (gstList.first.toUpperCase().startsWith(f.name.toUpperCase())) {
              _selectFirm(f);
              break;
            }
          }
        }
      }
    });
  }

  bool _isOnlyFirmPrefixOrEmpty(String gstRaw, List<FirmAccount> firms) {
    final g = gstRaw.trim().toUpperCase();
    if (g.isEmpty) return true;
    for (final f in firms) {
      final fn = f.name.trim().toUpperCase();
      if (g == fn || g == '$fn-') return true;
    }
    return false;
  }

  void _selectFirm(FirmAccount firm) {
    setState(() {
      _firmName = firm.name;
      if (firm.defaultBankName.isNotEmpty &&
          _gaiBankController.text.trim().isEmpty) {
        _gaiBankController.text = firm.defaultBankName;
      }
    });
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
    final tdsAmt = _tdsApplied ? _parseNum(_tdsAmtController.text) : 0.0;
    final finalNet = _finalNetAmtController.text.trim().isNotEmpty
        ? _parseNum(_finalNetAmtController.text)
        : (gstTotal - tdsAmt).clamp(0.0, double.infinity);
    final disPct = _disPctController.text.trim().isNotEmpty
        ? _parseNum(_disPctController.text).clamp(0.0, 100.0)
        : (billAmt > 0 ? (dis5 / billAmt) * 100.0 : 5.0);

    final provider = context.read<ChallanProvider>();
    final firms = provider.firms;
    final effectiveFirm = _firmName.isNotEmpty
        ? _firmName
        : (firms.isNotEmpty ? firms.first.name : 'OM');
    final isEdit = widget.entryToEdit != null;
    final isCash = _paymentMode == 'cash';

    final allPartyChallans = _partyAllChallans(provider);
    final linkedChallans = allPartyChallans
        .where((c) => _selectedChallanIds.contains(c.id))
        .toList();
    var finalGstBillNo = _gstBillNoController.text.trim();
    if (finalGstBillNo.isNotEmpty &&
        effectiveFirm.isNotEmpty &&
        RegExp(r'^\d+$').hasMatch(finalGstBillNo)) {
      finalGstBillNo = '$effectiveFirm-$finalGstBillNo';
    }

    final entry = PaymentReceiveEntry(
      id: widget.entryToEdit?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      paymentMode: _paymentMode,
      aavelDate: _aavelDate,
      aavelChqNo: isCash ? '' : _aavelChqNoController.text.trim(),
      aavelBankName: isCash ? '' : _aavelBankController.text.trim(),
      aavelChqAmount: isCash ? 0.0 : _parseNum(_aavelChqAmtController.text),
      partyName: _partyController.text.trim(),
      gstBillNo: finalGstBillNo,
      billAmount: billAmt,
      discountPct: disPct,
      discountAmount: dis5,
      gaiDate: _gaiDate,
      gaiChqNo: isCash ? '' : _gaiChqNoController.text.trim(),
      gaiBankName: isCash ? '' : _gaiBankController.text.trim(),
      gstFivePctAmount: gst5,
      gstTotalAmount: gstTotal,
      tdsApplied: _tdsApplied,
      tdsAmount: tdsAmt,
      finalNetAmount: finalNet,
      firmName: effectiveFirm,
      notes: _notesController.text.trim(),
      linkedChallanIds: linkedChallans.map((c) => c.id).toList(),
      linkedChallanNos: linkedChallans.map((c) => c.challanNo).toList(),
      createdAt: widget.entryToEdit?.createdAt ?? DateTime.now(),
    );

    if (isEdit) {
      await provider.updatePaymentReceiveEntry(entry);
    } else {
      await provider.addPaymentReceiveEntry(entry);
    }

    // Two-way GST Bill No. sync: if linked Challans had empty or Firm-only GST Bill No., update them!
    if (finalGstBillNo.isNotEmpty && linkedChallans.isNotEmpty) {
      for (final ch in linkedChallans) {
        if (_isOnlyFirmPrefixOrEmpty(ch.gstBillNo, firms)) {
          await provider.updateChallan(ch.copyWith(gstBillNo: finalGstBillNo));
        }
      }
    }

    if (!mounted) return;
    AppSnackBar.show(
      context,
      message: isEdit ? 'Payment Receive updated' : 'Payment Receive added',
    );

    if (addNext && !isEdit) {
      _aavelChqNoController.clear();
      _aavelBankController.clear();
      _aavelChqAmtController.clear();
      _partyController.clear();
      _gstBillNoController.clear();
      _billAmtController.clear();
      _disPctController.text = '5';
      _disFivePctController.clear();
      _disNetAmtController.clear();
      _gaiChqNoController.clear();
      _gaiBankController.clear();
      _gstFivePctController.clear();
      _gstTotalAmtController.clear();
      _tdsAmtController.clear();
      _finalNetAmtController.clear();
      _notesController.clear();
      _challanSearchCtrl.clear();
      setState(() {
        _selectedChallanIds.clear();
        _showChallanLinker = false;
        _tdsApplied = false;
        _gaiDate = null;
        _duplicateMatches = const [];
      });
      return;
    }

    Navigator.of(context).pop(true);
  }

  Widget _shortcutChip(String keys, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  InputDecoration _deco(String label, {String? hint, Widget? suffixIcon}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  Widget _buildBankPicker({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required List<BankAccount> banks,
  }) {
    final bankLabels = banks
        .map((b) => b.displayLabel.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();

    return RawAutocomplete<String>(
      textEditingController: controller,
      focusNode: focusNode,
      optionsBuilder: (value) {
        final q = value.text.trim().toLowerCase();
        if (q.isEmpty) return bankLabels;
        return bankLabels.where((n) => n.toLowerCase().contains(q));
      },
      fieldViewBuilder: (ctx, ctrl, fNode, onFieldSubmitted) {
        return TextFormField(
          controller: ctrl,
          focusNode: fNode,
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) => onFieldSubmitted(),
          style: const TextStyle(fontSize: 13),
          decoration: _deco(
            label,
            hint: bankLabels.isEmpty ? 'Type or add in Banks' : 'Pick or type bank',
            suffixIcon: bankLabels.isEmpty
                ? null
                : PopupMenuButton<String>(
                    tooltip: 'Pick Bank',
                    icon: const Icon(Icons.arrow_drop_down, size: 20),
                    onSelected: (val) {
                      ctrl.text = val;
                    },
                    itemBuilder: (_) => bankLabels
                        .map((b) => PopupMenuItem(value: b, child: Text(b)))
                        .toList(),
                  ),
          ),
        );
      },
      optionsViewBuilder: (ctx, onSelected, options) {
        final highlightedIndex = AutocompleteHighlightedOption.of(ctx);
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280, maxHeight: 220),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int i = 0; i < options.length; i++)
                      Builder(
                        builder: (_) {
                          final opt = options.elementAt(i);
                          final isHighlighted = i == highlightedIndex;
                          return HighlightedScrollOption(
                            isHighlighted: isHighlighted,
                            child: ListTile(
                              dense: true,
                              tileColor: isHighlighted
                                  ? AppColors.primary.withValues(alpha: 0.16)
                                  : null,
                              leading: const Icon(Icons.account_balance_outlined, size: 16),
                              title: Text(opt, style: const TextStyle(fontSize: 12.5)),
                              onTap: () => onSelected(opt),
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
    );
  }

  @override
  Widget build(BuildContext context) {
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
                                      setState(() => _aavelDate = d);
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
                                    setState(() {
                                      _partyController.text = p.name;
                                    });
                                  },
                                  fieldViewBuilder: (ctx, ctrl, focus, onSub) {
                                    return TextFormField(
                                      controller: ctrl,
                                      focusNode: focus,
                                      textInputAction: TextInputAction.next,
                                      onChanged: (_) => setState(() {}),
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
                                      setState(() => _firmName = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          // MULTI-CHALLAN FINDER & LINKER (FOR 1 CHEQUE = 1, 2, 3+ CHALLANS)
                          Builder(
                            builder: (_) {
                              final allPartyCh = _partyAllChallans(provider);
                              if (_partyController.text.trim().isEmpty) {
                                return const SizedBox.shrink();
                              }
                              final filteredCh = _partyAllChallans(
                                provider,
                                query: _challanSearchCtrl.text,
                              );
                              final linked = allPartyCh
                                  .where((c) => _selectedChallanIds.contains(c.id))
                                  .toList();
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
                                          _showChallanLinker
                                              ? Icons.expand_less
                                              : Icons.link_rounded,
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
                                        onPressed: () => setState(
                                          () => _showChallanLinker = !_showChallanLinker,
                                        ),
                                      ),
                                      for (final c in linked)
                                        InputChip(
                                          label: Text(
                                            '#${c.challanNo} (${Formatters.currency(c.finalAmount)})',
                                            style: const TextStyle(fontSize: 11),
                                          ),
                                          onDeleted: () => _toggleLinkedChallan(
                                            c,
                                            allPartyCh,
                                            firms,
                                          ),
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
                                            onChanged: (_) => setState(() {}),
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
                                                      onChanged: (_) => _toggleLinkedChallan(
                                                        c,
                                                        allPartyCh,
                                                        firms,
                                                      ),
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
                                  onChanged: (_) => _recalculateFromBill(),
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
                          // MULTI-CHALLAN FINDER & LINKER (FOR 1 CHEQUE = 1, 2, 3+ CHALLANS)
                          Builder(
                            builder: (_) {
                              final allPartyCh = _partyAllChallans(provider);
                              if (_partyController.text.trim().isEmpty) {
                                return const SizedBox.shrink();
                              }
                              final filteredCh = _partyAllChallans(
                                provider,
                                query: _challanSearchCtrl.text,
                              );
                              final linked = allPartyCh
                                  .where((c) => _selectedChallanIds.contains(c.id))
                                  .toList();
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
                                          _showChallanLinker
                                              ? Icons.expand_less
                                              : Icons.link_rounded,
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
                                        onPressed: () => setState(
                                          () => _showChallanLinker = !_showChallanLinker,
                                        ),
                                      ),
                                      for (final c in linked)
                                        InputChip(
                                          label: Text(
                                            '#${c.challanNo} (${Formatters.currency(c.finalAmount)})',
                                            style: const TextStyle(fontSize: 11),
                                          ),
                                          onDeleted: () => _toggleLinkedChallan(
                                            c,
                                            allPartyCh,
                                            firms,
                                          ),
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
                                            onChanged: (_) => setState(() {}),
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
                                                      onChanged: (_) => _toggleLinkedChallan(
                                                        c,
                                                        allPartyCh,
                                                        firms,
                                                      ),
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
                            },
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
                                  onDateChanged: (d) => setState(() => _gaiDate = d),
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
                          // MULTI-CHALLAN FINDER & LINKER (FOR 1 CHEQUE = 1, 2, 3+ CHALLANS)
                          Builder(
                            builder: (_) {
                              final allPartyCh = _partyAllChallans(provider);
                              if (_partyController.text.trim().isEmpty) {
                                return const SizedBox.shrink();
                              }
                              final filteredCh = _partyAllChallans(
                                provider,
                                query: _challanSearchCtrl.text,
                              );
                              final linked = allPartyCh
                                  .where((c) => _selectedChallanIds.contains(c.id))
                                  .toList();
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
                                          _showChallanLinker
                                              ? Icons.expand_less
                                              : Icons.link_rounded,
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
                                        onPressed: () => setState(
                                          () => _showChallanLinker = !_showChallanLinker,
                                        ),
                                      ),
                                      for (final c in linked)
                                        InputChip(
                                          label: Text(
                                            '#${c.challanNo} (${Formatters.currency(c.finalAmount)})',
                                            style: const TextStyle(fontSize: 11),
                                          ),
                                          onDeleted: () => _toggleLinkedChallan(
                                            c,
                                            allPartyCh,
                                            firms,
                                          ),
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
                                            onChanged: (_) => setState(() {}),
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
                                                      onChanged: (_) => _toggleLinkedChallan(
                                                        c,
                                                        allPartyCh,
                                                        firms,
                                                      ),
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
                            },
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
