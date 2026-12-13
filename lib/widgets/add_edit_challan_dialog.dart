import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/challan_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'add_edit_party_dialog.dart';
import 'password_confirmation_dialog.dart';

enum CashPaymentMode {
  fullyPaid('Fully Paid'),
  partiallyPaid('Partially Paid'),
  unpaid('Unpaid / Due');

  final String label;
  const CashPaymentMode(this.label);
}

class AddEditChallanDialog extends StatefulWidget {
  final ChallanEntry? entryToEdit;
  final Party? initialParty;

  const AddEditChallanDialog({super.key, this.entryToEdit, this.initialParty});

  @override
  State<AddEditChallanDialog> createState() => _AddEditChallanDialogState();
}

class _AddEditChallanDialogState extends State<AddEditChallanDialog> {
  final _formKey = GlobalKey<FormState>();

  late DateTime _selectedDate;
  final _challanNoController = TextEditingController();
  final _designNoController = TextEditingController();
  final _partySearchController = TextEditingController();
  final _challanAmountController = TextEditingController();
  final _discountController = TextEditingController();
  final _finalAmountController = TextEditingController();
  final _paidAmountController = TextEditingController();
  final _gstBillNoController = TextEditingController();
  final _gstAmountController = TextEditingController(text: '0');
  final _gstPercentageController = TextEditingController(text: '5');
  final _notesController = TextEditingController();
  final _saveButtonFocusNode = FocusNode();
  final _challanNoFocusNode = FocusNode();
  final ValueNotifier<int> _calcVersion = ValueNotifier<int>(0);

  TextEditingController? _partyTextEditingController;
  TextEditingController? _gstBillTextController;
  FocusNode? _partyAutocompleteFocusNode;
  FocusNode? _gstAutocompleteFocusNode;
  VoidCallback? _partyOnEditingComplete;
  VoidCallback? _gstOnEditingComplete;
  String? _selectedGstPrefix;
  bool _hasGst = false;
  double? _manualPreGstFinalAmt;
  String? _lastSyncedFinalAmount;
  Party? _selectedParty;
  PaymentOption _paymentOption = PaymentOption.cash;
  CashPaymentMode _cashPaymentMode = CashPaymentMode.unpaid;
  DateTime? _paymentDueDate;

  String? get _activePrefix {
    final current = _gstBillNoController.text.trim().toUpperCase();
    for (final p in ['JK', 'OMC', 'MK', 'KK']) {
      if (current.startsWith(p)) return p;
    }
    return _selectedGstPrefix;
  }

  void _selectPrefix(String prefix) {
    _selectedGstPrefix = prefix;
    final current = _gstBillNoController.text.trim().toUpperCase();
    String rest = current;
    for (final p in ['JK', 'OMC', 'MK', 'KK']) {
      if (current.startsWith(p)) {
        rest = current.substring(p.length).replaceFirst(RegExp(r'^[-\s/]+'), '');
        break;
      }
    }
    final newText = rest.isEmpty ? '$prefix-' : '$prefix-$rest';
    setState(() {
      _gstBillNoController.text = newText;
      if (_gstBillTextController != null) {
        _gstBillTextController!.text = newText;
      }
    });
  }

  // Cheque fields
  late DateTime _chequeDate;
  final _chequeNoController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _chequeAmountController = TextEditingController();
  ChequeStatus _chequeStatus = ChequeStatus.pending;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _chequeDate = DateTime.now();

