import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../constants/app_strings.dart';
import '../../models/cash_book_entry.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/app_shortcuts.dart';
import '../../utils/formatters.dart';
import '../common/app_ui.dart';
import '../password_confirmation_dialog.dart';
import '../../widgets/app_snack_bar.dart';

/// Reusable Add / Edit dialog for Cash Book (Green Cash In / Red Cash Out)
/// with full Windows (Ctrl) & macOS (Cmd) shortcuts.
class CashBookEntryDialog extends StatefulWidget {
  final CashBookType initialType;
  final CashBookEntry? entryToEdit;
  final String? initialSection;

  const CashBookEntryDialog({
    super.key,
    required this.initialType,
    this.entryToEdit,
    this.initialSection,
  });

  static Future<void> show(
    BuildContext context, {
    required CashBookType initialType,
    CashBookEntry? entryToEdit,
    String? initialSection,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CashBookEntryDialog(
        initialType: initialType,
        entryToEdit: entryToEdit,
        initialSection: initialSection,
      ),
    );
  }

  @override
  State<CashBookEntryDialog> createState() => _CashBookEntryDialogState();
}

class _CashBookEntryDialogState extends State<CashBookEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  late CashBookType _type;
  late DateTime _selectedDate;
  late String _selectedSection;
  late final TextEditingController _descController;
  late final TextEditingController _amtController;
  late final TextEditingController _notesController;
  final _descFocusNode = FocusNode();

  bool get _isEdit => widget.entryToEdit != null;

  @override
  void initState() {
    super.initState();
    final e = widget.entryToEdit;
    _type = e?.type ?? widget.initialType;
    _selectedDate = e?.date ?? DateTime.now();
    _selectedSection = e?.effectiveSection ??
        (widget.initialSection?.trim().isNotEmpty == true
            ? widget.initialSection!.trim()
            : CashBookEntry.defaultSection);
    _descController = TextEditingController(text: e?.description ?? '');
    _amtController = TextEditingController(
      text: e != null
          ? (e.amount % 1 == 0 ? e.amount.toStringAsFixed(0) : e.amount.toStringAsFixed(2))
          : '',
    );
    _notesController = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _descController.dispose();
    _amtController.dispose();
    _notesController.dispose();
    _descFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit({bool addNext = false}) async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<ChallanProvider>();
    final desc = provider.formatCasedText(_descController.text.trim());
    final amt = double.tryParse(_amtController.text.trim()) ?? 0.0;
    final notes = _notesController.text.trim();
    final isIn = _type == CashBookType.cashIn;
    final accentColor = isIn ? AppColors.cashInGreen : AppColors.warningAccent;

    if (_isEdit) {
      final confirmed = await promptPasswordConfirmation(
        context,
        title: 'Confirm Update Entry',
        message: 'Enter password to confirm updating "$desc" (${Formatters.currency(amt)}).',
        actionLabel: AppStrings.saveChanges,
        icon: Icons.edit,
        iconColor: accentColor,
      );
      if (!confirmed || !mounted) return;

      await provider.updateCashBookEntry(
        widget.entryToEdit!.copyWith(
          type: _type,
          date: _selectedDate,
          description: desc,
          amount: amt,
          notes: notes,
          sectionName: _selectedSection,
        ),
      );
      if (mounted) Navigator.of(context).pop();
      return;
    }

    await provider.addCashBookEntry(
      CashBookEntry(
        id: 'cb_${const Uuid().v4()}',
        type: _type,
        date: _selectedDate,
        description: desc,
        amount: amt,
        notes: notes,
        sectionName: _selectedSection,
        createdAt: DateTime.now(),
      ),
    );
    if (!mounted) return;

    if (addNext) {
      _descController.clear();
      _amtController.clear();
      _notesController.clear();
      _descFocusNode.requestFocus();
      AppSnackBar.showRaw(context, 
        SnackBar(
          content: Text('Saved "$desc" (${Formatters.currency(amt)}). Ready for next entry.'),
          backgroundColor: accentColor,
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  Widget _buildDateField() => AppDateInputField(
        labelText: 'Date (DD/MM/YYYY) *',
        selectedDate: _selectedDate,
        onDateChanged: (d) {
          if (d != null) setState(() => _selectedDate = d);
        },
      );

  Widget _buildDescField(bool isIn) => TextFormField(
        controller: _descController,
        focusNode: _descFocusNode,
        autofocus: true,
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
        decoration: InputDecoration(
          labelText: 'Description *',
          hintText: isIn ? 'e.g. Het, Cash Received' : 'e.g. Tea, Namkin, Auto',
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );

  Widget _buildAmtField() => TextFormField(
        controller: _amtController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        validator: (v) {
          if (v == null || v.trim().isEmpty) return 'Required';
          final n = double.tryParse(v.trim());
          if (n == null || n <= 0) return 'Must be > 0';
          return null;
        },
        decoration: InputDecoration(
          labelText: 'Amount (₹) *',
          hintText: '0.00',
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );

  Widget _buildNotesField() => TextFormField(
        controller: _notesController,
        validator: (_) => null,
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: 'Notes (Optional)',
          hintText: 'Extra details...',
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final sections = context.read<ChallanProvider>().cashBookSections;
    if (!sections.contains(_selectedSection) && sections.isNotEmpty) {
      _selectedSection = sections.first;
    }
    final isIn = _type == CashBookType.cashIn;
    final accentColor = isIn ? AppColors.cashInGreen : AppColors.warningAccent;
    final isDesktop = MediaQuery.of(context).size.width >= 820;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop(),
        ...AppShortcuts.bothModifiers(LogicalKeyboardKey.keyS, () => _submit()),
        if (!_isEdit)
          ...AppShortcuts.bothModifiers(
            LogicalKeyboardKey.keyS,
            () => _submit(addNext: true),
            shift: true,
          ),
        ...AppShortcuts.bothModifiers(LogicalKeyboardKey.enter, () => _submit()),
        const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () =>
            setState(() => _type = CashBookType.cashIn),
        const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
            setState(() => _type = CashBookType.cashOut),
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
                Icon(
                  isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                  color: accentColor,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Text(
                  _isEdit
                      ? 'Edit Cash Book Entry'
                      : (isIn ? 'Add Cash In (Green)' : 'Add Cash Out (Red)'),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: AppCard(
                  padding: const EdgeInsets.all(20),
                  child: FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SegmentedButton<CashBookType>(
                                segments: const [
                                  ButtonSegment(
                                    value: CashBookType.cashIn,
                                    label: Text('Cash In (Green)'),
                                    icon: Icon(Icons.add_circle_outline, size: 16),
                                  ),
                                  ButtonSegment(
                                    value: CashBookType.cashOut,
                                    label: Text('Cash Out (Red)'),
                                    icon: Icon(Icons.remove_circle_outline, size: 16),
                                  ),
                                ],
                                selected: {_type},
                                onSelectionChanged: (s) => setState(() => _type = s.first),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppColors.dividerLine(context, alpha: 0.35),
                                  ),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _selectedSection,
                                    isDense: true,
                                    items: sections
                                        .map(
                                          (sec) => DropdownMenuItem(
                                            value: sec,
                                            child: Text(
                                              'Section: $sec',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() => _selectedSection = val);
                                      }
                                    },
                                  ),
                                ),
                              ),
                              Text(
                                'Alt+1/2 switch • Ctrl/⌘+S save • Ctrl/⌘+Shift+S save & next',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.mutedBodyText(context),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (isDesktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 2, child: _buildDateField()),
                                const SizedBox(width: 8),
                                Expanded(flex: 3, child: _buildDescField(isIn)),
                                const SizedBox(width: 8),
                                Expanded(flex: 2, child: _buildAmtField()),
                                const SizedBox(width: 8),
                                Expanded(flex: 2, child: _buildNotesField()),
                              ],
                            )
                          else ...[
                            _buildDateField(),
                            const SizedBox(height: 10),
                            _buildDescField(isIn),
                            const SizedBox(height: 10),
                            _buildAmtField(),
                            const SizedBox(height: 10),
                            _buildNotesField(),
                          ],
                          const SizedBox(height: 12),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _amtController,
                            builder: (ctx, val, _) {
                              final amt =
                                  double.tryParse(val.text.trim()) ?? 0.0;
                              final matches = ctx
                                  .read<ChallanProvider>()
                                  .findCashBookDateAmountMatches(
                                    _selectedDate,
                                    amt,
                                    excludeId: widget.entryToEdit?.id,
                                  );
                              if (matches.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              final preview = matches
                                  .take(2)
                                  .map((m) =>
                                      '${m.description} (${m.effectiveSection})')
                                  .join(', ');
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: AppAlertBanner(
                                  icon: Icons.warning_amber_rounded,
                                  title:
                                      'Duplicate Match Alert (${Formatters.shortDate(_selectedDate)} • ${Formatters.currency(amt)}): Already exists in $preview',
                                  color: AppColors.amberAccent,
                                  backgroundColor: AppColors.amberAccent
                                      .withValues(alpha: 0.12),
                                  borderColor: AppColors.amberAccent,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text(AppStrings.cancel),
                              ),
                              if (!_isEdit)
                                AppSecondaryButton(
                                  label: AppStrings.saveAndAddNext,
                                  icon: Icons.playlist_add,
                                  iconColor: accentColor,
                                  foregroundColor: accentColor,
                                  borderColor: accentColor.withValues(alpha: 0.45),
                                  onPressed: () => _submit(addNext: true),
                                ),
                              AppPrimaryButton(
                                label: _isEdit ? AppStrings.saveChanges : 'Save Entry',
                                icon: Icons.save,
                                backgroundColor: accentColor,
                                onPressed: () => _submit(),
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
      ),
      ),
    );
  }
}

