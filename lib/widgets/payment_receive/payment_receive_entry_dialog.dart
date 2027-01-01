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

part 'payment_receive_challan_linker_part.dart';
part 'payment_receive_form_part.dart';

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
  bool _markLinkedChallansPaid = true;
  final Set<String> _selectedChallanIds = {};
  final Map<String, TextEditingController> _challanGstControllers = {};
  final Map<String, TextEditingController> _challanDisPctControllers = {};

  void _refresh(VoidCallback fn) => setState(fn);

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
      for (final entry in e.linkedChallanDiscounts.entries) {
        _challanDisPctControllers[entry.key] = TextEditingController(
          text: _fmtNum(entry.value),
        );
      }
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
    for (final ctrl in _challanGstControllers.values) {
      ctrl.dispose();
    }
    _challanGstControllers.clear();
    for (final ctrl in _challanDisPctControllers.values) {
      ctrl.dispose();
    }
    _challanDisPctControllers.clear();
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
    if (_selectedChallanIds.isNotEmpty) {
      final provider = context.read<ChallanProvider>();
      final linked = _partyAllChallans(provider)
          .where((c) => _selectedChallanIds.contains(c.id))
          .toList();
      if (linked.isNotEmpty) {
        _recalculateFromLinkedChallans(linked);
        return;
      }
    }
    _isUpdatingMath = true;
    final disNet = _parseNum(_disNetAmtController.text);
    final gstTotal = _parseNum(_gstTotalAmtController.text);
    _syncTdsAndFinal(disNet, gstTotal, clearIfZero: gstTotal == 0);
    _isUpdatingMath = false;
  }

  void _recalculateFromLinkedChallans(List<ChallanEntry> linked) {
    if (linked.isEmpty) {
      _recalculateFromBill();
      return;
    }
    if (_isUpdatingMath) return;
    _isUpdatingMath = true;

    double totalBill = 0.0;
    double totalDisAmt = 0.0;
    double totalAfterDis = 0.0;
    double totalGst5 = 0.0;
    double totalWithGst = 0.0;
    double totalTds = 0.0;
    double totalFinal = 0.0;

    for (final c in linked) {
      final cBill = c.finalAmount;
      final pctText = _challanDisPctControllers[c.id]?.text ??
          (_disPctController.text.trim().isNotEmpty
              ? _disPctController.text.trim()
              : '5');
      final cDisPct = _parseNum(pctText).clamp(0.0, 100.0);
      final cDisAmt = cBill * (cDisPct / 100.0);
      final cAfterDis = (cBill - cDisAmt).clamp(0.0, double.infinity);
      final cGst5 = cAfterDis * 0.05;
      final cWithGst = cAfterDis + cGst5;
      final cTds = _tdsApplied ? (cAfterDis * 0.01) : 0.0;
      final cFinal = (cWithGst - cTds).clamp(0.0, double.infinity);

      totalBill += cBill;
      totalDisAmt += cDisAmt;
      totalAfterDis += cAfterDis;
      totalGst5 += cGst5;
      totalWithGst += cWithGst;
      totalTds += cTds;
      totalFinal += cFinal;
    }

    _billAmtController.text = _fmtNum(totalBill);
    _disPctController.text =
        totalBill > 0 ? _fmtNum((totalDisAmt / totalBill) * 100.0) : '0';
    _disFivePctController.text = totalBill == 0 ? '' : _fmtNum(totalDisAmt);
    _disNetAmtController.text = totalBill == 0 ? '' : _fmtNum(totalAfterDis);
    _gstFivePctController.text = totalBill == 0 ? '' : _fmtNum(totalGst5);
    _gstTotalAmtController.text = totalBill == 0 ? '' : _fmtNum(totalWithGst);
    _tdsAmtController.text = !_tdsApplied || totalAfterDis == 0
        ? ''
        : _fmtNum(totalTds);
    _finalNetAmtController.text = totalWithGst == 0 ? '' : _fmtNum(totalFinal);

    _isUpdatingMath = false;
    _checkDuplicateMatch();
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
        _challanGstControllers.putIfAbsent(
          ch.id,
          () => TextEditingController(text: ch.gstBillNo),
        );
        _challanDisPctControllers.putIfAbsent(
          ch.id,
          () => TextEditingController(
            text: _disPctController.text.trim().isNotEmpty
                ? _disPctController.text.trim()
                : '5',
          ),
        );
      }
      final selected = allPartyChallans
          .where((c) => _selectedChallanIds.contains(c.id))
          .toList();
      if (selected.isNotEmpty) {
        _recalculateFromLinkedChallans(selected);

        final gstList = selected
            .map((c) =>
                _challanGstControllers[c.id]?.text.trim() ??
                c.gstBillNo.trim())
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
    final partyNameClean = _partyController.text.trim();
    if (partyNameClean.isNotEmpty &&
        !provider.parties.any(
          (p) => p.name.trim().toLowerCase() == partyNameClean.toLowerCase(),
        )) {
      await provider.addParty(name: partyNameClean);
    }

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
      linkedChallanDiscounts: {
        for (final c in linkedChallans)
          c.id: _parseNum(
            _challanDisPctControllers[c.id]?.text ??
                (_disPctController.text.trim().isNotEmpty
                    ? _disPctController.text.trim()
                    : '5'),
          ).clamp(0.0, 100.0),
      },
      createdAt: widget.entryToEdit?.createdAt ?? DateTime.now(),
    );

    if (isEdit) {
      await provider.updatePaymentReceiveEntry(entry);
    } else {
      await provider.addPaymentReceiveEntry(entry);
    }

    // Two-way GST Bill No. sync + optional Paid/Cleared status update on linked Challans
    await _syncLinkedChallansOnSave(
      provider: provider,
      linkedChallans: linkedChallans,
      firms: firms,
      finalGstBillNo: finalGstBillNo,
      isCash: isCash,
    );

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
        for (final ctrl in _challanGstControllers.values) {
          ctrl.dispose();
        }
        _challanGstControllers.clear();
        for (final ctrl in _challanDisPctControllers.values) {
          ctrl.dispose();
        }
        _challanDisPctControllers.clear();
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
  Widget build(BuildContext context) => _buildDialogBody(context);
}