    if (widget.entryToEdit != null) {
      final e = widget.entryToEdit!;
      _selectedDate = e.date;
      _paymentDueDate = e.paymentDueDate;
      _challanNoController.text = e.challanNo;
      _designNoController.text = e.designNo;
      _partySearchController.text = e.partyName;
      final allParties = context.read<ChallanProvider>().parties;
      _selectedParty = allParties.cast<Party?>().firstWhere(
        (p) => p?.name.trim().toLowerCase() == e.partyName.trim().toLowerCase(),
        orElse: () => Party(id: 'existing_${e.partyName}', name: e.partyName, createdAt: e.date),
      );
      if (e.challanAmount > 0) {
        _challanAmountController.text = e.challanAmount % 1 == 0
            ? e.challanAmount.toStringAsFixed(0)
            : e.challanAmount.toStringAsFixed(2);
      }
      final rawPct = e.discountPercent > 0
          ? e.discountPercent
          : (e.discountAmount > 0 && e.challanAmount > 0
              ? (e.discountAmount / e.challanAmount) * 100.0
              : 0.0);
      final pct = (rawPct - rawPct.round()).abs() < 0.02
          ? rawPct.round().toDouble()
          : rawPct;
      if (pct > 0) {
        _discountController.text = pct % 1 == 0
            ? pct.toStringAsFixed(0)
            : pct.toStringAsFixed(2);
      }
      if (e.finalAmount > 0) {
        _finalAmountController.text = e.finalAmount % 1 == 0
            ? e.finalAmount.toStringAsFixed(0)
            : e.finalAmount.toStringAsFixed(2);
      }
      _gstBillNoController.text = e.gstBillNo;
      for (final p in ['JK', 'OMC', 'MK', 'KK']) {
        if (e.gstBillNo.toUpperCase().startsWith(p)) {
          _selectedGstPrefix = p;
          break;
        }
      }
      _gstAmountController.text = e.gstAmount > 0 ? _formatCleanAmount(e.gstAmount) : '0';
      _hasGst = e.gstAmount > 0 || e.gstBillNo.isNotEmpty;
      if (_hasGst) {
        final netAfterDisc = (e.challanAmount - e.discountAmount).clamp(0.0, double.infinity);
        final finalIncludesGst = e.gstAmount > 0 &&
            e.finalAmount > e.gstAmount &&
            (e.challanAmount <= 0 || e.finalAmount > netAfterDisc + 0.5);
        final preGstBase = finalIncludesGst
            ? (e.finalAmount - e.gstAmount).clamp(0.0, double.infinity)
            : (e.finalAmount > 0 ? e.finalAmount : e.challanAmount);
        if (e.challanAmount <= 0 && e.finalAmount > 0) {
          _manualPreGstFinalAmt = preGstBase;
        }
        if (preGstBase > 0 && e.gstAmount > 0) {
          final pct = (e.gstAmount / preGstBase) * 100;
          final snapped = (pct - pct.round()).abs() < 0.05 ? pct.round().toDouble() : pct;
          _gstPercentageController.text = snapped % 1 == 0
              ? snapped.toStringAsFixed(0)
              : snapped.toStringAsFixed(1);
        }
      }
      _notesController.text = e.notes;
      _paymentOption = e.paymentOption;
      if (e.paymentOption == PaymentOption.cash) {
        if (e.isPartiallyPaid) {
          _cashPaymentMode = CashPaymentMode.partiallyPaid;
          _paidAmountController.text = _formatCleanAmount(e.paidAmount);
        } else if (e.isCashPaid || e.paidAmount >= e.finalAmount) {
          _cashPaymentMode = CashPaymentMode.fullyPaid;
          _paidAmountController.text = _formatCleanAmount(e.finalAmount);
        } else {
          _cashPaymentMode = CashPaymentMode.unpaid;
          _paidAmountController.text = '0';
        }
      }

      if (e.chequeDetails != null) {
        final c = e.chequeDetails!;
        _chequeDate = c.chequeDate;
        _chequeNoController.text = c.chequeNo;
        _bankNameController.text = c.bankName;
        _chequeAmountController.text = _formatCleanAmount(c.chequeAmount);
        _lastSyncedFinalAmount = _chequeAmountController.text;
        _chequeStatus = c.status;
      }
    } else if (widget.initialParty != null) {
      _selectedParty = widget.initialParty;
      _partySearchController.text = widget.initialParty!.name;
      if (widget.initialParty!.defaultDiscountPercent > 0) {
        final pct = widget.initialParty!.defaultDiscountPercent;
        _discountController.text = pct % 1 == 0
            ? pct.toStringAsFixed(0)
            : pct.toStringAsFixed(2);
      }
    }
  }

  @override
  void dispose() {
    _challanNoController.dispose();
    _designNoController.dispose();
    _partySearchController.dispose();
    _challanAmountController.dispose();
    _discountController.dispose();
    _finalAmountController.dispose();
    _paidAmountController.dispose();
    _gstBillNoController.dispose();
    _gstAmountController.dispose();
    _gstPercentageController.dispose();
    _notesController.dispose();
    _chequeNoController.dispose();
    _bankNameController.dispose();
    _chequeAmountController.dispose();
    _customDaysController.dispose();
    _saveButtonFocusNode.dispose();
    _challanNoFocusNode.dispose();
    _calcVersion.dispose();
    super.dispose();
  }

  String _formatCleanAmount(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  /// Rounds positive amounts to nearest whole rupee:
  /// < 0.50 -> floor (e.g. 102.04 -> 102, 5.49 -> 5)
  /// >= 0.50 -> ceil / +1 (e.g. 102.50 -> 103, 35.6 -> 36, 38.99 -> 39)
  double _roundHalfUp(double value) {
    if (value <= 0) return 0.0;
    final floored = value.floorToDouble();
    final frac = value - floored;
    return frac >= 0.5 - 1e-9 ? floored + 1.0 : floored;
  }

  double _computePreGstBaseAmount() {
    final challanAmt = double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    if (challanAmt > 0) {
      return _roundHalfUp((challanAmt - _computeDiscountAmount(challanAmt)).clamp(0.0, double.infinity));
    }
    if (_manualPreGstFinalAmt != null) {
      return _roundHalfUp(_manualPreGstFinalAmt!);
    }
    return _roundHalfUp(double.tryParse(_finalAmountController.text.trim()) ?? 0.0);
  }

  void _syncPaymentFieldsWithFinalAmount(String val) {
    if (val.isNotEmpty &&
        (_chequeAmountController.text.isEmpty ||
            _chequeAmountController.text == _lastSyncedFinalAmount)) {
      _chequeAmountController.text = val;
      _lastSyncedFinalAmount = val;
    }
    if (_cashPaymentMode == CashPaymentMode.fullyPaid) {
      _paidAmountController.text = val;
    }
  }

  String _calcHintText() {
    final baseAmt = _computePreGstBaseAmount();
    final pct = double.tryParse(_gstPercentageController.text.trim()) ?? 5.0;
    if (baseAmt > 0) {
      return 'Auto: ₹${baseAmt.toStringAsFixed(0)} × $pct% (added to Final)';
    }
    return 'Optional: Manual or auto';
  }

  void _recalculateGst({bool updateFinalAmount = true}) {
    final challanAmt = double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    if (!_hasGst) {
      _gstAmountController.text = '0';
      if (updateFinalAmount) {
        if (challanAmt > 0) {
          final netAmt = _roundHalfUp((challanAmt - _computeDiscountAmount(challanAmt)).clamp(0.0, double.infinity));
          _finalAmountController.text = netAmt > 0 ? _formatCleanAmount(netAmt) : '';
        } else if (_manualPreGstFinalAmt != null) {
          final roundedManual = _roundHalfUp(_manualPreGstFinalAmt!);
          _finalAmountController.text =
              roundedManual > 0 ? _formatCleanAmount(roundedManual) : '';
        }
        _syncPaymentFieldsWithFinalAmount(_finalAmountController.text);
      }
      _calcVersion.value++;
      return;
    }

    final baseAmt = _computePreGstBaseAmount();
    if (baseAmt <= 0) {
      _calcVersion.value++;
      return;
    }
    final percent = double.tryParse(_gstPercentageController.text.trim()) ?? 5.0;
    final calculatedGst = _roundHalfUp((baseAmt * percent) / 100.0);
    _gstAmountController.text = _formatCleanAmount(calculatedGst);

    if (updateFinalAmount) {
      final totalWithGst = _roundHalfUp(baseAmt + calculatedGst);
      _finalAmountController.text = totalWithGst > 0 ? _formatCleanAmount(totalWithGst) : '';
      _syncPaymentFieldsWithFinalAmount(_finalAmountController.text);
    }
    _calcVersion.value++;
  }

  void _onManualGstAmountChanged(String val) {
    if (!_hasGst) return;
    final challanAmt = double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    final baseAmt = challanAmt > 0
        ? _roundHalfUp((challanAmt - _computeDiscountAmount(challanAmt)).clamp(0.0, double.infinity))
        : _roundHalfUp(_manualPreGstFinalAmt ?? 0.0);
    if (baseAmt > 0) {
      final manualGst = _roundHalfUp((double.tryParse(val.trim()) ?? 0.0).clamp(0.0, double.infinity));
      final totalWithGst = _roundHalfUp(baseAmt + manualGst);
      _finalAmountController.text = totalWithGst > 0 ? _formatCleanAmount(totalWithGst) : '';
      _syncPaymentFieldsWithFinalAmount(_finalAmountController.text);
    }
    _calcVersion.value++;
  }

  void _toggleGst(bool value) {
    setState(() {
      _hasGst = value;
      final challanAmt = double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
      if (_hasGst) {
        if (challanAmt <= 0) {
          _manualPreGstFinalAmt = double.tryParse(_finalAmountController.text.trim()) ?? 0.0;
        } else {
          _manualPreGstFinalAmt = null;
        }
        _recalculateGst(updateFinalAmount: true);
      } else {
        _gstBillNoController.clear();
        _gstBillTextController?.clear();
        _recalculateGst(updateFinalAmount: true);
      }
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickChequeDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _chequeDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() => _chequeDate = picked);
    }
  }

  double _computeDiscountAmount(double challanAmt) {
    if (challanAmt <= 0) return 0.0;
    final pct = (double.tryParse(_discountController.text.trim()) ?? 0.0).clamp(0.0, 100.0);
    if (pct <= 0) return 0.0;
    return _roundHalfUp((challanAmt * pct) / 100.0);
  }

  String _discountHelperText() {
    final challanAmt = double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    final pct = double.tryParse(_discountController.text.trim()) ?? 0.0;
    if (challanAmt > 0 && pct > 0) {
      final discAmt = _computeDiscountAmount(challanAmt);
      final afterDisc = _roundHalfUp((challanAmt - discAmt).clamp(0.0, double.infinity));
      return 'Disc: ${Formatters.currency(discAmt)} • Net: ${Formatters.currency(afterDisc)}';
    }
    return 'Challan - Discount (%) = Net';
  }

  void _applyPartyDefaultDiscount(Party party) {
    if (widget.entryToEdit != null) return;
    if (party.defaultDiscountPercent > 0) {
      final pct = party.defaultDiscountPercent;
      _discountController.text = pct % 1 == 0
          ? pct.toStringAsFixed(0)
          : pct.toStringAsFixed(2);
    } else {
      _discountController.clear();
    }
    _onDiscountChanged(_discountController.text);
  }

  void _handleEnterKey() {
    if (_partyAutocompleteFocusNode?.hasFocus == true && _selectedParty == null) {
      _partyOnEditingComplete?.call();
      if (_selectedParty == null) {
        final q = (_partyTextEditingController?.text ?? _partySearchController.text).trim().toLowerCase();
        if (q.isNotEmpty) {
          final parties = context.read<ChallanProvider>().parties;
          final match = parties.cast<Party?>().firstWhere(
            (p) => p?.name.trim().toLowerCase() == q,
            orElse: () => parties.cast<Party?>().firstWhere(
              (p) => p?.name.trim().toLowerCase().startsWith(q) ?? false,
              orElse: () => parties.cast<Party?>().firstWhere(
                (p) =>
                    (p?.name.trim().toLowerCase().contains(q) ?? false) ||
                    (p?.phone.contains(q) ?? false),
                orElse: () => null,
              ),
            ),
          );
          if (match != null) {
            final casingStyle = context.read<ChallanProvider>().textCasingStyle;
            final formatted = casingStyle.apply(match.name);
            setState(() {
              _selectedParty = match;
              _partySearchController.text = formatted;
              if (_partyTextEditingController != null) {
                _partyTextEditingController!.value = TextEditingValue(
                  text: formatted,
                  selection: TextSelection.collapsed(offset: formatted.length),
                );
              }
            });
            _applyPartyDefaultDiscount(match);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) FocusScope.of(context).nextFocus();
            });
          }
        }
      }
      return;
    }
    if (_gstAutocompleteFocusNode?.hasFocus == true) {
      _gstOnEditingComplete?.call();
      FocusScope.of(context).nextFocus();
      return;
    }
    if (_saveButtonFocusNode.hasFocus) {
      _saveEntry();
    } else {
      FocusScope.of(context).nextFocus();
    }
  }

  void _onChallanAmountChanged(String val) {
    final challanAmt = double.tryParse(val.trim()) ?? 0.0;
    if (challanAmt > 0) {
      _manualPreGstFinalAmt = null;
      if (_hasGst) {
        _recalculateGst(updateFinalAmount: true);
      } else {
        final discountAmt = _computeDiscountAmount(challanAmt);
        final finalAmt = _roundHalfUp((challanAmt - discountAmt).clamp(0.0, double.infinity));
        _finalAmountController.text = finalAmt > 0 ? _formatCleanAmount(finalAmt) : '';
        _syncPaymentFieldsWithFinalAmount(_finalAmountController.text);
        _calcVersion.value++;
      }
    } else {
      _manualPreGstFinalAmt = null;
      _finalAmountController.clear();
      _syncPaymentFieldsWithFinalAmount('');
      if (_hasGst) {
        _gstAmountController.text = '0';
      }
      _calcVersion.value++;
    }
  }

  void _onDiscountChanged(String val) {
    final challanAmt = double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    if (challanAmt > 0) {
      _manualPreGstFinalAmt = null;
      if (_hasGst) {
        _recalculateGst(updateFinalAmount: true);
      } else {
        final discountAmt = _computeDiscountAmount(challanAmt);
        final finalAmt = _roundHalfUp((challanAmt - discountAmt).clamp(0.0, double.infinity));
        _finalAmountController.text = finalAmt > 0 ? _formatCleanAmount(finalAmt) : '';
        _syncPaymentFieldsWithFinalAmount(_finalAmountController.text);
        _calcVersion.value++;
      }
    } else {
      _calcVersion.value++;
    }
  }

  void _onFinalAmountChanged(String val) {
    _syncPaymentFieldsWithFinalAmount(val);
    if (!_hasGst) {
      _manualPreGstFinalAmt = double.tryParse(val.trim());
    }
    _calcVersion.value++;
  }

  Future<void> _openQuickAddParty() async {
    final newParty = await showDialog<Party>(
      context: context,
      builder: (_) => const AddEditPartyDialog(),
    );
    if (!mounted) return;
    if (newParty != null) {
      final casingStyle = context.read<ChallanProvider>().textCasingStyle;
      final formattedName = casingStyle.apply(newParty.name);
      setState(() {
        _selectedParty = newParty;
        _partySearchController.text = formattedName;
        if (_partyTextEditingController != null) {
          _partyTextEditingController!.text = formattedName;
        }
      });
      _applyPartyDefaultDiscount(newParty);
    }
  }

  Future<String?> _promptNewPartyConfirmation(String partyName) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.person_add_alt_1_outlined, color: Colors.orange),
            SizedBox(width: 8),
            Expanded(child: Text('New Party / Business')),
          ],
        ),
        content: Text(
          '"$partyName" is not in your Parties Directory yet.\n\n'
          'Do you want to add this new party and continue saving, or edit its details (Phone, Address, GSTIN, Discount %) first?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop('edit'),
            child: const Text('Edit & Add Party'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop('quick_add'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Add Party & Save'),
          ),
        ],
      ),
    );
  }

  Future<bool> _promptDuplicateChallanConfirmation(ChallanEntry existing) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange),
            SizedBox(width: 8),
            Expanded(child: Text('Duplicate Challan Number')),
          ],
        ),
        content: Text(
          'Challan #${existing.challanNo} already exists for ${existing.partyName} (${Formatters.date(existing.date)}).\n\n'
          'Do you still want to save this entry?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save Anyway'),
          ),
        ],
      ),
    );
    return result == true;
  }

  void _resetForNextEntry() {
    final prevNo = _challanNoController.text.trim();
    final numericNo = int.tryParse(prevNo);
    setState(() {
      if (numericNo != null) {
        _challanNoController.text = '${numericNo + 1}';
      } else {
        _challanNoController.clear();
      }
      _designNoController.clear();
      _selectedParty = null;
      _partySearchController.clear();
      _partyTextEditingController?.clear();
      _challanAmountController.clear();
      _discountController.clear();
      _finalAmountController.clear();
      _paidAmountController.clear();
      _hasGst = false;
      _manualPreGstFinalAmt = null;
      _gstBillNoController.clear();
      _gstBillTextController?.clear();
      _gstAmountController.clear();
      _gstPercentageController.text = '5';
      _notesController.clear();
      _paymentOption = PaymentOption.cash;
      _cashPaymentMode = CashPaymentMode.unpaid;
      _paymentDueDate = null;
      _chequeDate = DateTime.now();
      _chequeNoController.clear();
      _bankNameController.clear();
      _chequeAmountController.clear();
      _chequeStatus = ChequeStatus.pending;
      _customDaysController.clear();
      _calcVersion.value++;
    });
    _formKey.currentState?.reset();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _challanNoFocusNode.requestFocus();
    });
  }

  Future<void> _saveEntry({bool addNext = false}) async {
    if (!_formKey.currentState!.validate()) return;

    final partyName = (_selectedParty != null ? _selectedParty!.name : _partySearchController.text).trim();
    if (partyName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select or enter a Party name'),
          backgroundColor: AppColors.warningText,
        ),
      );
      return;
    }

    final provider = context.read<ChallanProvider>();
    final formattedPartyName = provider.formatCasedText(partyName);

    // Validate party exists in registered parties; if new, prompt to add/edit first.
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
      setState(() {
        _selectedParty = matchingParty;
        _partySearchController.text = cased;
        _partyTextEditingController?.text = cased;
      });
    }
    _selectedParty = matchingParty;

    final challanAmt = double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    final discountPct = (double.tryParse(_discountController.text.trim()) ?? 0.0).clamp(0.0, 100.0);
    final discountAmt = _computeDiscountAmount(challanAmt);
    final finalAmt = double.tryParse(_finalAmountController.text.trim()) ?? 0.0;
    final gstAmt = _hasGst ? (double.tryParse(_gstAmountController.text.trim()) ?? 0.0) : 0.0;
    final formattedGstBillNo = _hasGst ? _gstBillNoController.text.trim().toUpperCase() : '';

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
        // Partially Paid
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
      final proceed = await _promptDuplicateChallanConfirmation(duplicateChallan);
      if (!proceed || !mounted) return;
    }
    final formattedDesignNo = _designNoController.text.trim().toUpperCase();
    final formattedNotes = provider.formatCasedText(_notesController.text.trim());
    final formattedBankName = provider.formatCasedText(_bankNameController.text.trim());

    ChequeDetails? cheque;
    if (_paymentOption == PaymentOption.cheque) {
      final parsedChk = double.tryParse(_chequeAmountController.text.trim()) ?? 0.0;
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
              orElse: () => Party(id: '', name: formattedPartyName, createdAt: DateTime.now()),
            )
            .id;

    const uName = 'OM MAVTAR';
    const uRole = 'MASTER';

    final isEdit = widget.entryToEdit != null;
    if (isEdit) {
      final confirmed = await promptPasswordConfirmation(
        context,
        title: 'Confirm Update Challan',
        message: 'Enter password to confirm updating Challan #$formattedChallanNo for $formattedPartyName.',
        actionLabel: 'Update Entry',
        icon: Icons.edit_note,
        iconColor: AppColors.primary,
      );

      if (!confirmed) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Password verification cancelled. Your form details are preserved.'),
              backgroundColor: AppColors.primaryDark,
              duration: const Duration(seconds: 2),
            ),
          );
        }
        return;
      }
    }

    final dueDateToSave = (_paymentOption == PaymentOption.cash && _cashPaymentMode == CashPaymentMode.fullyPaid)
        ? null
        : (_paymentOption == PaymentOption.cheque && cheque?.status == ChequeStatus.cleared)
            ? null
            : _paymentDueDate;

    if (widget.entryToEdit != null) {
      final updated = widget.entryToEdit!.copyWith(
        date: _selectedDate,
        challanNo: formattedChallanNo,
        partyId: partyId.isNotEmpty ? partyId : widget.entryToEdit!.partyId,
        partyName: formattedPartyName,
        designNo: formattedDesignNo,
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
      );
      await provider.updateChallan(updated, performedBy: uName, userRole: uRole);
    } else {
      await provider.addChallan(
        date: _selectedDate,
        challanNo: formattedChallanNo,
        partyId: partyId,
        partyName: formattedPartyName,
        designNo: formattedDesignNo,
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
        performedBy: uName,
        userRole: uRole,
      );
    }

    if (addNext && widget.entryToEdit == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Challan #$formattedChallanNo saved! Ready for next entry.'),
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

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.entryToEdit != null;
    final provider = context.read<ChallanProvider>();
    final parties = provider.parties;
    final casingStyle = provider.textCasingStyle;
    final isDark = provider.isDarkMode || Theme.of(context).brightness == Brightness.dark;

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): _handleEnterKey,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _handleEnterKey,
        const SingleActivator(LogicalKeyboardKey.enter, control: true): () => _saveEntry(),
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): () => _saveEntry(),
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () => _saveEntry(),
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): () => _saveEntry(),
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop(),
      },
      child: Dialog.fullscreen(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(
              isEdit ? 'Edit Challan & Bill Entry' : 'New Challan & Bill Entry',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1380),
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 12 : 20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // SCROLLABLE FORM BODY
                      Expanded(
                  child: FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      child: Builder(
                        builder: (context) {
                          final useExcelRow = screenWidth >= 920;

                          Widget buildDateField() => InkWell(
                                onTap: _pickDate,
                                borderRadius: BorderRadius.circular(10),
                                focusColor: AppColors.primary.withValues(alpha: 0.14),
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Date *',
                                    isDense: true,
                                    prefixIcon: Icon(Icons.calendar_today, size: 17),
                                  ),
                                  child: Text(
                                    Formatters.date(_selectedDate),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                              );

                          Widget buildChallanNoField() => TextFormField(
                                controller: _challanNoController,
                                focusNode: _challanNoFocusNode,
                                autofocus: !isEdit,
                                textInputAction: TextInputAction.next,
                                onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                                inputFormatters: const [DynamicCaseTextInputFormatter(TextCasingStyle.uppercase)],
                                textCapitalization: TextCapitalization.characters,
                                decoration: const InputDecoration(
                                  labelText: 'Challan No. *',
                                  isDense: true,
                                  prefixIcon: Icon(Icons.tag, size: 17),
                                  hintText: '168',
                                ),
                                validator: (v) => v == null || v.trim().isEmpty
                                    ? 'Required'
                                    : null,
                              );

                          Widget buildDesignNoField() => TextFormField(
                                controller: _designNoController,
                                textInputAction: TextInputAction.next,
                                onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                                inputFormatters: const [DynamicCaseTextInputFormatter(TextCasingStyle.uppercase)],
                                textCapitalization: TextCapitalization.characters,
                                decoration: const InputDecoration(
                                  labelText: 'Design No.',
                                  isDense: true,
                                  prefixIcon: Icon(Icons.style_outlined, size: 17),
                                  hintText: 'D-101 / 550',
                                ),
                              );

                          Widget buildChallanAmtField() => TextFormField(
                                controller: _challanAmountController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                                decoration: const InputDecoration(
                                  labelText: 'Challan Amt (₹)',
                                  isDense: true,
                                  prefixIcon: Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                    child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                  prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
                                  hintText: '0.00',
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return null;
                                  final n = double.tryParse(v.trim());
                                  if (n == null || n < 0) return 'Invalid';
                                  return null;
                                },
                                onChanged: _onChallanAmountChanged,
                              );

                          Widget buildDiscountField() => TextFormField(
                                controller: _discountController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                                decoration: InputDecoration(
                                  labelText: 'Disc (%)',
                                  isDense: true,
                                  labelStyle: TextStyle(
                                    color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
                                  ),
                                  prefixIcon: const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                    child: Text('%', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                  prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                                  hintText: '0',
                                  helper: ValueListenableBuilder<int>(
                                    valueListenable: _calcVersion,
                                    builder: (_, _, _) => Text(
                                      _discountHelperText(),
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return null;
                                  final n = double.tryParse(v.trim());
                                  if (n == null || n < 0 || n > 100) return '0-100%';
                                  return null;
                                },
                                onChanged: _onDiscountChanged,
                              );

                          Widget buildFinalAmtField() => TextFormField(
                                controller: _finalAmountController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                                decoration: InputDecoration(
                                  labelText: 'Final Amt (₹)',
                                  isDense: true,
                                  prefixIcon: const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                    child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                  prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                                  hintText: '0.00',
                                  helper: ValueListenableBuilder<int>(
                                    valueListenable: _calcVersion,
                                    builder: (_, _, _) {
                                      final challanAmt = double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
                                      final discAmt = _computeDiscountAmount(challanAmt);
                                      final afterDisc = challanAmt > 0
                                          ? _roundHalfUp((challanAmt - discAmt).clamp(0.0, double.infinity))
                                          : _roundHalfUp(_manualPreGstFinalAmt ?? 0.0);
                                      final gstAmt = _hasGst
                                          ? (double.tryParse(_gstAmountController.text.trim()) ?? 0.0)
                                          : 0.0;
                                      if (_hasGst && gstAmt > 0) {
                                        return Text(
                                          afterDisc > 0
                                              ? 'After Disc ${Formatters.currency(afterDisc)} + GST ${Formatters.currency(gstAmt)}'
                                              : 'Includes GST (+${Formatters.currency(gstAmt)})',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primary,
                                          ),
                                        );
                                      }
                                      if (challanAmt > 0 && discAmt > 0) {
                                        return Text(
                                          'After Disc: ${Formatters.currency(afterDisc)}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primary,
                                          ),
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    },
                                  ),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return null;
                                  final n = double.tryParse(v.trim());
                                  if (n == null || n < 0) return 'Invalid';
                                  return null;
                                },
                                onChanged: _onFinalAmountChanged,
                              );

                          final basicDetailsColumn = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ROW 1: DATE, CHALLAN NO & DESIGN NO
                        if (isMobile) ...[
                          Row(
                            children: [
                              Expanded(flex: 4, child: buildDateField()),
                              const SizedBox(width: 10),
                              Expanded(flex: 5, child: buildChallanNoField()),
                            ],
                          ),
                          const SizedBox(height: 12),
                          buildDesignNoField(),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(flex: 4, child: buildDateField()),
                              const SizedBox(width: 12),
                              Expanded(flex: 4, child: buildChallanNoField()),
                              const SizedBox(width: 12),
                              Expanded(flex: 4, child: buildDesignNoField()),
                            ],
                          ),
                        ],
                        const SizedBox(height: 14),

                        // ROW 2: PARTY AUTOCOMPLETE SEARCH & QUICK ADD
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Autocomplete<Party>(
                                initialValue: TextEditingValue(text: _partySearchController.text),
                                displayStringForOption: (Party p) => casingStyle.apply(p.name),
                                optionsBuilder: (TextEditingValue textEditingValue) {
                                  if (textEditingValue.text.isEmpty) {
                                    return parties;
                                  }
                                  final q = textEditingValue.text.trim().toLowerCase();
                                  final startsWith = parties.where((p) => p.name.toLowerCase().startsWith(q));
                                  final contains = parties.where((p) =>
                                      !p.name.toLowerCase().startsWith(q) &&
                                      (p.name.toLowerCase().contains(q) || p.phone.contains(q)));
                                  return [...startsWith, ...contains];
                                },
                                optionsViewBuilder: (context, onSelected, options) {
                                  final optionList = options.toList(growable: false);
                                  return Align(
                                    alignment: Alignment.topLeft,
                                    child: Material(
                                      elevation: 6,
                                      borderRadius: BorderRadius.circular(10),
                                      color: Theme.of(context).cardColor,
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(maxHeight: 260, maxWidth: 400),
                                        child: SingleChildScrollView(
                                          padding: const EdgeInsets.symmetric(vertical: 4),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: List.generate(optionList.length, (index) {
                                              final party = optionList[index];
                                              final displayName = casingStyle.apply(party.name);
                                              return Builder(
                                                builder: (optContext) {
                                                  final isHighlighted =
                                                      AutocompleteHighlightedOption.of(optContext) == index;
                                                  return _HighlightedScrollOption(
                                                    isHighlighted: isHighlighted,
                                                    child: Container(
                                                      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                                      decoration: BoxDecoration(
                                                        color: isHighlighted
                                                            ? AppColors.primary.withValues(alpha: 0.16)
                                                            : Colors.transparent,
                                                        borderRadius: BorderRadius.circular(8),
                                                        border: isHighlighted
                                                            ? Border.all(color: AppColors.primary, width: 1.4)
                                                            : null,
                                                      ),
                                                      child: ListTile(
                                                        dense: true,
                                                        leading: Icon(
                                                          Icons.business,
                                                          size: 18,
                                                          color: isHighlighted ? AppColors.primary : null,
                                                        ),
                                                        title: Text(
                                                          displayName,
                                                          style: TextStyle(
                                                            fontWeight: FontWeight.bold,
                                                            fontSize: 13,
                                                            color: isHighlighted ? AppColors.primary : null,
                                                          ),
                                                        ),
                                                        subtitle: party.phone.isNotEmpty || party.gstNumber.isNotEmpty
                                                            ? Text(
                                                                [
                                                                  if (party.phone.isNotEmpty) party.phone,
                                                                  if (party.gstNumber.isNotEmpty) 'GST: ${party.gstNumber}',
                                                                ].join(' • '),
                                                                style: const TextStyle(fontSize: 11),
                                                              )
                                                            : null,
                                                        onTap: () => onSelected(party),
                                                      ),
                                                    ),
                                                  );
                                                },
                                              );
                                            }),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                                onSelected: (Party selection) {
                                  final formattedName = casingStyle.apply(selection.name);
                                  setState(() {
                                    _selectedParty = selection;
                                    _partySearchController.text = formattedName;
                                    if (_partyTextEditingController != null) {
                                      _partyTextEditingController!.value = TextEditingValue(
                                        text: formattedName,
                                        selection: TextSelection.collapsed(offset: formattedName.length),
                                      );
                                    }
                                  });
                                  _applyPartyDefaultDiscount(selection);
                                  WidgetsBinding.instance.addPostFrameCallback((_) {
                                    if (mounted) FocusScope.of(context).nextFocus();
                                  });
                                },
                                fieldViewBuilder: (context, controller, focusNode, onEditingComplete) {
                                  _partyTextEditingController = controller;
                                  _partyAutocompleteFocusNode = focusNode;
                                  _partyOnEditingComplete = onEditingComplete;
                                  final isLocked = _selectedParty != null;

                                  // If locked, ensure controller always holds the formatted selected party name
                                  if (isLocked && _selectedParty != null) {
                                    final formatted = casingStyle.apply(_selectedParty!.name);
                                    if (controller.text != formatted) {
                                      controller.text = formatted;
                                      _partySearchController.text = formatted;
                                    }
                                  }

                                  return TextFormField(
                                    controller: controller,
                                    focusNode: focusNode,
                                    readOnly: isLocked,
                                    textInputAction: TextInputAction.next,
                                    onChanged: (val) {
                                      if (_selectedParty == null) {
                                        _partySearchController.text = val;
                                      }
                                    },
                                    inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
                                    textCapitalization: casingStyle == TextCasingStyle.uppercase
                                        ? TextCapitalization.characters
                                        : (casingStyle == TextCasingStyle.titleCase
                                            ? TextCapitalization.words
                                            : TextCapitalization.none),
                                    decoration: InputDecoration(
                                      labelText: isLocked ? 'Selected Party (Locked) *' : 'Party / Business Name *',
                                      prefixIcon: Icon(
                                        isLocked ? Icons.verified : Icons.business,
                                        size: 18,
                                        color: isLocked ? Colors.green : null,
                                      ),
                                      suffixIcon: isLocked
                                          ? Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  margin: const EdgeInsets.only(right: 4),
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: Colors.green.withValues(alpha: 0.15),
                                                    borderRadius: BorderRadius.circular(6),
                                                    border: Border.all(color: Colors.green.withValues(alpha: 0.4)),
                                                  ),
                                                  child: const Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(Icons.check_circle, size: 13, color: Colors.green),
                                                      SizedBox(width: 4),
                                                      Text(
                                                        'Locked',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.bold,
                                                          color: Colors.green,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                IconButton(
                                                  icon: const Icon(Icons.close, size: 18),
                                                  tooltip: 'Change / Unselect Party',
                                                  onPressed: () {
                                                    setState(() {
                                                      _selectedParty = null;
                                                      controller.clear();
                                                      _partySearchController.clear();
                                                    });
                                                  },
                                                ),
                                              ],
                                            )
                                          : (controller.text.isNotEmpty
                                              ? IconButton(
                                                  icon: const Icon(Icons.clear, size: 18),
                                                  tooltip: 'Clear Query',
                                                  onPressed: () {
                                                    setState(() {
                                                      controller.clear();
                                                      _partySearchController.clear();
                                                    });
                                                  },
                                                )
                                              : null),
                                      hintText: casingStyle.apply('Type to search or select party...'),
                                    ),
                                    onFieldSubmitted: (val) {
                                      // Let RawAutocomplete select the Up/Down highlighted option first
                                      onEditingComplete();
                                      if (_selectedParty != null) return;

                                      final q = val.trim().toLowerCase();
                                      if (q.isNotEmpty) {
                                        final match = parties.cast<Party?>().firstWhere(
                                          (p) => p?.name.trim().toLowerCase() == q,
                                          orElse: () => parties.cast<Party?>().firstWhere(
                                            (p) => p?.name.trim().toLowerCase().startsWith(q) ?? false,
                                            orElse: () => parties.cast<Party?>().firstWhere(
                                              (p) =>
                                                  (p?.name.trim().toLowerCase().contains(q) ?? false) ||
                                                  (p?.phone.contains(q) ?? false),
                                              orElse: () => null,
                                            ),
                                          ),
                                        );
                                        if (match != null) {
                                          final formatted = casingStyle.apply(match.name);
                                          setState(() {
                                            _selectedParty = match;
                                            controller.value = TextEditingValue(
                                              text: formatted,
                                              selection: TextSelection.collapsed(offset: formatted.length),
                                            );
                                            _partySearchController.text = formatted;
                                          });
                                          _applyPartyDefaultDiscount(match);
                                          WidgetsBinding.instance.addPostFrameCallback((_) {
                                            if (mounted) FocusScope.of(context).nextFocus();
                                          });
                                        }
                                      }
                                    },
                                    validator: (v) {
                                      if (_selectedParty == null) {
                                        return 'Please select a party from suggestions or click "+" to add party.';
                                      }
                                      if (v == null || v.trim().isEmpty) {
                                        return 'Party name is required';
                                      }
                                      return null;
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            IconButton.filledTonal(
                              tooltip: 'Pre-add New Party',
                              icon: const Icon(Icons.person_add, size: 20),
                              onPressed: _openQuickAddParty,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // ROW 3: CHALLAN AMOUNT, DISCOUNT & FINAL AMOUNT
                        if (isMobile) ...[
                          TextFormField(
                            controller: _challanAmountController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Challan Amount (₹)',
                              prefixIcon: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
                              hintText: '0.00 (Optional)',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null; // Optional
                              final n = double.tryParse(v.trim());
                              if (n == null || n < 0) return 'Invalid amount';
                              return null;
                            },
                            onChanged: _onChallanAmountChanged,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _discountController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: 'Discount (%)',
                              labelStyle: TextStyle(
                                color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
                              ),
                              prefixIcon: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                child: Text('%', style: TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                              hintText: '0 (Optional)',
                              helper: ValueListenableBuilder<int>(
                                valueListenable: _calcVersion,
                                builder: (_, _, _) => Text(
                                  _discountHelperText(),
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null; // Optional
                              final n = double.tryParse(v.trim());
                              if (n == null || n < 0 || n > 100) return 'Enter 0-100%';
                              return null;
                            },
                            onChanged: _onDiscountChanged,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _finalAmountController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Final Amount (₹)',
                              prefixIcon: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
                              hintText: '0.00 (Optional)',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null; // Optional
                              final n = double.tryParse(v.trim());
                              if (n == null || n < 0) return 'Invalid amount';
                              return null;
                            },
                            onChanged: _onFinalAmountChanged,
                          ),
                        ] else ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 4,
                                child: TextFormField(
                                  controller: _challanAmountController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(
                                    labelText: 'Challan Amount (₹)',
                                    prefixIcon: Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                      child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                                    ),
                                    prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
                                    hintText: '0.00 (Optional)',
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) return null; // Optional
                                    final n = double.tryParse(v.trim());
                                    if (n == null || n < 0) return 'Invalid amount';
                                    return null;
                                  },
                                  onChanged: _onChallanAmountChanged,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: _discountController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: InputDecoration(
                                    labelText: 'Discount (%)',
                                    labelStyle: TextStyle(
                                      color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
                                    ),
                                    prefixIcon: const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                      child: Text('%', style: TextStyle(fontWeight: FontWeight.bold)),
                                    ),
                                    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                                    hintText: '0 (Optional)',
                                    helper: ValueListenableBuilder<int>(
                                      valueListenable: _calcVersion,
                                      builder: (_, _, _) => Text(
                                        _discountHelperText(),
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                    ),
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) return null; // Optional
                                    final n = double.tryParse(v.trim());
                                    if (n == null || n < 0 || n > 100) return 'Enter 0-100%';
                                    return null;
                                  },
                                  onChanged: _onDiscountChanged,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 4,
                                child: TextFormField(
                                  controller: _finalAmountController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(
                                    labelText: 'Final Amount (₹)',
                                    prefixIcon: Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                      child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                                    ),
                                    prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
                                    hintText: '0.00 (Optional)',
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) return null; // Optional
                                    final n = double.tryParse(v.trim());
                                    if (n == null || n < 0) return 'Invalid amount';
                                    return null;
                                  },
                                  onChanged: _onFinalAmountChanged,
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 14),

                        // ROW 4: GST BILL SECTION WITH CHECKBOX, AUTO-CALCULATION & 4 PREFIXES
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _hasGst
                                ? AppColors.primary.withValues(alpha: 0.05)
                                : Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _hasGst
                                  ? AppColors.primary.withValues(alpha: 0.35)
                                  : Theme.of(context).dividerColor.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: Checkbox(
                                      value: _hasGst,
                                      activeColor: AppColors.primary,
                                      onChanged: (val) => _toggleGst(val ?? false),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () => _toggleGst(!_hasGst),
                                    child: const Text(
                                      'Apply GST Bill',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (_hasGst)
                                    ValueListenableBuilder<int>(
                                      valueListenable: _calcVersion,
                                      builder: (_, _, _) {
                                        final rate = _gstPercentageController.text.trim().isEmpty
                                            ? '5'
                                            : _gstPercentageController.text.trim();
                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.primary.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            'Auto-calculated ($rate%)',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                              if (_hasGst) ...[
                                const SizedBox(height: 12),
                                // ROW A: GST BILL NO & 4 FIXED PREFIXES
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Text(
                                          'Prefix (Choose 1): ',
                                          style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.grey),
                                        ),
                                        ...['JK', 'OMC', 'MK', 'KK'].map((prefix) {
                                          final isSelected = _activePrefix == prefix;
                                          return Padding(
                                            padding: const EdgeInsets.only(right: 6),
                                            child: InkWell(
                                              onTap: () => _selectPrefix(prefix),
                                              borderRadius: BorderRadius.circular(6),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                    horizontal: 11, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: isSelected
                                                      ? AppColors.primary
                                                      : Theme.of(context).cardColor,
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(
                                                    color: isSelected
                                                        ? AppColors.primary
                                                        : AppColors.primary.withValues(alpha: 0.35),
                                                    width: isSelected ? 1.5 : 1.0,
                                                  ),
                                                  boxShadow: isSelected
                                                      ? [
                                                          BoxShadow(
                                                            color: AppColors.primary
                                                                .withValues(alpha: 0.25),
                                                            blurRadius: 4,
                                                            offset: const Offset(0, 1.5),
                                                          ),
                                                        ]
                                                      : null,
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    if (isSelected) ...[
                                                      const Icon(Icons.check,
                                                          size: 12, color: Colors.white),
                                                      const SizedBox(width: 4),
                                                    ],
                                                    Text(
                                                      prefix,
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.bold,
                                                        color: isSelected
                                                            ? Colors.white
                                                            : AppColors.primary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          );
                                        }),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Autocomplete<String>(
                                      initialValue: TextEditingValue(text: _gstBillNoController.text),
                                      optionsBuilder: (TextEditingValue textVal) {
                                        const prefixes = ['JK', 'OMC', 'MK', 'KK'];
                                        final q = textVal.text.trim().toUpperCase();
                                        if (q.isEmpty) return prefixes;
                                        return prefixes
                                            .where((p) => p.startsWith(q) || q.startsWith(p));
                                      },
                                      onSelected: (String sel) {
                                        _selectPrefix(sel);
                                      },
                                      optionsViewBuilder: (context, onSelected, options) {
                                        return Align(
                                          alignment: Alignment.topLeft,
                                          child: Material(
                                            elevation: 6,
                                            borderRadius: BorderRadius.circular(10),
                                            color: Theme.of(context).cardColor,
                                            child: ConstrainedBox(
                                              constraints: const BoxConstraints(maxHeight: 200, maxWidth: 260),
                                              child: ListView.builder(
                                                padding: const EdgeInsets.symmetric(vertical: 4),
                                                shrinkWrap: true,
                                                itemCount: options.length,
                                                itemBuilder: (context, index) {
                                                  final opt = options.elementAt(index);
                                                  final isHighlighted =
                                                      AutocompleteHighlightedOption.of(context) == index;
                                                  return Container(
                                                    margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                                    decoration: BoxDecoration(
                                                      color: isHighlighted
                                                          ? AppColors.primary.withValues(alpha: 0.14)
                                                          : Colors.transparent,
                                                      borderRadius: BorderRadius.circular(8),
                                                      border: isHighlighted
                                                          ? Border.all(color: AppColors.primary, width: 1.2)
                                                          : null,
                                                    ),
                                                    child: ListTile(
                                                      dense: true,
                                                      title: Text(
                                                        opt,
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 13,
                                                          color: isHighlighted ? AppColors.primary : null,
                                                        ),
                                                      ),
                                                      onTap: () => onSelected(opt),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                      fieldViewBuilder:
                                          (context, controller, focusNode, onEditingComplete) {
                                        _gstBillTextController = controller;
                                        _gstAutocompleteFocusNode = focusNode;
                                        _gstOnEditingComplete = onEditingComplete;
                                        if (_gstBillNoController.text.isNotEmpty &&
                                            controller.text.isEmpty) {
                                          controller.text = _gstBillNoController.text;
                                        }
                                        return TextFormField(
                                          controller: controller,
                                          focusNode: focusNode,
                                          textInputAction: TextInputAction.next,
                                          onFieldSubmitted: (_) => onEditingComplete(),
                                          onChanged: (val) {
                                            if (_gstBillNoController.text != val) {
                                              _gstBillNoController.text = val;
                                              setState(() {});
                                            }
                                          },
                                          inputFormatters: const [
                                            DynamicCaseTextInputFormatter(TextCasingStyle.uppercase),
                                          ],
                                          textCapitalization: TextCapitalization.characters,
                                          decoration: const InputDecoration(
                                            labelText: 'GST Bill No.',
                                            prefixIcon: Icon(Icons.receipt_long, size: 18),
                                            hintText: 'e.g. JK-101, OMC-045, MK-99, KK-12',
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                // ROW B: GST RATE & GST AMOUNT (BALANCED SIDE-BY-SIDE)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          TextFormField(
                                            controller: _gstPercentageController,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(decimal: true),
                                            decoration: const InputDecoration(
                                              labelText: 'GST Rate %',
                                              suffixText: '%',
                                            ),
                                            onChanged: (_) => setState(() => _recalculateGst()),
                                          ),
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 6,
                                            children: ['5', '12', '18', '28'].map((rate) {
                                              final isSel = _gstPercentageController.text == rate;
                                              return ChoiceChip(
                                                label:
                                                    Text('$rate%', style: const TextStyle(fontSize: 11)),
                                                selected: isSel,
                                                selectedColor: AppColors.primary.withValues(alpha: 0.2),
                                                onSelected: (selected) {
                                                  if (selected) {
                                                    setState(() {
                                                      _gstPercentageController.text = rate;
                                                      _recalculateGst();
                                                    });
                                                  }
                                                },
                                              );
                                            }).toList(),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          TextFormField(
                                            controller: _gstAmountController,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(decimal: true),
                                            onChanged: _onManualGstAmountChanged,
                                            decoration: const InputDecoration(
                                              labelText: 'GST Amount (₹)',
                                              prefixIcon: Padding(
                                                padding:
                                                    EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                                child: Text('₹',
                                                    style: TextStyle(fontWeight: FontWeight.bold)),
                                              ),
                                              prefixIconConstraints:
                                                  BoxConstraints(minWidth: 0, minHeight: 0),
                                              hintText: '0.00 (Optional)',
                                            ),
                                            validator: (v) {
                                              if (v == null || v.trim().isEmpty) return null;
                                              final n = double.tryParse(v.trim());
                                              if (n == null || n < 0) return 'Invalid amount';
                                              return null;
                                            },
                                          ),
                                          const SizedBox(height: 6),
                                          Padding(
                                            padding: const EdgeInsets.only(left: 4),
                                            child: ValueListenableBuilder<int>(
                                              valueListenable: _calcVersion,
                                              builder: (_, _, _) => Text(
                                                _calcHintText(),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.primary,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    );

                    final paymentColumn = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // PAYMENT OPTION SELECTOR (CASH vs CHEQUE)
                        const Text(
                          'Payment Option *',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<PaymentOption>(
                          segments: const [
                            ButtonSegment(
                              value: PaymentOption.cash,
                              label: Text('Cash'),
                              icon: Icon(Icons.money),
                            ),
                            ButtonSegment(
                              value: PaymentOption.cheque,
                              label: Text('Cheque'),
                              icon: Icon(Icons.account_balance),
                            ),
                          ],
                          selected: {_paymentOption},
                          onSelectionChanged: (val) {
                            setState(() => _paymentOption = val.first);
                          },
                        ),
                        const SizedBox(height: 14),

                        // DYNAMIC SUB-FORM FOR CASH OR CHEQUE
                        if (_paymentOption == PaymentOption.cash) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? (_cashPaymentMode == CashPaymentMode.fullyPaid
                                      ? AppColors.primary.withValues(alpha: 0.08)
                                      : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                          ? const Color(0xFFF59E0B).withValues(alpha: 0.1)
                                          : AppColors.warningText.withValues(alpha: 0.08))
                                  : (_cashPaymentMode == CashPaymentMode.fullyPaid
                                      ? AppColors.successBgLight
                                      : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                          ? const Color(0xFFFFFBEB)
                                          : AppColors.warningBgLight),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isDark
                                    ? (_cashPaymentMode == CashPaymentMode.fullyPaid
                                        ? AppColors.primary.withValues(alpha: 0.4)
                                        : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                            ? const Color(0xFFF59E0B).withValues(alpha: 0.4)
                                            : AppColors.warningText.withValues(alpha: 0.4))
                                    : (_cashPaymentMode == CashPaymentMode.fullyPaid
                                        ? AppColors.successBorder
                                        : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                            ? const Color(0xFFFDE68A)
                                            : AppColors.warningBorder),
                                width: 1.5,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      _cashPaymentMode == CashPaymentMode.fullyPaid
                                          ? Icons.check_circle
                                          : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                              ? Icons.pie_chart
                                              : Icons.warning_amber_rounded,
                                      color: isDark
                                          ? (_cashPaymentMode == CashPaymentMode.fullyPaid
                                              ? AppColors.primary
                                              : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                                  ? const Color(0xFFFBBF24)
                                                  : const Color(0xFFF87171))
                                          : (_cashPaymentMode == CashPaymentMode.fullyPaid
                                              ? AppColors.successText
                                              : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                                  ? const Color(0xFFB45309)
                                                  : AppColors.warningText),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Cash Payment Status *',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: isDark
                                            ? (_cashPaymentMode == CashPaymentMode.fullyPaid
                                                ? AppColors.primary
                                                : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                                    ? const Color(0xFFFBBF24)
                                                    : const Color(0xFFF87171))
                                            : (_cashPaymentMode == CashPaymentMode.fullyPaid
                                                ? AppColors.successText
                                                : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                                    ? const Color(0xFF92400E)
                                                    : AppColors.warningText),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),

                                // 3 CASH PAYMENT MODES
                                SegmentedButton<CashPaymentMode>(
                                  showSelectedIcon: true,
                                  style: SegmentedButton.styleFrom(
                                    selectedBackgroundColor: isDark
                                        ? (_cashPaymentMode == CashPaymentMode.fullyPaid
                                            ? AppColors.primary.withValues(alpha: 0.28)
                                            : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                                ? const Color(0xFFF59E0B).withValues(alpha: 0.28)
                                                : AppColors.warningText.withValues(alpha: 0.28))
                                        : (_cashPaymentMode == CashPaymentMode.fullyPaid
                                            ? AppColors.successText
                                            : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                                ? const Color(0xFFD97706)
                                                : AppColors.warningText),
                                    selectedForegroundColor: isDark
                                        ? (_cashPaymentMode == CashPaymentMode.fullyPaid
                                            ? AppColors.primary
                                            : _cashPaymentMode == CashPaymentMode.partiallyPaid
                                                ? const Color(0xFFFDE68A)
                                                : const Color(0xFFFCA5A5))
                                        : Colors.white,
                                    foregroundColor: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                                    side: BorderSide(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.15)
                                          : Colors.grey.shade400,
                                    ),
                                  ),
                                  segments: const [
                                    ButtonSegment(
                                      value: CashPaymentMode.fullyPaid,
                                      label: Text('Fully Paid'),
                                      icon: Icon(Icons.check_circle_outline, size: 16),
                                    ),
                                    ButtonSegment(
                                      value: CashPaymentMode.partiallyPaid,
                                      label: Text('Partially Paid'),
                                      icon: Icon(Icons.pie_chart_outline, size: 16),
                                    ),
                                    ButtonSegment(
                                      value: CashPaymentMode.unpaid,
                                      label: Text('Unpaid / Due'),
                                      icon: Icon(Icons.pending_actions, size: 16),
                                    ),
                                  ],
                                  selected: {_cashPaymentMode},
                                  onSelectionChanged: (val) {
                                    final mode = val.first;
                                    setState(() {
                                      _cashPaymentMode = mode;
                                      final finalAmt = double.tryParse(_finalAmountController.text.trim()) ?? 0.0;
                                      if (mode == CashPaymentMode.fullyPaid) {
                                        _paidAmountController.text = finalAmt > 0 ? _formatCleanAmount(finalAmt) : '';
                                      } else if (mode == CashPaymentMode.unpaid) {
                                        _paidAmountController.text = '0';
                                      } else {
                                        if (_paidAmountController.text == '0' || _paidAmountController.text.isEmpty) {
                                          _paidAmountController.text = '';
                                        }
                                      }
                                    });
                                  },
                                ),
                                const SizedBox(height: 14),

                                if (_cashPaymentMode == CashPaymentMode.fullyPaid) ...[
                                  Text(
                                    'Full cash amount has been received. This transaction will be marked as Cleared / Paid.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: isDark ? AppColors.primary : AppColors.successText,
                                    ),
                                  ),
                                ] else if (_cashPaymentMode == CashPaymentMode.partiallyPaid) ...[
                                  // Cash Received text input
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: _paidAmountController,
                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                          decoration: InputDecoration(
                                            labelText: 'Cash Received / Paid Amount (₹) *',
                                            labelStyle: TextStyle(
                                              color: isDark ? const Color(0xFFFBBF24) : null,
                                            ),
                                            prefixIcon: const Padding(
                                              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                              child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                                            ),
                                            prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                                            hintText: 'Enter partial amount received',
                                          ),
                                          validator: (v) {
                                            if (_paymentOption != PaymentOption.cash || _cashPaymentMode != CashPaymentMode.partiallyPaid) {
                                              return null;
                                            }
                                            if (v == null || v.trim().isEmpty) {
                                              return 'Please enter partial cash received';
                                            }
                                            final paid = double.tryParse(v.trim());
                                            final finalAmt = double.tryParse(_finalAmountController.text.trim()) ?? 0.0;
                                            if (paid == null || paid <= 0) {
                                              return 'Must be greater than 0';
                                            }
                                            if (paid >= finalAmt && finalAmt > 0) {
                                              return 'Should be less than Final Amount (use Fully Paid instead)';
                                            }
                                            return null;
                                          },
                                          onChanged: (_) => setState(() {}),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // Live calculation banner
                                  Builder(
                                    builder: (context) {
                                      final finalAmt = double.tryParse(_finalAmountController.text.trim()) ?? 0.0;
                                      final paidAmt = double.tryParse(_paidAmountController.text.trim()) ?? 0.0;
                                      final remaining = (finalAmt - paidAmt).clamp(0.0, double.infinity);

                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? Colors.black.withValues(alpha: 0.3)
                                              : Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: isDark
                                                ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
                                                : const Color(0xFFFCD34D),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Cash Received: ${Formatters.currency(paidAmt)}',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                                              ),
                                            ),
                                            Text(
                                              'Remaining Due: ${Formatters.currency(remaining)}',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: isDark ? const Color(0xFFF87171) : AppColors.warningText,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ] else ...[
                                  Text(
                                    'Warning: Zero cash received. Full amount will remain pending and highlighted in RED in ledger.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: isDark ? const Color(0xFFF87171) : AppColors.warningText,
                                    ),
                                  ),
                                ],
                                if (_cashPaymentMode != CashPaymentMode.fullyPaid) ...[
                                  const SizedBox(height: 14),
                                  _buildPaymentDueDateSection(isDark),
                                ],
                              ],
                            ),
                          ),
                        ] else ...[
                          // CHEQUE SUB-FORM
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Cheque Details',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: InkWell(
                                        onTap: _pickChequeDate,
                                        child: InputDecorator(
                                          decoration: const InputDecoration(
                                            labelText: 'Cheque Date *',
                                            prefixIcon: Icon(Icons.date_range, size: 18),
                                          ),
                                          child: Text(
                                            Formatters.date(_chequeDate),
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 5,
                                      child: TextFormField(
                                        controller: _chequeNoController,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'Cheque No. *',
                                          hintText: 'e.g. 408912',
                                          prefixIcon: Icon(Icons.confirmation_number, size: 18),
                                        ),
                                        validator: (v) {
                                          if (_paymentOption == PaymentOption.cheque) {
                                            if (v == null || v.trim().isEmpty) {
                                              return 'Cheque No. is required';
                                            }
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 5,
                                      child: TextFormField(
                                        controller: _bankNameController,
                                        inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
                                        textCapitalization: casingStyle == TextCasingStyle.uppercase
                                            ? TextCapitalization.characters
                                            : (casingStyle == TextCasingStyle.titleCase
                                                ? TextCapitalization.words
                                                : TextCapitalization.none),
                                        decoration: InputDecoration(
                                          labelText: 'Bank Name *',
                                          hintText: casingStyle.apply('e.g. HDFC, State Bank of India'),
                                          prefixIcon: const Icon(Icons.account_balance, size: 18),
                                        ),
                                        validator: (v) {
                                          if (_paymentOption == PaymentOption.cheque) {
                                            if (v == null || v.trim().isEmpty) {
                                              return 'Bank Name is required';
                                            }
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 4,
                                      child: TextFormField(
                                        controller: _chequeAmountController,
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        decoration: const InputDecoration(
                                          labelText: 'Cheque Amount (₹) *',
                                          prefixIcon: Padding(
                                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                            child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                                          ),
                                          prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
                                        ),
                                        validator: (v) {
                                          if (_paymentOption == PaymentOption.cheque) {
                                            if (v == null || v.trim().isEmpty) {
                                              return 'Required';
                                            }
                                            final amt = double.tryParse(v.trim());
                                            if (amt == null || amt <= 0) {
                                              return 'Must be > 0';
                                            }
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                DropdownButtonFormField<ChequeStatus>(
                                  initialValue: _chequeStatus,
                                  decoration: const InputDecoration(
                                    labelText: 'Cheque Clearance Status',
                                    prefixIcon: Icon(Icons.rule, size: 18),
                                  ),
                                  items: ChequeStatus.values.map((s) {
                                    return DropdownMenuItem(
                                      value: s,
                                      child: Text(s.label),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) setState(() => _chequeStatus = val);
                                  },
                                ),
                                if (_chequeStatus != ChequeStatus.cleared) ...[
                                  const SizedBox(height: 14),
                                  _buildPaymentDueDateSection(isDark),
                                ],
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),

                        // NOTES / DESCRIPTION
                        TextFormField(
                          controller: _notesController,
                          maxLines: 2,
                          minLines: 1,
                          keyboardType: TextInputType.text,
                          textInputAction: TextInputAction.next,
                          onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                          inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
                          textCapitalization: casingStyle == TextCasingStyle.uppercase
                              ? TextCapitalization.characters
                              : (casingStyle == TextCasingStyle.titleCase
                                  ? TextCapitalization.words
                                  : TextCapitalization.none),
                          decoration: InputDecoration(
                            labelText: 'Notes / Remarks (Optional)',
                            prefixIcon: const Icon(Icons.notes, size: 18),
                            hintText: casingStyle.apply('Any delivery details or payment remarks'),
                          ),
                        ),
                      ],
                    );

                    if (useExcelRow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'EXCEL ROW ENTRY (Press Tab or Enter to move to next field)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                              color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                            ),
                          ),
                          const SizedBox(height: 10),
                          // FULL-WIDTH ROW 1: DATE | CHALLAN NO | DESIGN NO | CHALLAN AMT | DISC % | FINAL AMT
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 3, child: buildDateField()),
                              const SizedBox(width: 10),
                              Expanded(flex: 3, child: buildChallanNoField()),
                              const SizedBox(width: 10),
                              Expanded(flex: 3, child: buildDesignNoField()),
                              const SizedBox(width: 10),
                              Expanded(flex: 3, child: buildChallanAmtField()),
                              const SizedBox(width: 10),
                              Expanded(flex: 2, child: buildDiscountField()),
                              const SizedBox(width: 10),
                              Expanded(flex: 3, child: buildFinalAmtField()),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // ROW 2: PARTY + GST (LEFT) | PAYMENT + NOTES (RIGHT)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Party & GST extracted from basicDetailsColumn (desktop indices 2 & 6)
                                    basicDetailsColumn.children[2],
                                    const SizedBox(height: 14),
                                    basicDetailsColumn.children[6],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 18),
                              Expanded(flex: 5, child: paymentColumn),
                            ],
                          ),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        basicDetailsColumn,
                        const SizedBox(height: 16),
                        paymentColumn,
                      ],
                    );
                  },
                ),
              ),
            ),
            ),
                const SizedBox(height: 16),

                // FOOTER ACTIONS
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    if (!isEdit) ...[
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () => _saveEntry(addNext: true),
                        icon: const Icon(Icons.add_circle_outline, size: 18),
                        label: const Text('Save & Add Next'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: BorderSide(color: AppColors.primary),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                        ),
                      ),
                    ],
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      focusNode: _saveButtonFocusNode,
                      onPressed: () => _saveEntry(),
                      icon: const Icon(Icons.save),
                      label: Text(isEdit ? 'Update Entry' : 'Save Challan Entry'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      ),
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
    );
  }

  Widget _buildPaymentDueDateSection(bool isDark) {
    int? days;
    bool isOverdue = false;
    if (_paymentDueDate != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final due = DateTime(_paymentDueDate!.year, _paymentDueDate!.month, _paymentDueDate!.day);
      days = due.difference(today).inDays;
      isOverdue = today.isAfter(due);
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isOverdue
              ? const Color(0xFFEF4444)
              : (isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFCBD5E1)),
          width: isOverdue ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.event_available,
                    size: 16,
                    color: isOverdue ? const Color(0xFFEF4444) : AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Payment Due Date *',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              if (_paymentDueDate != null && days != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isOverdue
                        ? const Color(0xFFEF4444).withValues(alpha: 0.15)
                        : (days == 0 || days == 1
                            ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                            : AppColors.primary.withValues(alpha: 0.15)),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isOverdue
                          ? const Color(0xFFEF4444)
                          : (days == 0 || days == 1 ? const Color(0xFFF59E0B) : AppColors.primary),
                    ),
                  ),
                  child: Text(
                    isOverdue
                        ? '🚨 ${days.abs()} Days Overdue'
                        : (days == 0 ? '⚠️ Due Today' : (days == 1 ? '⚠️ Due Tomorrow' : '⏳ $days Days Left')),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isOverdue
                          ? const Color(0xFFEF4444)
                          : (days == 0 || days == 1 ? const Color(0xFFD97706) : AppColors.primary),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _paymentDueDate ?? _selectedDate.add(const Duration(days: 30)),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null && mounted) {
                      setState(() => _paymentDueDate = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Due Date',
                      prefixIcon: Icon(Icons.calendar_today, size: 16),
                      isDense: true,
                    ),
                    child: Text(
                      _paymentDueDate != null
                          ? Formatters.date(_paymentDueDate!)
                          : 'Select payment due date...',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: _paymentDueDate != null ? FontWeight.bold : FontWeight.normal,
                        color: _paymentDueDate != null ? null : Colors.grey,
                      ),
                    ),
                  ),
                ),
              ),
              if (_paymentDueDate != null) ...[
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Clear Due Date',
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => setState(() => _paymentDueDate = null),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: const Text('+7 Days', style: TextStyle(fontSize: 11)),
                onPressed: () => setState(() => _paymentDueDate = _selectedDate.add(const Duration(days: 7))),
              ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: const Text('+15 Days', style: TextStyle(fontSize: 11)),
                onPressed: () => setState(() => _paymentDueDate = _selectedDate.add(const Duration(days: 15))),
              ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: const Text('+30 Days', style: TextStyle(fontSize: 11)),
                onPressed: () => setState(() => _paymentDueDate = _selectedDate.add(const Duration(days: 30))),
              ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: const Text('+45 Days', style: TextStyle(fontSize: 11)),
                onPressed: () => setState(() => _paymentDueDate = _selectedDate.add(const Duration(days: 45))),
              ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: const Text('+60 Days', style: TextStyle(fontSize: 11)),
                onPressed: () => setState(() => _paymentDueDate = _selectedDate.add(const Duration(days: 60))),
              ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: const Text('+90 Days', style: TextStyle(fontSize: 11)),
                onPressed: () => setState(() => _paymentDueDate = _selectedDate.add(const Duration(days: 90))),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildCustomDaysRow(),
        ],
      ),
    );
  }

  final _customDaysController = TextEditingController();

  Widget _buildCustomDaysRow() {
    return Row(
      children: [
        Icon(Icons.tune, size: 15, color: AppColors.primary),
        const SizedBox(width: 6),
        const Text(
          'Custom Days:',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 72,
          child: TextField(
            controller: _customDaysController,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 12),
            decoration: const InputDecoration(
              hintText: 'e.g. 75',
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            ),
          ),
        ),
        const SizedBox(width: 6),
        ActionChip(
          visualDensity: VisualDensity.compact,
          label: const Text('+ Set', style: TextStyle(fontSize: 11)),
          onPressed: () {
            final n = int.tryParse(_customDaysController.text.trim());
            if (n != null && n > 0) {
              setState(() => _paymentDueDate = _selectedDate.add(Duration(days: n)));
              _customDaysController.clear();
            }
          },
        ),
      ],
    );
  }
}

class _HighlightedScrollOption extends StatefulWidget {
  final bool isHighlighted;
  final Widget child;

  const _HighlightedScrollOption({
    required this.isHighlighted,
    required this.child,
  });

  @override
  State<_HighlightedScrollOption> createState() => _HighlightedScrollOptionState();
}

class _HighlightedScrollOptionState extends State<_HighlightedScrollOption> {
  void _scrollIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 60),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.isHighlighted) {
      _scrollIntoView();
    }
  }

  @override
  void didUpdateWidget(covariant _HighlightedScrollOption oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isHighlighted && widget.isHighlighted) {
      _scrollIntoView();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
