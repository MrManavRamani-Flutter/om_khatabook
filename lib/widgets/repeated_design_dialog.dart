import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/party.dart';
import '../models/repeated_design.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../utils/app_shortcuts.dart';
import 'app_snack_bar.dart';
import 'common/app_ui.dart';

class RepeatedDesignDialog extends StatefulWidget {
  final RepeatedDesign? designToEdit;

  const RepeatedDesignDialog({super.key, this.designToEdit});

  @override
  State<RepeatedDesignDialog> createState() => _RepeatedDesignDialogState();
}

class _RepeatedDesignDialogState extends State<RepeatedDesignDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _partyCtrl;
  late final TextEditingController _designNoCtrl;
  late final TextEditingController _sizeCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _rateCtrl;
  late final FocusNode _partyFocusNode;
  String? _selectedPartyId;

  @override
  void initState() {
    super.initState();
    final d = widget.designToEdit;
    _selectedPartyId = d?.partyId;
    _partyCtrl = TextEditingController(text: d?.partyName ?? '');
    _designNoCtrl = TextEditingController(text: d?.designNo ?? '');
    _sizeCtrl = TextEditingController(text: d?.size ?? '');
    _descCtrl = TextEditingController(text: d?.description ?? '');
    _rateCtrl = TextEditingController(
      text: d != null
          ? (d.fixedRate % 1 == 0
              ? d.fixedRate.toStringAsFixed(0)
              : d.fixedRate.toStringAsFixed(2))
          : '',
    );
    _partyFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _partyFocusNode.dispose();
    _partyCtrl.dispose();
    _designNoCtrl.dispose();
    _sizeCtrl.dispose();
    _descCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  Future<void> _save({required bool addNext}) async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<ChallanProvider>();
    final partyName = _partyCtrl.text.trim();
    final designNo = _designNoCtrl.text.trim();
    final size = _sizeCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    final rate = double.tryParse(_rateCtrl.text.replaceAll(',', '').trim()) ?? 0.0;

    if (rate <= 0) {
      AppSnackBar.show(
        context,
        message: 'Fixed Rate must be greater than 0',
        backgroundColor: AppColors.warningText,
      );
      return;
    }

    // Resolve or auto-register Party
    var party = provider.parties
        .where((p) =>
            (_selectedPartyId != null && p.id == _selectedPartyId) ||
            p.name.trim().toLowerCase() == partyName.toLowerCase())
        .firstOrNull;
    party ??= await provider.addParty(name: partyName);

    final isEdit = widget.designToEdit != null;
    if (isEdit) {
      final ok = await provider.updateRepeatedDesign(
        widget.designToEdit!.copyWith(
          partyId: party.id,
          partyName: party.name,
          designNo: designNo,
          size: size,
          description: desc,
          fixedRate: rate,
        ),
      );
      if (!mounted) return;
      if (!ok) {
        AppSnackBar.show(
          context,
          message: 'Duplicate: same Party + Design No. + Size already exists!',
          backgroundColor: AppColors.warningText,
        );
        return;
      }
      AppSnackBar.show(context, message: 'Repeated Design updated');
      Navigator.of(context).pop(true);
      return;
    }

    final added = await provider.addRepeatedDesign(
      partyId: party.id,
      partyName: party.name,
      designNo: designNo,
      size: size,
      description: desc,
      fixedRate: rate,
    );
    if (!mounted) return;
    if (added == null) {
      AppSnackBar.show(
        context,
        message: 'Duplicate: same Party + Design No. + Size already exists!',
        backgroundColor: AppColors.warningText,
      );
      return;
    }

    AppSnackBar.show(context, message: 'Repeated Design saved');
    if (addNext) {
      _designNoCtrl.clear();
      _sizeCtrl.clear();
      _descCtrl.clear();
      _rateCtrl.clear();
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final parties = provider.parties;
    final isEdit = widget.designToEdit != null;

    return FocusScope(
      autofocus: true,
      child: CallbackShortcuts(
        bindings: {
          ...AppShortcuts.bothModifiers(
            LogicalKeyboardKey.keyS,
            () => _save(addNext: false),
          ),
          if (!isEdit)
            ...AppShortcuts.bothModifiers(
              LogicalKeyboardKey.keyS,
              () => _save(addNext: true),
              shift: true,
            ),
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
        },
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              Icon(Icons.design_services_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                isEdit ? 'Edit Repeated Design' : 'Add Party Repeated Design',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RawAutocomplete<Party>(
                    textEditingController: _partyCtrl,
                    focusNode: _partyFocusNode,
                    displayStringForOption: (p) => p.name,
                    optionsBuilder: (val) {
                      final q = val.text.trim().toLowerCase();
                      if (q.isEmpty) return parties.take(25);
                      return parties.where((p) => p.name.toLowerCase().contains(q));
                    },
                    onSelected: (p) {
                      setState(() {
                        _selectedPartyId = p.id;
                        _partyCtrl.text = p.name;
                      });
                    },
                    fieldViewBuilder: (ctx, ctrl, focus, onSub) => TextFormField(
                      controller: ctrl,
                      focusNode: focus,
                      textInputAction: TextInputAction.next,
                      onFieldSubmitted: (_) => onSub(),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Party required' : null,
                      decoration: const InputDecoration(
                        labelText: 'Party Name *',
                        isDense: true,
                      ),
                    ),
                    optionsViewBuilder: (ctx, onSel, opts) {
                      final hi = AutocompleteHighlightedOption.of(ctx);
                      return Align(
                        alignment: Alignment.topLeft,
                        child: Material(
                          elevation: 6,
                          borderRadius: BorderRadius.circular(8),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 220),
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (int i = 0; i < opts.length; i++)
                                    Builder(
                                      builder: (_) {
                                        final p = opts.elementAt(i);
                                        return ListTile(
                                          dense: true,
                                          tileColor: i == hi
                                              ? AppColors.primary.withValues(alpha: 0.16)
                                              : null,
                                          title: Text(p.name, style: const TextStyle(fontSize: 12.5)),
                                          onTap: () => onSel(p),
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
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _designNoCtrl,
                          textInputAction: TextInputAction.next,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Design No. required'
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Design No. *',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _sizeCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Size (Optional)',
                            hintText: 'e.g. 18 to 40',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _rateCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textInputAction: TextInputAction.next,
                          validator: (v) {
                            final n = double.tryParse((v ?? '').replaceAll(',', '').trim()) ?? 0;
                            return n <= 0 ? 'Rate > 0' : null;
                          },
                          decoration: const InputDecoration(
                            labelText: 'Fixed Rate (₹) *',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descCtrl,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _save(addNext: false),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Description required'
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Description *',
                      hintText: 'e.g. Embroidery / Sequence Work',
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            if (!isEdit)
              AppSecondaryButton(
                label: 'Save & Next',
                icon: Icons.add_circle_outline,
                onPressed: () => _save(addNext: true),
              ),
            AppPrimaryButton(
              label: isEdit ? 'Update Design' : 'Save Design',
              icon: Icons.check_circle_outline,
              onPressed: () => _save(addNext: false),
            ),
          ],
        ),
      ),
    );
  }
}
