import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/cash_book_entry.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/report_pdf_preview_dialog.dart';

class CashBookView extends StatefulWidget {
  const CashBookView({super.key});

  @override
  State<CashBookView> createState() => _CashBookViewState();
}

class _CashBookViewState extends State<CashBookView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _dateFilter = 'all'; // 'all', 'today', 'month'

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CashBookEntry> _applyFilters(List<CashBookEntry> entries) {
    final now = DateTime.now();
    final q = _searchQuery.trim().toLowerCase();
    return entries.where((e) {
      if (_dateFilter == 'today') {
        if (e.date.year != now.year || e.date.month != now.month || e.date.day != now.day) {
          return false;
        }
      } else if (_dateFilter == 'month') {
        if (e.date.year != now.year || e.date.month != now.month) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final matchDesc = e.description.toLowerCase().contains(q);
        final matchNotes = e.notes.toLowerCase().contains(q);
        final matchAmt = e.amount.toString().contains(q);
        if (!matchDesc && !matchNotes && !matchAmt) return false;
      }
      return true;
    }).toList();
  }

  void _openAddEditDialog(
    BuildContext context, {
    required CashBookType initialType,
    CashBookEntry? entryToEdit,
  }) {
    final provider = context.read<ChallanProvider>();
    final isEdit = entryToEdit != null;
    CashBookType type = entryToEdit?.type ?? initialType;
    DateTime selectedDate = entryToEdit?.date ?? DateTime.now();
    final descController = TextEditingController(text: entryToEdit?.description ?? '');
    final amtController = TextEditingController(
      text: entryToEdit != null
          ? (entryToEdit.amount % 1 == 0
              ? entryToEdit.amount.toStringAsFixed(0)
              : entryToEdit.amount.toStringAsFixed(2))
          : '',
    );
    final notesController = TextEditingController(text: entryToEdit?.notes ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final isIn = type == CashBookType.cashIn;
          final accentColor = isIn ? const Color(0xFF059669) : const Color(0xFFE11D48);
          final isDesktop = MediaQuery.of(ctx).size.width >= 820;

          Future<void> submit() async {
            if (!formKey.currentState!.validate()) return;
            final desc = provider.formatCasedText(descController.text.trim());
            final amt = double.tryParse(amtController.text.trim()) ?? 0.0;
            final notes = notesController.text.trim();

            if (isEdit) {
              final confirmed = await promptPasswordConfirmation(
                context,
                title: 'Confirm Update Entry',
                message: 'Enter password to confirm updating "$desc" (${Formatters.currency(amt)}).',
                actionLabel: 'Save Changes',
                icon: Icons.edit,
                iconColor: accentColor,
              );
              if (!confirmed) return;

              await provider.updateCashBookEntry(
                entryToEdit.copyWith(
                  type: type,
                  date: selectedDate,
                  description: desc,
                  amount: amt,
                  notes: notes,
                ),
              );
            } else {
              await provider.addCashBookEntry(
                CashBookEntry(
                  id: 'cb_${const Uuid().v4()}',
                  type: type,
                  date: selectedDate,
                  description: desc,
                  amount: amt,
                  notes: notes,
                  createdAt: DateTime.now(),
                ),
              );
            }
            if (ctx.mounted) Navigator.of(ctx).pop();
          }

          Widget buildDateField() => InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setDialogState(() => selectedDate = picked);
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Date *',
                    isDense: true,
                    prefixIcon: const Icon(Icons.calendar_today, size: 17),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(Formatters.date(selectedDate)),
                ),
              );

          Widget buildDescField() => TextFormField(
                controller: descController,
                autofocus: true,
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) => FocusScope.of(ctx).nextFocus(),
                validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                decoration: InputDecoration(
                  labelText: 'Description *',
                  hintText: isIn ? 'e.g. Het, Cash Received' : 'e.g. Tea, Namkin, Auto',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              );

          Widget buildAmtField() => TextFormField(
                controller: amtController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) => FocusScope.of(ctx).nextFocus(),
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

          Widget buildNotesField() => TextFormField(
                controller: notesController,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: 'Notes (Optional)',
                  hintText: 'Extra details...',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              );

          return CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(ctx).pop(),
              const SingleActivator(LogicalKeyboardKey.keyS, meta: true): submit,
              const SingleActivator(LogicalKeyboardKey.keyS, control: true): submit,
              const SingleActivator(LogicalKeyboardKey.enter, meta: true): submit,
              const SingleActivator(LogicalKeyboardKey.enter, control: true): submit,
            },
            child: Dialog.fullscreen(
              backgroundColor: Theme.of(ctx).scaffoldBackgroundColor,
              child: Scaffold(
                appBar: AppBar(
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(ctx).pop(),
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
                        isEdit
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
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: FocusTraversalGroup(
                            policy: OrderedTraversalPolicy(),
                            child: Form(
                              key: formKey,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                                    selected: {type},
                                    onSelectionChanged: (s) {
                                      setDialogState(() => type = s.first);
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  if (isDesktop)
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(flex: 2, child: buildDateField()),
                                        const SizedBox(width: 8),
                                        Expanded(flex: 3, child: buildDescField()),
                                        const SizedBox(width: 8),
                                        Expanded(flex: 2, child: buildAmtField()),
                                        const SizedBox(width: 8),
                                        Expanded(flex: 2, child: buildNotesField()),
                                      ],
                                    )
                                  else ...[
                                    buildDateField(),
                                    const SizedBox(height: 10),
                                    buildDescField(),
                                    const SizedBox(height: 10),
                                    buildAmtField(),
                                    const SizedBox(height: 10),
                                    buildNotesField(),
                                  ],
                                  const SizedBox(height: 20),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton(
                                        onPressed: () => Navigator.of(ctx).pop(),
                                        child: const Text('Cancel'),
                                      ),
                                      const SizedBox(width: 10),
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: accentColor,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 20,
                                            vertical: 12,
                                          ),
                                        ),
                                        onPressed: submit,
                                        icon: const Icon(Icons.save, size: 18),
                                        label: Text(isEdit ? 'Save Changes' : 'Save Entry'),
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
        },
      ),
    ).then((_) {
      descController.dispose();
      amtController.dispose();
      notesController.dispose();
    });
  }

  void _openViewDialog(BuildContext context, CashBookEntry entry) {
    final isIn = entry.isCashIn;
    final color = isIn ? const Color(0xFF059669) : const Color(0xFFE11D48);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              color: color,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isIn ? 'Cash In (Green) Details' : 'Cash Out (Red) Details',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow('Date', Formatters.date(entry.date)),
            _detailRow('Description', entry.description),
            _detailRow('Amount', Formatters.currency(entry.amount)),
            if (entry.notes.trim().isNotEmpty) _detailRow('Notes', entry.notes),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _openAddEditDialog(context, initialType: entry.type, entryToEdit: entry);
            },
            icon: const Icon(Icons.edit, size: 16),
            label: const Text('Edit'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warningText,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              _confirmDelete(context, entry);
            },
            icon: const Icon(Icons.delete_outline, size: 16),
            label: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.grey),
            ),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, CashBookEntry entry) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Delete Entry',
      message:
          'Enter password to permanently delete "${entry.description}" (${Formatters.currency(entry.amount)}).',
      actionLabel: 'Delete',
      icon: Icons.delete_forever,
      iconColor: AppColors.warningText,
    );
    if (!confirmed || !context.mounted) return;
    await context.read<ChallanProvider>().deleteCashBookEntry(entry.id);
  }

  void _openSetAlertLimitDialog(BuildContext context, ChallanProvider provider) {
    final ctrl = TextEditingController(
      text: provider.cashBookAlertLimit > 0
          ? provider.cashBookAlertLimit.toStringAsFixed(0)
          : '',
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.notifications_active_outlined, color: Colors.orange),
            SizedBox(width: 8),
            Text('Set Low Balance Alert Limit'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Jab aapka Cash Balance is amount se kam ya barabar hoga, tab aapko Low Balance Alert dikhega (0 = alert off).',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Minimum Balance Limit (₹)',
                hintText: 'e.g. 1000',
                prefixText: '₹ ',
              ),
              onSubmitted: (_) async {
                final val = double.tryParse(ctrl.text.trim()) ?? 0.0;
                await provider.setCashBookAlertLimit(val);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final val = double.tryParse(ctrl.text.trim()) ?? 0.0;
              await provider.setCashBookAlertLimit(val);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save Limit'),
          ),
        ],
      ),
    ).then((_) => ctrl.dispose());
  }

  void _exportCashBookPdf(
    BuildContext context,
    ChallanProvider provider,
    List<CashBookEntry> inEntries,
    List<CashBookEntry> outEntries,
    double totalIn,
    double totalOut,
    double balance,
  ) {
    final filterLabel = _dateFilter == 'today'
        ? 'Today'
        : (_dateFilter == 'month' ? 'This Month' : 'All Time');
    final isLow = (provider.cashBookAlertLimit > 0 && balance <= provider.cashBookAlertLimit) ||
        balance < 0;

    showDialog(
      context: context,
      builder: (_) => ReportPdfPreviewDialog(
        dialogTitle: 'Cash Book (Green In | Red Out) PDF',
        fileNamePrefix: 'OM_Mavtar_CashBook',
        pdfBuilder: () => ExportService.generateCashBookPdfData(
          inEntries: inEntries,
          outEntries: outEntries,
          totalIn: totalIn,
          totalOut: totalOut,
          balance: balance,
          alertLimit: provider.cashBookAlertLimit,
          isLowBalance: isLow,
          companyName: provider.companyName,
          companyTagline: provider.companyTagline,
          filterLabel: filterLabel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;

    final filteredIn = _applyFilters(provider.cashBookInEntries);
    final filteredOut = _applyFilters(provider.cashBookOutEntries);
    final totalIn = filteredIn.fold(0.0, (s, e) => s + e.amount);
    final totalOut = filteredOut.fold(0.0, (s, e) => s + e.amount);
    final balance = totalIn - totalOut;

    final overallBalance = provider.cashBookBalance;
    final alertLimit = provider.cashBookAlertLimit;
    final isLowOverall = provider.isCashBookLowBalance;
    final isLowFiltered = (alertLimit > 0 && balance <= alertLimit) || balance < 0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isDesktop ? 24 : 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // HEADER
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Cash Book (Rojmel)',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Green (Cash In) vs Red (Cash Out) • Live In-Hand Balance',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () =>
                          _openAddEditDialog(context, initialType: CashBookType.cashIn),
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text('+ Cash In (Green)'),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE11D48),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () =>
                          _openAddEditDialog(context, initialType: CashBookType.cashOut),
                      icon: const Icon(Icons.remove_circle_outline, size: 18),
                      label: const Text('+ Cash Out (Red)'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openSetAlertLimitDialog(context, provider),
                      icon: const Icon(Icons.notifications_active_outlined, size: 18),
                      label: Text(
                        alertLimit > 0
                            ? 'Limit: ${Formatters.currency(alertLimit)}'
                            : 'Set Alert Limit',
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => _exportCashBookPdf(
                        context,
                        provider,
                        filteredIn,
                        filteredOut,
                        totalIn,
                        totalOut,
                        balance,
                      ),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('Export PDF'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            // LOW BALANCE ALERT BANNER
            if (isLowOverall)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE11D48).withValues(alpha: isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE11D48), width: 1.4),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Color(0xFFE11D48), size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'LOW CASH BALANCE ALERT: Current Cash Balance (${Formatters.currency(overallBalance)}) '
                        '${alertLimit > 0 ? 'is at or below your limit (${Formatters.currency(alertLimit)})' : 'is negative'}!',
                        style: const TextStyle(
                          color: Color(0xFFE11D48),
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // SUMMARY CARDS
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _summaryCard(
                  context,
                  title: 'TOTAL CASH IN (GREEN)',
                  value: Formatters.currency(totalIn),
                  subtitle: '${filteredIn.length} entries',
                  color: const Color(0xFF059669),
                  width: isDesktop ? 260 : double.infinity,
                ),
                _summaryCard(
                  context,
                  title: 'TOTAL CASH OUT (RED)',
                  value: Formatters.currency(totalOut),
                  subtitle: '${filteredOut.length} entries',
                  color: const Color(0xFFE11D48),
                  width: isDesktop ? 260 : double.infinity,
                ),
                _summaryCard(
                  context,
                  title: isLowFiltered ? 'TOTAL BALANCE (LOW ALERT)' : 'TOTAL BALANCE (IN HAND)',
                  value: Formatters.currency(balance),
                  subtitle: alertLimit > 0
                      ? 'Alert Limit: ${Formatters.currency(alertLimit)}'
                      : 'Green = Healthy Balance',
                  color: isLowFiltered ? const Color(0xFFE11D48) : const Color(0xFF059669),
                  highlightBg: true,
                  width: isDesktop ? 300 : double.infinity,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // SEARCH & DATE FILTER BAR
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: isDesktop ? 320 : double.infinity,
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search description, notes, or amount...',
                          prefixIcon: const Icon(Icons.search, size: 18),
                          isDense: true,
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                        ),
                        onChanged: (v) => setState(() => _searchQuery = v),
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('All Time'),
                      selected: _dateFilter == 'all',
                      onSelected: (_) => setState(() => _dateFilter = 'all'),
                    ),
                    ChoiceChip(
                      label: const Text('Today'),
                      selected: _dateFilter == 'today',
                      onSelected: (_) => setState(() => _dateFilter = 'today'),
                    ),
                    ChoiceChip(
                      label: const Text('This Month'),
                      selected: _dateFilter == 'month',
                      onSelected: (_) => setState(() => _dateFilter = 'month'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // TWO-COLUMN NOTEBOOK LEDGER: GREEN (LEFT) | RED (RIGHT)
            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildLedgerColumn(
                      context,
                      title: 'GREEN — CASH IN (RECEIVED)',
                      color: const Color(0xFF059669),
                      entries: filteredIn,
                      total: totalIn,
                      type: CashBookType.cashIn,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _buildLedgerColumn(
                      context,
                      title: 'RED — CASH OUT (EXPENSE / PAID)',
                      color: const Color(0xFFE11D48),
                      entries: filteredOut,
                      total: totalOut,
                      type: CashBookType.cashOut,
                    ),
                  ),
                ],
              )
            else ...[
              _buildLedgerColumn(
                context,
                title: 'GREEN — CASH IN (RECEIVED)',
                color: const Color(0xFF059669),
                entries: filteredIn,
                total: totalIn,
                type: CashBookType.cashIn,
              ),
              const SizedBox(height: 14),
              _buildLedgerColumn(
                context,
                title: 'RED — CASH OUT (EXPENSE / PAID)',
                color: const Color(0xFFE11D48),
                entries: filteredOut,
                total: totalOut,
                type: CashBookType.cashOut,
              ),
            ],
            const SizedBox(height: 16),

            // BOTTOM TOTAL BALANCE BOX (GREEN COLOR BACKGROUND LIKE NOTEBOOK)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: (isLowFiltered ? const Color(0xFFE11D48) : const Color(0xFF059669))
                    .withValues(alpha: isDark ? 0.22 : 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isLowFiltered ? const Color(0xFFE11D48) : const Color(0xFF059669),
                  width: 1.8,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isLowFiltered ? 'TOTAL BALANCE (LOW ALERT!)' : 'TOTAL BALANCE',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isLowFiltered ? const Color(0xFFE11D48) : const Color(0xFF059669),
                    ),
                  ),
                  Text(
                    Formatters.currency(balance),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: isLowFiltered ? const Color(0xFFE11D48) : const Color(0xFF059669),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard(
    BuildContext context, {
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required double width,
    bool highlightBg = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width == double.infinity ? null : width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlightBg
            ? color.withValues(alpha: isDark ? 0.18 : 0.10)
            : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlightBg ? color : color.withValues(alpha: 0.35),
          width: highlightBg ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: color,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLedgerColumn(
    BuildContext context, {
    required String title,
    required Color color,
    required List<CashBookEntry> entries,
    required double total,
    required CashBookType type,
  }) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: color.withValues(alpha: 0.12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    color: color,
                  ),
                ),
                Text(
                  Formatters.currency(total),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          // TABLE HEADER
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: 0.2)),
              ),
            ),
            child: const Row(
              children: [
                Expanded(flex: 2, child: Text('DATE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.grey))),
                Expanded(flex: 4, child: Text('DESCRIPTION', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.grey))),
                Expanded(flex: 2, child: Text('AMOUNT', textAlign: TextAlign.right, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.grey))),
                SizedBox(width: 84, child: Text('ACTIONS', textAlign: TextAlign.right, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.grey))),
              ],
            ),
          ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No entries yet. Click + to add.',
                  style: TextStyle(
                    color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.6),
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final item = entries[index];
                return InkWell(
                  onTap: () => _openViewDialog(context, item),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            Formatters.shortDate(item.date),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.description,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (item.notes.isNotEmpty)
                                Text(
                                  item.notes,
                                  style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              Formatters.currency(item.amount),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: color,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 84,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                tooltip: 'View',
                                icon: const Icon(Icons.visibility_outlined, size: 16),
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                onPressed: () => _openViewDialog(context, item),
                              ),
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                onPressed: () => _openAddEditDialog(
                                  context,
                                  initialType: type,
                                  entryToEdit: item,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: Icon(Icons.delete_outline, size: 16, color: AppColors.warningText),
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                onPressed: () => _confirmDelete(context, item),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
