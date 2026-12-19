import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../utils/app_shortcuts.dart';
import '../utils/formatters.dart';
import 'add_edit_party_dialog.dart';
import 'challan_form/challan_gst_section.dart';
import 'challan_form/challan_party_autocomplete.dart';
import 'challan_form/challan_payment_section.dart';
import 'challan_form/description_multi_size_dialog.dart';
import 'common/app_ui.dart';
import 'password_confirmation_dialog.dart';

export 'challan_form/challan_payment_section.dart' show CashPaymentMode;

/// Combines separate [description] and [size] into a single display string
/// (e.g. `TOP` + `24 TO 36` -> `TOP (24 TO 36)`).
String combineDescriptionAndSize(String description, String size) {
  final d = description.trim();
  final s = size.trim();
  if (d.isEmpty) return s;
  if (s.isEmpty) return d;
  return '$d ($s)';
}

/// Splits a combined display string (e.g. `TOP (24 TO 36)` or
/// `BOTH SIDE DAMAN - 18 TO 22`) back into separate `description` and `size`
/// for Add/Edit forms while preserving legacy multi-item strings intact.
({String description, String size}) splitDescriptionAndSize(String combined) {
  final raw = combined.trim();
  if (raw.isEmpty) return (description: '', size: '');

  final parenMatch = RegExp(r'^(.+?)\s*\(([^()]+)\)$').firstMatch(raw);
  if (parenMatch != null) {
    final left = parenMatch.group(1)!.trim();
    final right = parenMatch.group(2)!.trim();
    if (!left.contains('(') && !left.contains(')')) {
      return (description: left, size: right);
    }
  }

  final dashMatch = RegExp(
    r'^(.+?)\s+-\s+(\d+(?:\s*(?:TO|\+|,|-)\s*\d+)*)$',
    caseSensitive: false,
  ).firstMatch(raw);
  if (dashMatch != null) {
    return (
      description: dashMatch.group(1)!.trim(),
      size: dashMatch.group(2)!.trim(),
    );
  }

  return (description: raw, size: '');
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
  final _descriptionController = TextEditingController();
  final _sizeController = TextEditingController();
  final _qtyController = TextEditingController();
  final _rateController = TextEditingController();
  final _partySearchController = TextEditingController();
  final _challanAmountController = TextEditingController();
  final _discountController = TextEditingController();
  final _finalAmountController = TextEditingController();
  final _paidAmountController = TextEditingController();
  final _gstBillNoController = TextEditingController();
  final _gstAmountController = TextEditingController(text: '0');
  final _gstPercentageController = TextEditingController(text: '5');
  final _notesController = TextEditingController();
  final _customDaysController = TextEditingController();
  final _primaryItemAmountController = TextEditingController();
  final List<_ExtraLineItemControllers> _extraItems = [];
  final _saveButtonFocusNode = FocusNode();
  final _challanNoFocusNode = FocusNode();
  final ValueNotifier<int> _calcVersion = ValueNotifier<int>(0);

  TextEditingController? _partyTextEditingController;
  TextEditingController? _gstBillTextController;
  TextEditingController? _descTextController;
  TextEditingController? _sizeTextController;
  FocusNode? _partyAutocompleteFocusNode;
  FocusNode? _gstAutocompleteFocusNode;
  FocusNode? _descAutocompleteFocusNode;
  FocusNode? _sizeAutocompleteFocusNode;
  VoidCallback? _partyOnEditingComplete;
  VoidCallback? _gstOnEditingComplete;
  VoidCallback? _descOnEditingComplete;
  VoidCallback? _sizeOnEditingComplete;

  String? _selectedGstPrefix;
  String _lastSyncedPrimaryDesign = '';
  String? _primaryAutoAmount;
  bool _hasGst = false;
  double? _manualPreGstFinalAmt;
  String? _lastSyncedFinalAmount;
  Party? _selectedParty;
  PaymentOption _paymentOption = PaymentOption.cash;
  CashPaymentMode _cashPaymentMode = CashPaymentMode.unpaid;
  DateTime? _paymentDueDate;
  bool _dueDateManuallyEdited = false;

  late DateTime _chequeDate;
  final _chequeNoController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _chequeAmountController = TextEditingController();
  ChequeStatus _chequeStatus = ChequeStatus.pending;

  static const _gstPrefixes = ['JK', 'OM', 'MK', 'KK'];

  String? get _activePrefix {
    final current = _gstBillNoController.text.trim().toUpperCase();
    for (final p in _gstPrefixes) {
      if (current.startsWith(p)) return p;
    }
    return _selectedGstPrefix;
  }

  @override
  void initState() {
    super.initState();
    _chequeDate = DateTime.now();

    if (widget.entryToEdit != null) {
      _selectedDate = widget.entryToEdit!.date;
      _populateFromEntry(widget.entryToEdit!);
    } else {
      final provider = context.read<ChallanProvider>();
      _selectedDate = provider.defaultNextChallanDate;
      final nextNo = provider.suggestedNextChallanNo;
      if (nextNo.isNotEmpty) {
        _challanNoController.text = nextNo;
      }
      _customDaysController.text = '60';
      _paymentDueDate = _selectedDate.add(const Duration(days: 60));
      if (widget.initialParty != null) {
        _selectedParty = widget.initialParty;
        _partySearchController.text = widget.initialParty!.name;
        if (widget.initialParty!.defaultDiscountPercent > 0) {
          final pct = widget.initialParty!.defaultDiscountPercent;
          _discountController.text = _formatCleanAmount(pct);
        }
      }
    }
  }

  void _populateFromEntry(ChallanEntry e) {
    _selectedDate = e.date;
    _paymentDueDate = e.paymentDueDate;
    if (e.paymentDueDate != null) {
      final diff = e.paymentDueDate!.difference(e.date).inDays;
      _customDaysController.text = (diff >= 0 ? diff : 0).toString();
    } else {
      _customDaysController.clear();
    }
    _challanNoController.text = e.challanNo;
    if (e.items.length > 1) {
      final first = e.items.first;
      final split = splitDescriptionAndSize(first.description);
      _designNoController.text = first.designNo;
      _descriptionController.text = split.description;
      _sizeController.text = split.size;
      if (first.qty > 0) _qtyController.text = _formatCleanAmount(first.qty);
      if (first.rate > 0) _rateController.text = _formatCleanAmount(first.rate);
      if (first.amount > 0) {
        _primaryItemAmountController.text = _formatCleanAmount(first.amount);
      }
      for (final item in e.items.sublist(1)) {
        _extraItems.add(_ExtraLineItemControllers.fromItem(item, _formatCleanAmount));
      }
    } else {
      final split = splitDescriptionAndSize(e.description);
      _designNoController.text = e.designNo;
      _descriptionController.text = split.description;
      _sizeController.text = split.size;
      if (e.qty > 0) {
        _qtyController.text = _formatCleanAmount(e.qty);
      }
      if (e.rate > 0) {
        _rateController.text = _formatCleanAmount(e.rate);
      }
      if (e.challanAmount > 0) {
        _primaryItemAmountController.text = _formatCleanAmount(e.challanAmount);
      }
    }
    _partySearchController.text = e.partyName;

    final allParties = context.read<ChallanProvider>().parties;
    _selectedParty = allParties.cast<Party?>().firstWhere(
      (p) => p?.name.trim().toLowerCase() == e.partyName.trim().toLowerCase(),
      orElse: () => Party(
        id: 'existing_${e.partyName}',
        name: e.partyName,
        createdAt: e.date,
      ),
    );

    if (e.challanAmount > 0) {
      _challanAmountController.text = _formatCleanAmount(e.challanAmount);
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
      _discountController.text = _formatCleanAmount(pct);
    }
    if (e.finalAmount > 0) {
      _finalAmountController.text = _formatCleanAmount(e.finalAmount);
    }

    _gstBillNoController.text = e.gstBillNo;
    for (final p in _gstPrefixes) {
      if (e.gstBillNo.toUpperCase().startsWith(p)) {
        _selectedGstPrefix = p;
        break;
      }
    }
    _gstAmountController.text =
        e.gstAmount > 0 ? _formatCleanAmount(e.gstAmount) : '0';
    _hasGst = e.gstAmount > 0 || e.gstBillNo.isNotEmpty;
    if (_hasGst) {
      final netAfterDisc =
          (e.challanAmount - e.discountAmount).clamp(0.0, double.infinity);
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
        final gstPct = (e.gstAmount / preGstBase) * 100;
        final snapped = (gstPct - gstPct.round()).abs() < 0.05
            ? gstPct.round().toDouble()
            : gstPct;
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
  }

  @override
  void dispose() {
    _challanNoController.dispose();
    _designNoController.dispose();
    _descriptionController.dispose();
    _sizeController.dispose();
    _qtyController.dispose();
    _rateController.dispose();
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
    _primaryItemAmountController.dispose();
    for (final item in _extraItems) {
      item.dispose();
    }
    _saveButtonFocusNode.dispose();
    _challanNoFocusNode.dispose();
    _calcVersion.dispose();
    super.dispose();
  }

  String _formatCleanAmount(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  /// Rounds positive amounts to nearest whole rupee:
  /// `< 0.50` -> floor, `>= 0.50` -> ceil.
  double _roundHalfUp(double value) {
    if (value <= 0) return 0.0;
    final floored = value.floorToDouble();
    final frac = value - floored;
    return frac >= 0.5 - 1e-9 ? floored + 1.0 : floored;
  }

  double _computeDiscountAmount(double challanAmt) {
    if (challanAmt <= 0) return 0.0;
    final pct =
        (double.tryParse(_discountController.text.trim()) ?? 0.0).clamp(0.0, 100.0);
    if (pct <= 0) return 0.0;
    return _roundHalfUp((challanAmt * pct) / 100.0);
  }

  double _computePreGstBaseAmount() {
    final challanAmt =
        double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    if (challanAmt > 0) {
      return _roundHalfUp(
        (challanAmt - _computeDiscountAmount(challanAmt))
            .clamp(0.0, double.infinity),
      );
    }
    if (_manualPreGstFinalAmt != null) {
      return _roundHalfUp(_manualPreGstFinalAmt!);
    }
    return _roundHalfUp(
      double.tryParse(_finalAmountController.text.trim()) ?? 0.0,
    );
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

  void _selectPrefix(String prefix) {
    _selectedGstPrefix = prefix;
    final current = _gstBillNoController.text.trim().toUpperCase();
    String rest = current;
    for (final p in _gstPrefixes) {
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

  String _calcHintText() {
    final baseAmt = _computePreGstBaseAmount();
    final pct = double.tryParse(_gstPercentageController.text.trim()) ?? 5.0;
    if (baseAmt > 0) {
      return 'Auto: ₹${baseAmt.toStringAsFixed(0)} × $pct% (added to Final)';
    }
    return 'Optional: Manual or auto';
  }

  String _discountHelperText() {
    final challanAmt =
        double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    final pct = double.tryParse(_discountController.text.trim()) ?? 0.0;
    if (challanAmt > 0 && pct > 0) {
      final discAmt = _computeDiscountAmount(challanAmt);
      final afterDisc = _roundHalfUp(
        (challanAmt - discAmt).clamp(0.0, double.infinity),
      );
      return 'Disc: ${Formatters.currency(discAmt)} • Net: ${Formatters.currency(afterDisc)}';
    }
    return 'Challan - Discount (%) = Net';
  }

  void _recalculateGst({bool updateFinalAmount = true}) {
    final challanAmt =
        double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    if (!_hasGst) {
      _gstAmountController.text = '0';
      if (updateFinalAmount) {
        if (challanAmt > 0) {
          final netAmt = _roundHalfUp(
            (challanAmt - _computeDiscountAmount(challanAmt))
                .clamp(0.0, double.infinity),
          );
          _finalAmountController.text =
              netAmt > 0 ? _formatCleanAmount(netAmt) : '';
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
    final percent =
        double.tryParse(_gstPercentageController.text.trim()) ?? 5.0;
    final calculatedGst = _roundHalfUp((baseAmt * percent) / 100.0);
    _gstAmountController.text = _formatCleanAmount(calculatedGst);

    if (updateFinalAmount) {
      final totalWithGst = _roundHalfUp(baseAmt + calculatedGst);
      _finalAmountController.text =
          totalWithGst > 0 ? _formatCleanAmount(totalWithGst) : '';
      _syncPaymentFieldsWithFinalAmount(_finalAmountController.text);
    }
    _calcVersion.value++;
  }

  void _onManualGstAmountChanged(String val) {
    if (!_hasGst) return;
    final challanAmt =
        double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    final baseAmt = challanAmt > 0
        ? _roundHalfUp(
            (challanAmt - _computeDiscountAmount(challanAmt))
                .clamp(0.0, double.infinity),
          )
        : _roundHalfUp(_manualPreGstFinalAmt ?? 0.0);
    if (baseAmt > 0) {
      final manualGst = _roundHalfUp(
        (double.tryParse(val.trim()) ?? 0.0).clamp(0.0, double.infinity),
      );
      final totalWithGst = _roundHalfUp(baseAmt + manualGst);
      _finalAmountController.text =
          totalWithGst > 0 ? _formatCleanAmount(totalWithGst) : '';
      _syncPaymentFieldsWithFinalAmount(_finalAmountController.text);
    }
    _calcVersion.value++;
  }

  void _toggleGst(bool value) {
    setState(() {
      _hasGst = value;
      final challanAmt =
          double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
      if (_hasGst) {
        _manualPreGstFinalAmt = challanAmt <= 0
            ? (double.tryParse(_finalAmountController.text.trim()) ?? 0.0)
            : null;
        _recalculateGst(updateFinalAmount: true);
      } else {
        _gstBillNoController.clear();
        _gstBillTextController?.clear();
        _recalculateGst(updateFinalAmount: true);
      }
    });
  }

  void _applyPartyDefaultDiscount(Party party) {
    if (widget.entryToEdit != null) return;
    if (party.defaultDiscountPercent > 0) {
      _discountController.text =
          _formatCleanAmount(party.defaultDiscountPercent);
    } else {
      _discountController.clear();
    }
    _onDiscountChanged(_discountController.text);
  }

  void _onPartySelected(Party selection) {
    final casingStyle = context.read<ChallanProvider>().textCasingStyle;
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
  }

  void _handleEnterKey() {
    if (_partyAutocompleteFocusNode?.hasFocus == true && _selectedParty == null) {
      _partyOnEditingComplete?.call();
      if (_selectedParty == null) {
        final q = (_partyTextEditingController?.text ??
                _partySearchController.text)
            .trim()
            .toLowerCase();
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
            _onPartySelected(match);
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
    if (_descAutocompleteFocusNode?.hasFocus == true) {
      _descOnEditingComplete?.call();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) FocusScope.of(context).nextFocus();
      });
      return;
    }
    if (_sizeAutocompleteFocusNode?.hasFocus == true) {
      _sizeOnEditingComplete?.call();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) FocusScope.of(context).nextFocus();
      });
      return;
    }
    if (_saveButtonFocusNode.hasFocus) {
      _saveEntry();
    } else {
      FocusScope.of(context).nextFocus();
    }
  }

  void _onQtyOrRateChanged() {
    final qty = double.tryParse(_qtyController.text.trim()) ?? 0.0;
    final rate = double.tryParse(_rateController.text.trim()) ?? 0.0;
    if (qty > 0 && rate > 0) {
      final computedAmt = _roundHalfUp(qty * rate);
      final formatted = computedAmt > 0 ? _formatCleanAmount(computedAmt) : '';
      _primaryAutoAmount = formatted;
      if (_extraItems.isEmpty) {
        if (_primaryItemAmountController.text != formatted) {
          _primaryItemAmountController.text = formatted;
        }
        if (_challanAmountController.text != formatted) {
          _challanAmountController.text = formatted;
        }
        _onChallanAmountChanged(formatted);
      } else {
        if (_primaryItemAmountController.text != formatted) {
          _primaryItemAmountController.text = formatted;
        }
        _recalculateMultiItemTotal();
      }
    } else if (_primaryAutoAmount != null &&
        _primaryItemAmountController.text.trim() == _primaryAutoAmount) {
      _primaryAutoAmount = null;
      _primaryItemAmountController.clear();
      if (_extraItems.isEmpty) {
        _challanAmountController.clear();
        _onChallanAmountChanged('');
      } else {
        _recalculateMultiItemTotal();
      }
    }
  }

  void _addExtraItem() {
    setState(() {
      if (_extraItems.isEmpty && _primaryItemAmountController.text.trim().isEmpty) {
        final existingAmt = _challanAmountController.text.trim();
        if (existingAmt.isNotEmpty) {
          _primaryItemAmountController.text = existingAmt;
        } else {
          final qty = double.tryParse(_qtyController.text.trim()) ?? 0.0;
          final rate = double.tryParse(_rateController.text.trim()) ?? 0.0;
          if (qty > 0 && rate > 0) {
            _primaryItemAmountController.text =
                _formatCleanAmount(_roundHalfUp(qty * rate));
          }
        }
      }
      _extraItems.add(
        _ExtraLineItemControllers(
          designNo: _designNoController.text.trim(),
        ),
      );
      _lastSyncedPrimaryDesign = _designNoController.text.trim().toUpperCase();
    });
    _recalculateMultiItemTotal();
  }

  void _removeExtraItem(int index) {
    if (index < 0 || index >= _extraItems.length) return;
    setState(() {
      final removed = _extraItems.removeAt(index);
      removed.dispose();
    });
    if (_extraItems.isEmpty) {
      final primary = _primaryItemAmountController.text.trim();
      if (_challanAmountController.text != primary) {
        _challanAmountController.text = primary;
      }
      _onChallanAmountChanged(primary);
    } else {
      _recalculateMultiItemTotal();
    }
  }

  void _removePrimaryItem() {
    if (_extraItems.isEmpty) {
      setState(() {
        _designNoController.clear();
        _descriptionController.clear();
        _descTextController?.clear();
        _sizeController.clear();
        _sizeTextController?.clear();
        _qtyController.clear();
        _rateController.clear();
        _primaryItemAmountController.clear();
        _challanAmountController.clear();
      });
      _onChallanAmountChanged('');
      return;
    }
    setState(() {
      final next = _extraItems.removeAt(0);
      _designNoController.text = next.designNoController.text;
      _descriptionController.text = next.descriptionController.text;
      if (_descTextController != null) {
        _descTextController!.text = next.descriptionController.text;
      }
      _sizeController.text = next.sizeController.text;
      if (_sizeTextController != null) {
        _sizeTextController!.text = next.sizeController.text;
      }
      _qtyController.text = next.qtyController.text;
      _rateController.text = next.rateController.text;
      _primaryItemAmountController.text = next.amountController.text;
      next.dispose();
    });
    if (_extraItems.isEmpty) {
      final primary = _primaryItemAmountController.text.trim();
      if (_challanAmountController.text != primary) {
        _challanAmountController.text = primary;
      }
      _onChallanAmountChanged(primary);
    } else {
      _recalculateMultiItemTotal();
    }
  }

  void _onExtraItemQtyOrRateChanged(_ExtraLineItemControllers item) {
    final qty = double.tryParse(item.qtyController.text.trim()) ?? 0.0;
    final rate = double.tryParse(item.rateController.text.trim()) ?? 0.0;
    if (qty > 0 && rate > 0) {
      final computed = _roundHalfUp(qty * rate);
      final formatted = computed > 0 ? _formatCleanAmount(computed) : '';
      item.lastAutoAmount = formatted;
      if (item.amountController.text != formatted) {
        item.amountController.text = formatted;
      }
    } else if (item.lastAutoAmount != null &&
        item.amountController.text.trim() == item.lastAutoAmount) {
      item.lastAutoAmount = null;
      item.amountController.clear();
    }
    _recalculateMultiItemTotal();
  }

  void _recalculateMultiItemTotal() {
    if (_extraItems.isEmpty) return;
    double total = 0.0;
    final primaryAmt =
        double.tryParse(_primaryItemAmountController.text.trim()) ?? 0.0;
    total += primaryAmt;
    for (final item in _extraItems) {
      total += double.tryParse(item.amountController.text.trim()) ?? 0.0;
    }
    final rounded = _roundHalfUp(total);
    final formatted = rounded > 0 ? _formatCleanAmount(rounded) : '';
    if (_challanAmountController.text != formatted) {
      _challanAmountController.text = formatted;
    }
    _onChallanAmountChanged(formatted);
  }

  void _onChallanAmountChanged(String val) {
    if (_extraItems.isEmpty && _primaryItemAmountController.text != val) {
      _primaryItemAmountController.text = val;
    }
    final challanAmt = double.tryParse(val.trim()) ?? 0.0;
    if (challanAmt > 0) {
      _manualPreGstFinalAmt = null;
      if (_hasGst) {
        _recalculateGst(updateFinalAmount: true);
      } else {
        final discountAmt = _computeDiscountAmount(challanAmt);
        final finalAmt = _roundHalfUp(
          (challanAmt - discountAmt).clamp(0.0, double.infinity),
        );
        _finalAmountController.text =
            finalAmt > 0 ? _formatCleanAmount(finalAmt) : '';
        _syncPaymentFieldsWithFinalAmount(_finalAmountController.text);
        _calcVersion.value++;
      }
    } else {
      _manualPreGstFinalAmt = null;
      _finalAmountController.clear();
      _syncPaymentFieldsWithFinalAmount('');
      if (_hasGst) _gstAmountController.text = '0';
      _calcVersion.value++;
    }
  }

  void _onDiscountChanged(String val) {
    final challanAmt =
        double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
    if (challanAmt > 0) {
      _manualPreGstFinalAmt = null;
      if (_hasGst) {
        _recalculateGst(updateFinalAmount: true);
      } else {
        final discountAmt = _computeDiscountAmount(challanAmt);
        final finalAmt = _roundHalfUp(
          (challanAmt - discountAmt).clamp(0.0, double.infinity),
        );
        _finalAmountController.text =
            finalAmt > 0 ? _formatCleanAmount(finalAmt) : '';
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
    if (!mounted || newParty == null) return;
    _onPartySelected(newParty);
  }

  Future<String?> _promptNewPartyConfirmation(String partyName) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.person_add_alt_1_outlined, color: AppColors.amberAccent),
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
            child: const Text(AppStrings.cancel),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop('edit'),
            child: const Text('Edit & Add Party'),
          ),
          AppPrimaryButton(
            label: 'Add Party & Save',
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            onPressed: () => Navigator.of(ctx).pop('quick_add'),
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
            Icon(Icons.warning_amber_rounded, color: AppColors.amberAccent),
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
            child: const Text(AppStrings.cancel),
          ),
          AppPrimaryButton(
            label: 'Save Anyway',
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    return result == true;
  }

  void _resetForNextEntry() {
    final prevNo = _challanNoController.text.trim();
    final nextNo = ChallanProvider.incrementChallanNo(prevNo);
    setState(() {
      if (nextNo.isNotEmpty) {
        _challanNoController.text = nextNo;
      } else {
        _challanNoController.clear();
      }
      _designNoController.clear();
      _lastSyncedPrimaryDesign = '';
      _descriptionController.clear();
      _descTextController?.clear();
      _sizeController.clear();
      _sizeTextController?.clear();
      _qtyController.clear();
      _rateController.clear();
      _primaryItemAmountController.clear();
      for (final item in _extraItems) {
        item.dispose();
      }
      _extraItems.clear();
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
      _dueDateManuallyEdited = false;
      _customDaysController.text = '60';
      _paymentDueDate = _selectedDate.add(const Duration(days: 60));
      _chequeDate = DateTime.now();
      _chequeNoController.clear();
      _bankNameController.clear();
      _chequeAmountController.clear();
      _chequeStatus = ChequeStatus.pending;
      _calcVersion.value++;
    });
    _formKey.currentState?.reset();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _challanNoFocusNode.requestFocus();
    });
  }

  Future<void> _saveEntry({bool addNext = false}) async {
    if (!_formKey.currentState!.validate()) return;

    final partyName = (_selectedParty != null
            ? _selectedParty!.name
            : _partySearchController.text)
        .trim();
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
          ScaffoldMessenger.of(context).showSnackBar(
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
        ScaffoldMessenger.of(context).showSnackBar(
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

  @override
  Widget build(BuildContext context) {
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
            setState(() => _paymentOption = PaymentOption.cash),
        const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
            setState(() => _paymentOption = PaymentOption.cheque),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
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
                      const SizedBox(height: 16),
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
    );
  }

  Widget _buildResponsiveBody({
    required BuildContext context,
    required bool isEdit,
    required bool isMobile,
    required bool useExcelRow,
    required bool isDark,
    required List<Party> parties,
    required TextCasingStyle casingStyle,
  }) {
    final dateField = AppDateInputField(
      labelText: useExcelRow ? 'Date *' : 'Date (DD/MM/YYYY) *',
      compact: useExcelRow,
      selectedDate: _selectedDate,
      onDateChanged: (d) {
        if (d != null) {
          if (widget.entryToEdit == null) {
            context.read<ChallanProvider>().rememberChallanDate(d);
          }
          setState(() {
            _selectedDate = d;
            final parsedDays = int.tryParse(_customDaysController.text.trim());
            if (parsedDays != null && parsedDays >= 0) {
              _paymentDueDate = d.add(Duration(days: parsedDays));
            } else if (widget.entryToEdit == null && !_dueDateManuallyEdited) {
              _paymentDueDate = d.add(const Duration(days: 60));
            }
          });
        }
      },
      onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
    );

    const compactPadding = EdgeInsets.symmetric(horizontal: 9, vertical: 10);
    const compactLabelStyle = TextStyle(fontSize: 12);
    const compactFloatingLabelStyle = TextStyle(fontSize: 11);
    const compactHintStyle = TextStyle(fontSize: 12);

    final challanNoField = TextFormField(
      controller: _challanNoController,
      focusNode: _challanNoFocusNode,
      autofocus: !isEdit,
      textInputAction: TextInputAction.next,
      onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
      style: TextStyle(fontSize: useExcelRow ? 12.5 : 13),
      inputFormatters: const [
        DynamicCaseTextInputFormatter(TextCasingStyle.uppercase),
      ],
      textCapitalization: TextCapitalization.characters,
      decoration: InputDecoration(
        labelText: useExcelRow ? 'Ch. No *' : 'Challan No. *',
        isDense: true,
        labelStyle: useExcelRow ? compactLabelStyle : null,
        floatingLabelStyle: useExcelRow ? compactFloatingLabelStyle : null,
        hintStyle: useExcelRow ? compactHintStyle : null,
        contentPadding: useExcelRow ? compactPadding : null,
        prefixIcon: useExcelRow ? null : const Icon(Icons.tag, size: 17),
        hintText: '168',
      ),
      validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
    );

    final designNoField = TextFormField(
      controller: _designNoController,
      textInputAction: TextInputAction.next,
      onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
      style: TextStyle(fontSize: useExcelRow ? 12.5 : 13),
      inputFormatters: const [
        DynamicCaseTextInputFormatter(TextCasingStyle.uppercase),
      ],
      textCapitalization: TextCapitalization.characters,
      decoration: InputDecoration(
        labelText: useExcelRow ? 'Design' : 'Design No.',
        isDense: true,
        labelStyle: useExcelRow ? compactLabelStyle : null,
        floatingLabelStyle: useExcelRow ? compactFloatingLabelStyle : null,
        hintStyle: useExcelRow ? compactHintStyle : null,
        contentPadding: useExcelRow ? compactPadding : null,
        prefixIcon:
            useExcelRow ? null : const Icon(Icons.style_outlined, size: 17),
        hintText: 'D-101',
      ),
      onChanged: (val) {
        final upper = val.trim().toUpperCase();
        for (final extra in _extraItems) {
          final cur = extra.designNoController.text.trim().toUpperCase();
          if (cur.isEmpty || cur == _lastSyncedPrimaryDesign) {
            extra.designNoController.text = val.toUpperCase();
          }
        }
        _lastSyncedPrimaryDesign = upper;
      },
    );

    final descProvider = context.read<ChallanProvider>();
    final descOptions = descProvider.combinedDescriptionSizeOptions;
    final masterDescs = descProvider.challanDescriptions;
    final masterSizes = descProvider.challanSizes;

    List<String> buildDescSuggestions(String raw) {
      final q = raw.trim().toUpperCase();
      if (q.isEmpty) return masterDescs;
      return masterDescs
          .where((d) => d.toUpperCase().contains(q))
          .toList(growable: false);
    }

    List<String> buildSizeSuggestions(String raw) {
      final q = raw.trim().toUpperCase();
      if (q.isEmpty) return masterSizes;
      final out = <String>[];
      final numMatch = RegExp(r'^(\d+)').firstMatch(q);
      if (numMatch != null) {
        final start = int.tryParse(numMatch.group(1)!) ?? 0;
        for (final s in masterSizes) {
          final n = int.tryParse(s.trim());
          if (n != null && n > start) {
            out.add('$start TO $n');
          }
        }
      }
      for (final s in masterSizes) {
        if (s.toUpperCase().contains(q) && !out.contains(s)) {
          out.add(s);
        }
      }
      return out;
    }

    final descriptionField = Autocomplete<String>(
      initialValue: TextEditingValue(text: _descriptionController.text),
      optionsBuilder: (TextEditingValue textVal) =>
          buildDescSuggestions(textVal.text),
      onSelected: (String selection) {
        final formatted = casingStyle.apply(selection);
        _descriptionController.text = formatted;
        if (_descTextController != null) {
          _descTextController!.value = TextEditingValue(
            text: formatted,
            selection: TextSelection.collapsed(offset: formatted.length),
          );
        }
      },
      optionsViewBuilder: (context, onOptionSelected, options) {
        final list = options.toList(growable: false);
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(10),
            color: Theme.of(context).cardColor,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220, maxWidth: 260),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(list.length, (index) {
                    final opt = list[index];
                    return Builder(
                      builder: (optContext) {
                        final isHighlighted =
                            AutocompleteHighlightedOption.of(optContext) ==
                                index;
                        return HighlightedScrollOption(
                          isHighlighted: isHighlighted,
                          child: Container(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: isHighlighted
                                  ? AppColors.primary.withValues(alpha: 0.14)
                                  : AppColors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: isHighlighted
                                  ? Border.all(
                                      color: AppColors.primary,
                                      width: 1.2,
                                    )
                                  : null,
                            ),
                            child: ListTile(
                              dense: true,
                              leading: Icon(
                                Icons.short_text_rounded,
                                size: 16,
                                color: isHighlighted
                                    ? AppColors.primary
                                    : AppColors.grey,
                              ),
                              title: Text(
                                opt,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                  color: isHighlighted ? AppColors.primary : null,
                                ),
                              ),
                              onTap: () => onOptionSelected(opt),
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
      fieldViewBuilder: (context, controller, focusNode, onEditingComplete) {
        _descTextController = controller;
        _descAutocompleteFocusNode = focusNode;
        _descOnEditingComplete = onEditingComplete;
        if (_descriptionController.text.isNotEmpty && controller.text.isEmpty) {
          controller.text = _descriptionController.text;
        }
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) {
            onEditingComplete();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) FocusScope.of(context).nextFocus();
            });
          },
          onChanged: (val) => _descriptionController.text = val,
          inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
          textCapitalization: casingStyle == TextCasingStyle.uppercase
              ? TextCapitalization.characters
              : (casingStyle == TextCasingStyle.titleCase
                  ? TextCapitalization.words
                  : TextCapitalization.none),
          style: TextStyle(fontSize: useExcelRow ? 12.5 : 13),
          decoration: InputDecoration(
            labelText: 'Description',
            isDense: true,
            labelStyle: useExcelRow ? compactLabelStyle : null,
            floatingLabelStyle: useExcelRow ? compactFloatingLabelStyle : null,
            hintStyle: useExcelRow ? compactHintStyle : null,
            contentPadding: useExcelRow ? compactPadding : null,
            prefixIcon: useExcelRow
                ? null
                : const Icon(Icons.short_text_rounded, size: 17),
            hintText: casingStyle.apply('TOP'),
          ),
        );
      },
    );

    final sizeField = Autocomplete<String>(
      initialValue: TextEditingValue(text: _sizeController.text),
      optionsBuilder: (TextEditingValue textVal) =>
          buildSizeSuggestions(textVal.text),
      onSelected: (String selection) {
        final formatted = casingStyle.apply(selection);
        _sizeController.text = formatted;
        if (_sizeTextController != null) {
          _sizeTextController!.value = TextEditingValue(
            text: formatted,
            selection: TextSelection.collapsed(offset: formatted.length),
          );
        }
      },
      fieldViewBuilder: (context, controller, focusNode, onEditingComplete) {
        _sizeTextController = controller;
        _sizeAutocompleteFocusNode = focusNode;
        _sizeOnEditingComplete = onEditingComplete;
        if (_sizeController.text.isNotEmpty && controller.text.isEmpty) {
          controller.text = _sizeController.text;
        }
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) {
            onEditingComplete();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) FocusScope.of(context).nextFocus();
            });
          },
          onChanged: (val) => _sizeController.text = val,
          inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
          textCapitalization: TextCapitalization.characters,
          style: TextStyle(fontSize: useExcelRow ? 12.5 : 13),
          decoration: InputDecoration(
            labelText: 'Size',
            isDense: true,
            labelStyle: useExcelRow ? compactLabelStyle : null,
            floatingLabelStyle: useExcelRow ? compactFloatingLabelStyle : null,
            hintStyle: useExcelRow ? compactHintStyle : null,
            contentPadding: useExcelRow ? compactPadding : null,
            prefixIcon: useExcelRow
                ? null
                : const Icon(Icons.straighten_outlined, size: 17),
            suffixIconConstraints: const BoxConstraints(
              minWidth: 26,
              minHeight: 26,
              maxHeight: 28,
            ),
            suffixIcon: ExcludeFocus(
              child: IconButton(
                icon: Icon(
                  Icons.checklist_rtl,
                  size: useExcelRow ? 15 : 17,
                  color: AppColors.primary,
                ),
                tooltip: 'Pick Description & Multi Sizes (e.g. 24 TO 36)',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                onPressed: () async {
                  final p = context.read<ChallanProvider>();
                  final picked = await DescriptionMultiSizeDialog.show(
                    context,
                    descriptions: p.challanDescriptions,
                    sizes: p.challanSizes,
                    initialText: combineDescriptionAndSize(
                      _descriptionController.text,
                      _sizeController.text,
                    ),
                  );
                  if (picked != null && mounted) {
                    final split = splitDescriptionAndSize(picked);
                    final dFmt = casingStyle.apply(split.description);
                    final sFmt = casingStyle.apply(split.size);
                    _descriptionController.text = dFmt;
                    _descTextController?.value = TextEditingValue(
                      text: dFmt,
                      selection: TextSelection.collapsed(offset: dFmt.length),
                    );
                    _sizeController.text = sFmt;
                    controller.value = TextEditingValue(
                      text: sFmt,
                      selection: TextSelection.collapsed(
                        offset: sFmt.length,
                      ),
                    );
                  }
                },
              ),
            ),
            hintText: casingStyle.apply('24 TO 36'),
          ),
        );
      },
    );

    final qtyField = TextFormField(
      controller: _qtyController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
      style: TextStyle(fontSize: useExcelRow ? 12.5 : 13),
      decoration: InputDecoration(
        labelText: 'Qty',
        isDense: true,
        labelStyle: useExcelRow ? compactLabelStyle : null,
        floatingLabelStyle: useExcelRow ? compactFloatingLabelStyle : null,
        hintStyle: useExcelRow ? compactHintStyle : null,
        contentPadding: useExcelRow ? compactPadding : null,
        prefixIcon: useExcelRow ? null : const Icon(Icons.numbers, size: 16),
        hintText: '0',
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return null;
        final n = double.tryParse(v.trim());
        if (n == null || n < 0) return 'Invalid';
        return null;
      },
      onChanged: (_) => _onQtyOrRateChanged(),
    );

    final rateField = TextFormField(
      controller: _rateController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
      style: TextStyle(fontSize: useExcelRow ? 12.5 : 13),
      decoration: InputDecoration(
        labelText: useExcelRow ? 'Rate ₹' : 'Rate (₹)',
        isDense: true,
        labelStyle: useExcelRow ? compactLabelStyle : null,
        floatingLabelStyle: useExcelRow ? compactFloatingLabelStyle : null,
        hintStyle: useExcelRow ? compactHintStyle : null,
        contentPadding: useExcelRow ? compactPadding : null,
        prefixIcon: useExcelRow
            ? null
            : const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
        prefixIconConstraints: useExcelRow
            ? null
            : const BoxConstraints(minWidth: 0, minHeight: 0),
        hintText: '0',
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return null;
        final n = double.tryParse(v.trim());
        if (n == null || n < 0) return 'Invalid';
        return null;
      },
      onChanged: (_) => _onQtyOrRateChanged(),
    );

    final challanAmtField = TextFormField(
      controller: _challanAmountController,
      readOnly: true,
      enableInteractiveSelection: false,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
      style: TextStyle(
        fontSize: useExcelRow ? 12.5 : 13,
        fontWeight: FontWeight.w600,
        color: AppColors.mutedBodyText(context),
      ),
      decoration: InputDecoration(
        labelText: useExcelRow ? 'Challan ₹ (Auto)' : 'Challan Amount (Auto ₹)',
        isDense: true,
        labelStyle: useExcelRow ? compactLabelStyle : null,
        floatingLabelStyle: useExcelRow ? compactFloatingLabelStyle : null,
        hintStyle: useExcelRow ? compactHintStyle : null,
        contentPadding: useExcelRow ? compactPadding : null,
        prefixIcon: useExcelRow
            ? null
            : const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
        prefixIconConstraints: useExcelRow
            ? null
            : const BoxConstraints(minWidth: 0, minHeight: 0),
        hintText: useExcelRow ? '0' : '0.00 (Optional)',
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return null;
        final n = double.tryParse(v.trim());
        if (n == null || n < 0) return 'Invalid amount';
        return null;
      },
      onChanged: _onChallanAmountChanged,
    );

    final discountField = TextFormField(
      controller: _discountController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
      style: TextStyle(fontSize: useExcelRow ? 12.5 : 13),
      decoration: InputDecoration(
        labelText: useExcelRow ? 'Disc %' : 'Discount (%)',
        isDense: true,
        contentPadding: useExcelRow ? compactPadding : null,
        labelStyle: TextStyle(
          fontSize: useExcelRow ? 12 : null,
          color: isDark ? AppColors.amberAccentDark : AppColors.amberAccent,
        ),
        floatingLabelStyle: TextStyle(
          fontSize: useExcelRow ? 11 : null,
          color: isDark ? AppColors.amberAccentDark : AppColors.amberAccent,
        ),
        hintStyle: useExcelRow ? compactHintStyle : null,
        prefixIcon: useExcelRow
            ? null
            : const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                child: Text('%', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
        prefixIconConstraints: useExcelRow
            ? null
            : const BoxConstraints(minWidth: 0, minHeight: 0),
        hintText: '0',
        suffix: ValueListenableBuilder<int>(
          valueListenable: _calcVersion,
          builder: (_, _, _) {
            final challanAmt =
                double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
            final discAmt = _computeDiscountAmount(challanAmt);
            if (discAmt <= 0) return const SizedBox.shrink();
            return Text(
              '-₹${_formatCleanAmount(discAmt)}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.amberAccentDark : AppColors.amberAccent,
              ),
            );
          },
        ),
        helper: useExcelRow
            ? null
            : ValueListenableBuilder<int>(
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
        if (n == null || n < 0 || n > 100) return 'Enter 0-100%';
        return null;
      },
      onChanged: _onDiscountChanged,
    );

    final finalAmtField = TextFormField(
      controller: _finalAmountController,
      readOnly: true,
      enableInteractiveSelection: false,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
      style: TextStyle(
        fontSize: useExcelRow ? 12.5 : 13,
        fontWeight: FontWeight.bold,
        color: AppColors.primary,
      ),
      decoration: InputDecoration(
        labelText: useExcelRow ? 'Final ₹ (Auto)' : 'Final Amount (Auto ₹)',
        isDense: true,
        labelStyle: useExcelRow ? compactLabelStyle : null,
        floatingLabelStyle: useExcelRow ? compactFloatingLabelStyle : null,
        hintStyle: useExcelRow ? compactHintStyle : null,
        contentPadding: useExcelRow ? compactPadding : null,
        prefixIcon: useExcelRow
            ? null
            : const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
        prefixIconConstraints: useExcelRow
            ? null
            : const BoxConstraints(minWidth: 0, minHeight: 0),
        hintText: useExcelRow ? '0' : '0.00 (Optional)',
        helper: useExcelRow
            ? null
            : ValueListenableBuilder<int>(
          valueListenable: _calcVersion,
          builder: (_, _, _) {
            final challanAmt =
                double.tryParse(_challanAmountController.text.trim()) ?? 0.0;
            final discAmt = _computeDiscountAmount(challanAmt);
            final afterDisc = challanAmt > 0
                ? _roundHalfUp(
                    (challanAmt - discAmt).clamp(0.0, double.infinity),
                  )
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
        if (n == null || n < 0) return 'Invalid amount';
        return null;
      },
      onChanged: _onFinalAmountChanged,
    );

    final partyAutocomplete = ChallanPartyAutocompleteField(
      parties: parties,
      casingStyle: casingStyle,
      selectedParty: _selectedParty,
      partySearchController: _partySearchController,
      compact: useExcelRow,
      onSelected: _onPartySelected,
      onUnlock: () => setState(() {
        _selectedParty = null;
        _partySearchController.clear();
      }),
      onClearQuery: () => setState(() => _partySearchController.clear()),
      onQuickAddParty: _openQuickAddParty,
      onFieldBinding: (ctrl, node, onComplete) {
        _partyTextEditingController = ctrl;
        _partyAutocompleteFocusNode = node;
        _partyOnEditingComplete = onComplete;
      },
    );

    final gstSection = ChallanGstSection(
      hasGst: _hasGst,
      activePrefix: _activePrefix,
      gstBillNoController: _gstBillNoController,
      gstPercentageController: _gstPercentageController,
      gstAmountController: _gstAmountController,
      calcVersion: _calcVersion,
      calcHintBuilder: _calcHintText,
      onToggleGst: _toggleGst,
      onSelectPrefix: _selectPrefix,
      onGstBillNoChanged: (val) {
        if (_gstBillNoController.text != val) {
          _gstBillNoController.text = val;
          setState(() {});
        }
      },
      onRateChanged: () => setState(() => _recalculateGst()),
      onRateChipSelected: (rate) => setState(() {
        _gstPercentageController.text = rate;
        _recalculateGst();
      }),
      onManualGstAmountChanged: _onManualGstAmountChanged,
      onGstFieldBinding: (ctrl, node, onComplete) {
        _gstBillTextController = ctrl;
        _gstAutocompleteFocusNode = node;
        _gstOnEditingComplete = onComplete;
      },
    );

    final notesField = TextFormField(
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
    );

    final paymentSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChallanPaymentSection(
          isDark: isDark,
          casingStyle: casingStyle,
          paymentOption: _paymentOption,
          cashPaymentMode: _cashPaymentMode,
          chequeStatus: _chequeStatus,
          selectedDate: _selectedDate,
          chequeDate: _chequeDate,
          paymentDueDate: _paymentDueDate,
          finalAmountController: _finalAmountController,
          paidAmountController: _paidAmountController,
          chequeNoController: _chequeNoController,
          bankNameController: _bankNameController,
          chequeAmountController: _chequeAmountController,
          customDaysController: _customDaysController,
          onPaymentOptionChanged: (opt) => setState(() => _paymentOption = opt),
          onCashPaymentModeChanged: (mode) {
            setState(() {
              _cashPaymentMode = mode;
              final finalAmt =
                  double.tryParse(_finalAmountController.text.trim()) ?? 0.0;
              if (mode == CashPaymentMode.fullyPaid) {
                _paidAmountController.text =
                    finalAmt > 0 ? _formatCleanAmount(finalAmt) : '';
              } else if (mode == CashPaymentMode.unpaid) {
                _paidAmountController.text = '0';
              } else if (_paidAmountController.text == '0' ||
                  _paidAmountController.text.isEmpty) {
                _paidAmountController.text = '';
              }
            });
          },
          onPaidAmountChanged: () => setState(() {}),
          onChequeDateChanged: (d) => setState(() => _chequeDate = d),
          onChequeStatusChanged: (s) => setState(() => _chequeStatus = s),
          onPaymentDueDateChanged: (d) => setState(() {
            _dueDateManuallyEdited = true;
            _paymentDueDate = d;
          }),
        ),
      ],
    );

    final needsDueDate = (_paymentOption == PaymentOption.cash &&
            _cashPaymentMode != CashPaymentMode.fullyPaid) ||
        (_paymentOption == PaymentOption.cheque &&
            _chequeStatus != ChequeStatus.cleared);

    final dueDateSection = needsDueDate
        ? PaymentDueDateSection(
            isDark: isDark,
            selectedDate: _selectedDate,
            paymentDueDate: _paymentDueDate,
            customDaysController: _customDaysController,
            onPaymentDueDateChanged: (d) => setState(() {
              _dueDateManuallyEdited = true;
              _paymentDueDate = d;
            }),
          )
        : null;

    if (useExcelRow) {
      Widget ordered(double order, Widget child) => FocusTraversalOrder(
            order: NumericFocusOrder(order),
            child: child,
          );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ROW 1: UNIFORM CHALLAN HEADER & TOTALS (Date, Ch. No, Party, Challan ₹, Disc %, GST, Final ₹)
          LayoutBuilder(
            builder: (context, constraints) {
              final minRowWidth = _hasGst ? 1320.0 : 1020.0;
              final rowWidth = constraints.maxWidth >= minRowWidth
                  ? constraints.maxWidth
                  : minRowWidth;

              final singleLineRow = SizedBox(
                width: rowWidth,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 14, child: ordered(1, dateField)),
                    const SizedBox(width: 8),
                    Expanded(flex: 9, child: ordered(2, challanNoField)),
                    const SizedBox(width: 8),
                    Expanded(flex: _hasGst ? 22 : 26, child: ordered(3, partyAutocomplete)),
                    const SizedBox(width: 8),
                    Expanded(flex: 11, child: ordered(8, challanAmtField)),
                    const SizedBox(width: 8),
                    Expanded(flex: 10, child: ordered(9, discountField)),
                    const SizedBox(width: 8),
                    ..._buildInlineGstAfterDiscount(
                      context: context,
                      isDark: isDark,
                      ordered: ordered,
                    ),
                    const SizedBox(width: 8),
                    Expanded(flex: 11, child: ordered(15, finalAmtField)),
                  ],
                ),
              );

              if (constraints.maxWidth < minRowWidth) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: singleLineRow,
                );
              }
              return singleLineRow;
            },
          ),
          const SizedBox(height: 10),
          // ROW 2: UNIFIED PRODUCTS / ITEMS SECTION (Item #1, #2, #3... ALL IN ONE PLACE)
          _buildUnifiedItemsSection(
            context: context,
            isDark: isDark,
            casingStyle: casingStyle,
            masterDescs: masterDescs,
            descOptions: descOptions,
            useCompact: true,
            designNoField: ordered(4, designNoField),
            descriptionField: ordered(5, descriptionField),
            sizeField: ordered(5.5, sizeField),
            qtyField: ordered(6, qtyField),
            rateField: ordered(7, rateField),
          ),
          const SizedBox(height: 10),
          // ROW 3: SINGLE-LINE COMPACT CONTROLS (GST + PAYMENT + DUE DAYS + NOTES)
          _buildDesktopCompactRow2(
            context: context,
            isDark: isDark,
            casingStyle: casingStyle,
            needsDueDate: needsDueDate,
            ordered: ordered,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(flex: 5, child: dateField),
            const SizedBox(width: 10),
            Expanded(flex: 4, child: challanNoField),
          ],
        ),
        const SizedBox(height: 12),
        partyAutocomplete,
        const SizedBox(height: 12),
        _buildUnifiedItemsSection(
          context: context,
          isDark: isDark,
          casingStyle: casingStyle,
          masterDescs: masterDescs,
          descOptions: descOptions,
          useCompact: false,
          designNoField: designNoField,
          descriptionField: descriptionField,
          sizeField: sizeField,
          qtyField: qtyField,
          rateField: rateField,
        ),
        const SizedBox(height: 12),
        if (isMobile) ...[
          challanAmtField,
          const SizedBox(height: 10),
          discountField,
          const SizedBox(height: 10),
          gstSection,
          const SizedBox(height: 10),
          finalAmtField,
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: challanAmtField),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: discountField),
              const SizedBox(width: 10),
              Expanded(flex: 3, child: finalAmtField),
            ],
          ),
          const SizedBox(height: 12),
          gstSection,
        ],
        const SizedBox(height: 14),
        notesField,
        const SizedBox(height: 16),
        paymentSection,
        if (dueDateSection != null) ...[
          const SizedBox(height: 14),
          dueDateSection,
        ],
      ],
    );
  }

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
                        setState(() => _paymentOption = s.first),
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
                        setState(() {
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
                          onChanged: (_) => setState(() {}),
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
                      onPaymentDueDateChanged: (d) => setState(() {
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
                        if (d != null) setState(() => _chequeDate = d);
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
                        if (s != null) setState(() => _chequeStatus = s);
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
                if (q.isEmpty) return _gstPrefixes;
                return _gstPrefixes
                    .where((p) => p.startsWith(q) || q.startsWith(p));
              },
              onSelected: _selectPrefix,
              fieldViewBuilder: (ctx, ctrl, node, onEditingComplete) {
                _gstBillTextController = ctrl;
                _gstAutocompleteFocusNode = node;
                _gstOnEditingComplete = onEditingComplete;
                return TextFormField(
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
                      setState(() {});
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
              onChanged: (_) => setState(() => _recalculateGst()),
            ),
          ),
        ),
        const SizedBox(width: 6),
        ordered(
          14,
          SizedBox(
            width: 88,
            child: TextFormField(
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

  Widget _buildUnifiedItemsSection({
    required BuildContext context,
    required bool isDark,
    required TextCasingStyle casingStyle,
    required List<String> masterDescs,
    required List<String> descOptions,
    required bool useCompact,
    required Widget designNoField,
    required Widget descriptionField,
    required Widget sizeField,
    required Widget qtyField,
    required Widget rateField,
  }) {
    final descProvider = context.read<ChallanProvider>();
    const pad = EdgeInsets.symmetric(horizontal: 9, vertical: 10);
    const lbl = TextStyle(fontSize: 12);
    const flt = TextStyle(fontSize: 11);
    final totalCount = 1 + _extraItems.length;

    final primaryAmountField = TextFormField(
      controller: _primaryItemAmountController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      style: TextStyle(fontSize: useCompact ? 12.5 : 13, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: useCompact ? 'Amount ₹' : 'Item Amount (₹)',
        isDense: true,
        labelStyle: useCompact ? lbl : null,
        floatingLabelStyle: useCompact ? flt : null,
        contentPadding: useCompact ? pad : null,
        hintText: '0',
      ),
      onChanged: (v) {
        if (_extraItems.isEmpty) {
          if (_challanAmountController.text != v) {
            _challanAmountController.text = v;
          }
          _onChallanAmountChanged(v);
        } else {
          _recalculateMultiItemTotal();
        }
      },
    );

    Widget buildItem1Row() {
      final indexBadge = Container(
        width: 28,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '#1',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      );
      final deleteBtn = SizedBox(
        width: 34,
        child: IconButton(
          tooltip: _extraItems.isEmpty ? 'Clear Item #1' : 'Remove Item #1',
          padding: EdgeInsets.zero,
          icon: Icon(
            _extraItems.isEmpty
                ? Icons.backspace_outlined
                : Icons.delete_outline_rounded,
            size: 18,
            color: _extraItems.isEmpty
                ? AppColors.mutedBodyText(context, alpha: 0.7)
                : Theme.of(context).colorScheme.error,
          ),
          onPressed: _removePrimaryItem,
        ),
      );

      if (useCompact) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            indexBadge,
            const SizedBox(width: 8),
            Expanded(flex: 11, child: designNoField),
            const SizedBox(width: 8),
            Expanded(flex: 17, child: descriptionField),
            const SizedBox(width: 8),
            Expanded(flex: 13, child: sizeField),
            const SizedBox(width: 8),
            Expanded(flex: 7, child: qtyField),
            const SizedBox(width: 8),
            Expanded(flex: 10, child: rateField),
            const SizedBox(width: 8),
            Expanded(flex: 11, child: primaryAmountField),
            const SizedBox(width: 4),
            deleteBtn,
          ],
        );
      }

      return Column(
        children: [
          Row(
            children: [
              indexBadge,
              const SizedBox(width: 8),
              Expanded(flex: 2, child: designNoField),
              const SizedBox(width: 8),
              Expanded(flex: 3, child: descriptionField),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: sizeField),
              deleteBtn,
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: qtyField),
              const SizedBox(width: 8),
              Expanded(child: rateField),
              const SizedBox(width: 8),
              Expanded(child: primaryAmountField),
            ],
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _extraItems.isNotEmpty
              ? AppColors.primary.withValues(alpha: 0.35)
              : AppColors.dividerLine(context, alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2_outlined, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'PRODUCTS / ITEMS ($totalCount ${totalCount == 1 ? 'Item' : 'Items'} • Auto-synced to Challan ₹)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.3,
                    color: AppColors.primary,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _addExtraItem,
                icon: const Icon(Icons.add_rounded, size: 15),
                label: Text(
                  'Add Item (${AppShortcuts.primaryModifierLabel}+I)',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary.withValues(alpha: 0.45)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          buildItem1Row(),
          for (int i = 0; i < _extraItems.length; i++) ...[
            const SizedBox(height: 8),
            _buildExtraItemRow(
              index: i,
              item: _extraItems[i],
              isDark: isDark,
              casingStyle: casingStyle,
              masterDescs: masterDescs,
              descOptions: descOptions,
              descProvider: descProvider,
              useCompact: useCompact,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExtraItemRow({
    required int index,
    required _ExtraLineItemControllers item,
    required bool isDark,
    required TextCasingStyle casingStyle,
    required List<String> masterDescs,
    required List<String> descOptions,
    required ChallanProvider descProvider,
    required bool useCompact,
  }) {
    const pad = EdgeInsets.symmetric(horizontal: 9, vertical: 10);
    const lbl = TextStyle(fontSize: 12);
    const flt = TextStyle(fontSize: 11);

    final indexBadge = Container(
      width: 28,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '#${index + 2}',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
    );

    final designField = FocusTraversalOrder(
      order: NumericFocusOrder(7.01 + index * 0.05),
      child: TextFormField(
        controller: item.designNoController,
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        style: TextStyle(fontSize: useCompact ? 12.5 : 13),
        inputFormatters: const [
          DynamicCaseTextInputFormatter(TextCasingStyle.uppercase),
        ],
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: useCompact ? 'Design' : 'Design No.',
          isDense: true,
          labelStyle: useCompact ? lbl : null,
          floatingLabelStyle: useCompact ? flt : null,
          contentPadding: useCompact ? pad : null,
          hintText: 'D-101',
        ),
      ),
    );

    final descField = Autocomplete<String>(
      initialValue: TextEditingValue(text: item.descriptionController.text),
      optionsBuilder: (TextEditingValue textVal) {
        final q = textVal.text.trim().toUpperCase();
        if (q.isEmpty) return masterDescs;
        return masterDescs.where((d) => d.toUpperCase().contains(q));
      },
      onSelected: (String selection) {
        final formatted = casingStyle.apply(selection);
        item.descriptionController.text = formatted;
        if (item.descTextController != null) {
          item.descTextController!.value = TextEditingValue(
            text: formatted,
            selection: TextSelection.collapsed(offset: formatted.length),
          );
        }
      },
      fieldViewBuilder: (ctx, textCtrl, focusNode, onFieldSubmitted) {
        item.descTextController = textCtrl;
        return FocusTraversalOrder(
          order: NumericFocusOrder(7.02 + index * 0.05),
          child: TextFormField(
            controller: textCtrl,
            focusNode: focusNode,
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (_) {
              onFieldSubmitted();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) FocusScope.of(context).nextFocus();
              });
            },
            style: const TextStyle(fontSize: 12.5),
            inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
            onChanged: (v) => item.descriptionController.text = v,
            decoration: InputDecoration(
              labelText: 'Description',
              isDense: true,
              labelStyle: lbl,
              floatingLabelStyle: flt,
              contentPadding: pad,
              hintText: 'TOP',
            ),
          ),
        );
      },
    );

    final sizeField = Autocomplete<String>(
      initialValue: TextEditingValue(text: item.sizeController.text),
      optionsBuilder: (TextEditingValue textVal) {
        final q = textVal.text.trim().toUpperCase();
        final sizes = descProvider.challanSizes;
        if (q.isEmpty) return sizes;
        final out = <String>[];
        final numMatch = RegExp(r'^(\d+)').firstMatch(q);
        if (numMatch != null) {
          final start = int.tryParse(numMatch.group(1)!) ?? 0;
          for (final s in sizes) {
            final n = int.tryParse(s.trim());
            if (n != null && n > start) out.add('$start TO $n');
          }
        }
        for (final s in sizes) {
          if (s.toUpperCase().contains(q) && !out.contains(s)) out.add(s);
        }
        return out;
      },
      onSelected: (String selection) {
        final formatted = casingStyle.apply(selection);
        item.sizeController.text = formatted;
        if (item.sizeTextController != null) {
          item.sizeTextController!.value = TextEditingValue(
            text: formatted,
            selection: TextSelection.collapsed(offset: formatted.length),
          );
        }
      },
      fieldViewBuilder: (ctx, textCtrl, focusNode, onFieldSubmitted) {
        item.sizeTextController = textCtrl;
        return FocusTraversalOrder(
          order: NumericFocusOrder(7.025 + index * 0.05),
          child: TextFormField(
            controller: textCtrl,
            focusNode: focusNode,
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (_) {
              onFieldSubmitted();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) FocusScope.of(context).nextFocus();
              });
            },
            style: const TextStyle(fontSize: 12.5),
            inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
            onChanged: (v) => item.sizeController.text = v,
            decoration: InputDecoration(
              labelText: 'Size',
              isDense: true,
              labelStyle: lbl,
              floatingLabelStyle: flt,
              contentPadding: pad,
              hintText: '24 TO 36',
              suffixIcon: IconButton(
                tooltip: 'Pick Multi-Size',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: Icon(Icons.checklist_rtl_rounded, size: 15, color: AppColors.primary),
                onPressed: () async {
                  final picked = await DescriptionMultiSizeDialog.show(
                    context,
                    descriptions: descProvider.challanDescriptions,
                    sizes: descProvider.challanSizes,
                    initialText: combineDescriptionAndSize(
                      item.descriptionController.text,
                      item.sizeController.text,
                    ),
                  );
                  if (picked != null && mounted) {
                    final split = splitDescriptionAndSize(picked);
                    final dFmt = casingStyle.apply(split.description);
                    final sFmt = casingStyle.apply(split.size);
                    item.descriptionController.text = dFmt;
                    item.descTextController?.value = TextEditingValue(
                      text: dFmt,
                      selection: TextSelection.collapsed(offset: dFmt.length),
                    );
                    item.sizeController.text = sFmt;
                    textCtrl.value = TextEditingValue(
                      text: sFmt,
                      selection: TextSelection.collapsed(offset: sFmt.length),
                    );
                  }
                },
              ),
            ),
          ),
        );
      },
    );

    final qtyField = FocusTraversalOrder(
      order: NumericFocusOrder(7.03 + index * 0.05),
      child: TextFormField(
        controller: item.qtyController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        style: const TextStyle(fontSize: 12.5),
        decoration: const InputDecoration(
          labelText: 'Qty',
          isDense: true,
          labelStyle: lbl,
          floatingLabelStyle: flt,
          contentPadding: pad,
        ),
        onChanged: (_) => _onExtraItemQtyOrRateChanged(item),
      ),
    );

    final rateField = FocusTraversalOrder(
      order: NumericFocusOrder(7.04 + index * 0.05),
      child: TextFormField(
        controller: item.rateController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        style: const TextStyle(fontSize: 12.5),
        decoration: const InputDecoration(
          labelText: 'Rate ₹',
          isDense: true,
          labelStyle: lbl,
          floatingLabelStyle: flt,
          contentPadding: pad,
        ),
        onChanged: (_) => _onExtraItemQtyOrRateChanged(item),
      ),
    );

    final amtField = FocusTraversalOrder(
      order: NumericFocusOrder(7.05 + index * 0.05),
      child: TextFormField(
        controller: item.amountController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        style: TextStyle(fontSize: useCompact ? 12.5 : 13, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          labelText: useCompact ? 'Amount ₹' : 'Item Amount (₹)',
          isDense: true,
          labelStyle: useCompact ? lbl : null,
          floatingLabelStyle: useCompact ? flt : null,
          contentPadding: useCompact ? pad : null,
          hintText: '0',
        ),
        onChanged: (_) => _recalculateMultiItemTotal(),
      ),
    );

    final removeBtn = SizedBox(
      width: 34,
      child: IconButton(
        tooltip: 'Remove Item #${index + 2}',
        padding: EdgeInsets.zero,
        icon: Icon(
          Icons.delete_outline_rounded,
          size: 18,
          color: Theme.of(context).colorScheme.error,
        ),
        onPressed: () => _removeExtraItem(index),
      ),
    );

    if (useCompact) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          indexBadge,
          const SizedBox(width: 8),
          Expanded(flex: 11, child: designField),
          const SizedBox(width: 8),
          Expanded(flex: 17, child: descField),
          const SizedBox(width: 8),
          Expanded(flex: 13, child: sizeField),
          const SizedBox(width: 8),
          Expanded(flex: 7, child: qtyField),
          const SizedBox(width: 8),
          Expanded(flex: 10, child: rateField),
          const SizedBox(width: 8),
          Expanded(flex: 11, child: amtField),
          const SizedBox(width: 4),
          removeBtn,
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            indexBadge,
            const SizedBox(width: 8),
            Expanded(flex: 2, child: designField),
            const SizedBox(width: 8),
            Expanded(flex: 3, child: descField),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: sizeField),
            removeBtn,
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: qtyField),
            const SizedBox(width: 8),
            Expanded(child: rateField),
            const SizedBox(width: 8),
            Expanded(child: amtField),
          ],
        ),
      ],
    );
  }
}

