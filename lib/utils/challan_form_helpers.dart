import 'package:flutter/material.dart';
import '../models/challan_entry.dart';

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

/// Holds controllers and auto-calc state for an extra product line item
/// inside [AddEditChallanDialog].
class ExtraLineItemControllers {
  final TextEditingController designNoController;
  final TextEditingController descriptionController;
  final TextEditingController sizeController;
  final TextEditingController qtyController;
  final TextEditingController rateController;
  final TextEditingController amountController;
  TextEditingController? descTextController;
  TextEditingController? sizeTextController;
  String? lastAutoAmount;

  ExtraLineItemControllers({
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

  factory ExtraLineItemControllers.fromItem(
    ChallanLineItem item,
    String Function(double) formatClean,
  ) {
    final split = splitDescriptionAndSize(item.description);
    return ExtraLineItemControllers(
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

