import 'package:flutter/material.dart';
import '../models/party.dart';
import '../theme/app_theme.dart';
import '../utils/challan_text_parser.dart';
import '../utils/formatters.dart';

enum ScannedReviewAction { applyToForm, saveDirectly }

class ScannedChallanReviewResult {
  final ParsedChallanData verifiedData;
  final ScannedReviewAction action;

  const ScannedChallanReviewResult({
    required this.verifiedData,
    required this.action,
  });
}

/// Interactive verification dialog shown right after OCR scans a challan/bill
/// so the user can review and edit every extracted field before applying/adding.
class ScannedChallanReviewDialog extends StatefulWidget {
  final ParsedChallanData initialData;
  final List<Party> parties;

  const ScannedChallanReviewDialog({
    super.key,
    required this.initialData,
    required this.parties,
  });

  @override
  State<ScannedChallanReviewDialog> createState() =>
      _ScannedChallanReviewDialogState();
}

class _ScannedChallanReviewDialogState
    extends State<ScannedChallanReviewDialog> {
  late DateTime _date;
  late final TextEditingController _challanNoController;
  late final TextEditingController _partyNameController;
  late final TextEditingController _amountController;
  late final TextEditingController _designNoController;
  late final TextEditingController _gstBillNoController;
  late final TextEditingController _gstAmountController;
  late bool _hasGst;
  bool _showRawText = false;

  Party? _matchedParty;

  @override
  void initState() {
    super.initState();
    final d = widget.initialData;
    _date = d.date ?? DateTime.now();
    _challanNoController = TextEditingController(text: d.challanNo ?? '');
    _partyNameController = TextEditingController(text: d.partyName ?? '');
    _amountController = TextEditingController(
      text: d.challanAmount != null && d.challanAmount! > 0
          ? (d.challanAmount! % 1 == 0
              ? d.challanAmount!.toStringAsFixed(0)
              : d.challanAmount!.toStringAsFixed(2))
          : '',
    );
    _designNoController = TextEditingController(text: d.designNo ?? '');
    _gstBillNoController = TextEditingController(text: d.gstBillNo ?? '');
    _gstAmountController = TextEditingController(
      text: d.gstAmount != null && d.gstAmount! > 0
          ? (d.gstAmount! % 1 == 0
              ? d.gstAmount!.toStringAsFixed(0)
              : d.gstAmount!.toStringAsFixed(2))
          : '',
    );
    _hasGst = d.hasGst;
    _matchedParty = d.matchedParty;
    _partyNameController.addListener(_syncMatchedParty);
  }

  void _syncMatchedParty() {
    final typed = _partyNameController.text.trim().toLowerCase();
    final found = widget.parties.cast<Party?>().firstWhere(
      (p) => !p!.isDeleted && p.name.trim().toLowerCase() == typed,
      orElse: () => null,
    );
    if (found?.id != _matchedParty?.id) {
      setState(() => _matchedParty = found);
    }
  }

  @override
  void dispose() {
    _partyNameController.removeListener(_syncMatchedParty);
    _challanNoController.dispose();
    _partyNameController.dispose();
    _amountController.dispose();
    _designNoController.dispose();
    _gstBillNoController.dispose();
    _gstAmountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  void _submit(ScannedReviewAction action) {
    final partyText = _partyNameController.text.trim();
    final challanNo = _challanNoController.text.trim();
    final challanAmt = double.tryParse(_amountController.text.trim());
    final gstAmt = double.tryParse(_gstAmountController.text.trim());

    final verified = ParsedChallanData(
      date: _date,
      challanNo: challanNo.isEmpty ? null : challanNo,
      matchedParty: _matchedParty,
      partyName: partyText.isEmpty ? null : partyText,
      challanAmount: challanAmt,
      gstBillNo: _hasGst && _gstBillNoController.text.trim().isNotEmpty
          ? _gstBillNoController.text.trim()
          : null,
      gstAmount: _hasGst ? gstAmt : null,
      gstPercentage: widget.initialData.gstPercentage,
      hasGst: _hasGst,
      designNo: _designNoController.text.trim().isEmpty
          ? null
          : _designNoController.text.trim(),
      rawText: widget.initialData.rawText,
    );

    Navigator.of(context).pop(
      ScannedChallanReviewResult(verifiedData: verified, action: action),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final partyNameTyped = _partyNameController.text.trim();
    final isExistingParty = _matchedParty != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.verified_outlined, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Verify Scanned Challan / Bill',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Check or edit the scanned details below before adding.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                ),
              ),
              const Divider(height: 20),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: _pickDate,
                              borderRadius: BorderRadius.circular(10),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Date',
                                  prefixIcon: Icon(Icons.calendar_today, size: 18),
                                ),
                                child: Text(
                                  Formatters.date(_date),
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _challanNoController,
                              decoration: const InputDecoration(
                                labelText: 'Challan No',
                                prefixIcon: Icon(Icons.tag, size: 18),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Autocomplete<Party>(
                        initialValue: TextEditingValue(text: _partyNameController.text),
                        displayStringForOption: (p) => p.name,
                        optionsBuilder: (value) {
                          final q = value.text.trim().toLowerCase();
                          if (q.isEmpty) return widget.parties.where((p) => !p.isDeleted);
                          return widget.parties.where(
                            (p) => !p.isDeleted && p.name.toLowerCase().contains(q),
                          );
                        },
                        onSelected: (party) {
                          _partyNameController.text = party.name;
                          setState(() => _matchedParty = party);
                        },
                        fieldViewBuilder: (ctx, controller, focusNode, onSubmitted) {
                          if (controller.text != _partyNameController.text) {
                            controller.text = _partyNameController.text;
                            controller.selection = TextSelection.collapsed(
                              offset: controller.text.length,
                            );
                          }
                          return TextField(
                            controller: controller,
                            focusNode: focusNode,
                            onChanged: (v) => _partyNameController.text = v,
                            decoration: InputDecoration(
                              labelText: 'Party / Supplier Name',
                              prefixIcon: const Icon(Icons.business_outlined, size: 18),
                              suffixIcon: partyNameTyped.isEmpty
                                  ? null
                                  : Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: Chip(
                                        visualDensity: VisualDensity.compact,
                                        backgroundColor: isExistingParty
                                            ? AppColors.successBgLight
                                            : AppColors.pendingBgLight,
                                        label: Text(
                                          isExistingParty ? 'Existing' : 'New Party',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: isExistingParty
                                                ? AppColors.successText
                                                : AppColors.pendingText,
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _amountController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Challan Amount (₹)',
                                prefixIcon: Icon(Icons.currency_rupee, size: 18),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _designNoController,
                              decoration: const InputDecoration(
                                labelText: 'Design No (Optional)',
                                prefixIcon: Icon(Icons.style_outlined, size: 18),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Apply GST Bill',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                        value: _hasGst,
                        onChanged: (v) => setState(() => _hasGst = v),
                      ),
                      if (_hasGst) ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _gstBillNoController,
                                decoration: const InputDecoration(
                                  labelText: 'GST Bill / Invoice No',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _gstAmountController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'GST Amount (₹)',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextButton.icon(
                        onPressed: () => setState(() => _showRawText = !_showRawText),
                        icon: Icon(
                          _showRawText ? Icons.expand_less : Icons.expand_more,
                          size: 18,
                        ),
                        label: Text(_showRawText ? 'Hide Raw Scanned Text' : 'View Raw Scanned Text'),
                      ),
                      if (_showRawText)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.black26 : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
                            ),
                          ),
                          child: SelectableText(
                            widget.initialData.rawText.trim().isEmpty
                                ? '(No text recognized)'
                                : widget.initialData.rawText.trim(),
                            style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 20),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  OutlinedButton(
                    onPressed: () => _submit(ScannedReviewAction.applyToForm),
                    child: const Text('Edit More in Form'),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _submit(ScannedReviewAction.saveDirectly),
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Verify & Add'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