class _ExtraLineItemControllers {
  final TextEditingController designNoController;
  final TextEditingController descriptionController;
  final TextEditingController sizeController;
  final TextEditingController qtyController;
  final TextEditingController rateController;
  final TextEditingController amountController;
  TextEditingController? descTextController;
  TextEditingController? sizeTextController;
  String? lastAutoAmount;

  _ExtraLineItemControllers({
    String designNo = '',
    String description = '',
    String size = '',
    String qty = '',
    String rate = '',
    String amount = '',
  })  : designNoController = TextEditingController(text: designNo),
        descriptionController = TextEditingController(text: description),
        sizeController = TextEditingController(text: size),
        qtyController = TextEditingController(text: qty),
        rateController = TextEditingController(text: rate),
        amountController = TextEditingController(text: amount);

  factory _ExtraLineItemControllers.fromItem(
    ChallanLineItem item,
    String Function(double) formatClean,
  ) {
    final split = splitDescriptionAndSize(item.description);
    return _ExtraLineItemControllers(
      designNo: item.designNo,
      description: split.description,
      size: split.size,
      qty: item.qty > 0 ? formatClean(item.qty) : '',
      rate: item.rate > 0 ? formatClean(item.rate) : '',
      amount: item.amount > 0 ? formatClean(item.amount) : '',
    );
  }

  void dispose() {
    designNoController.dispose();
    descriptionController.dispose();
    sizeController.dispose();
    qtyController.dispose();
    rateController.dispose();
    amountController.dispose();
  }
}
