import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../utils/app_shortcuts.dart';
import '../utils/challan_form_helpers.dart';
import '../utils/formatters.dart';
import '../utils/invoice_calculator.dart';
import 'add_edit_party_dialog.dart';
import 'challan_form/challan_gst_section.dart';
import 'challan_form/challan_party_autocomplete.dart';
import 'challan_form/challan_payment_section.dart';
import 'common/app_ui.dart';
import 'password_confirmation_dialog.dart';
import '../widgets/app_snack_bar.dart';

export '../utils/challan_form_helpers.dart'
    show combineDescriptionAndSize, splitDescriptionAndSize;
export 'challan_form/challan_payment_section.dart' show CashPaymentMode;

part 'add_edit_challan_form_part.dart';
part 'add_edit_challan_controls_part.dart';
part 'add_edit_challan_items_part.dart';
part 'add_edit_challan_save_part.dart';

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
  final List<ExtraLineItemControllers> _extraItems = [];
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
        _extraItems.add(ExtraLineItemControllers.fromItem(item, _formatCleanAmount));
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

  double _roundHalfUp(double value) => InvoiceCalculator.roundHalfUp(value);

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
        ExtraLineItemControllers(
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
        _sizeController.clear();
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
      _sizeController.text = next.sizeController.text;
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

  void _onExtraItemQtyOrRateChanged(ExtraLineItemControllers item) {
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
      _sizeController.clear();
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

  void _updateState(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) => _buildDialog(context);
}
