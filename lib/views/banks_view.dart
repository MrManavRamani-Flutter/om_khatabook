import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/bank_account.dart';
import '../models/challan_entry.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/view_challan_dialog.dart';

/// Matches all non-deleted Cheque [challans] belonging to a given [account].
List<ChallanEntry> matchChallansForBankAccount(
  BankAccount account,
  List<ChallanEntry> challans,
) {
  final targetLabel = account.displayLabel.trim().toLowerCase();
  final targetBank = account.bankName.trim().toLowerCase();
  final targetAccNo = account.accountNumber.trim().toLowerCase();

  return challans.where((c) {
    if (c.paymentOption != PaymentOption.cheque || c.chequeDetails == null) {
      return false;
    }
    final stored = c.chequeDetails!.bankName.trim().toLowerCase();
    if (stored.isEmpty) return false;
    if (stored == targetLabel) return true;
    if (targetAccNo.isNotEmpty) {
      return stored.contains(targetBank) && stored.contains(targetAccNo);
    }
    return stored == targetBank || stored.startsWith('$targetBank •');
  }).toList();
}

/// Dedicated section to manage Bank Accounts and track Party-wise Cheque
/// deposits (Jama Amount) per bank account.
class BanksView extends StatefulWidget {
  const BanksView({super.key});

  @override
  State<BanksView> createState() => _BanksViewState();
}

class _BanksViewState extends State<BanksView> {
  final _searchController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _accountNameController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _ifscController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _bankNameController.dispose();
    _accountNameController.dispose();
    _accountNumberController.dispose();
    _ifscController.dispose();
    super.dispose();
  }

  Future<void> _addBank(ChallanProvider provider) async {
    final bank = _bankNameController.text.trim();
    final accName = _accountNameController.text.trim();
    final accNo = _accountNumberController.text.trim();
    final ifsc = _ifscController.text.trim();
    if (bank.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter Bank Name'),
          backgroundColor: AppColors.warningText,
        ),
      );
      return;
    }

    final added = await provider.addBankAccount(
      bankName: bank,
      accountName: accName,
      accountNumber: accNo,
      ifscCode: ifsc,
    );
    if (!added) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This Bank Account already exists.'),
            backgroundColor: AppColors.warningText,
          ),
        );
      }
      return;
    }
    _bankNameController.clear();
    _accountNameController.clear();
    _accountNumberController.clear();
    _ifscController.clear();
  }

  Future<void> _confirmDeleteBank(
    ChallanProvider provider,
    BankAccount acc,
  ) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Delete Bank Account',
      message:
          'Enter your password/PIN to delete "${acc.displayLabel}". Saved challans will not be affected.',
      actionLabel: AppStrings.delete,
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );
    if (confirmed == true && mounted) {
      await provider.deleteBankAccount(acc.id);
    }
  }

  Future<void> _showEditDialog(
    ChallanProvider provider,
    BankAccount account,
  ) async {
    final bankCtrl = TextEditingController(text: account.bankName);
    final accNameCtrl = TextEditingController(text: account.accountName);
    final accNoCtrl = TextEditingController(text: account.accountNumber);
    final ifscCtrl = TextEditingController(text: account.ifscCode);
    final casing = provider.textCasingStyle;

    final updated = await showDialog<BankAccount>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Icon(Icons.account_balance, color: AppColors.primary, size: 20),
            const SizedBox(width: 8),
            const Text('Edit Bank Account'),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: bankCtrl,
                autofocus: true,
                inputFormatters: [DynamicCaseTextInputFormatter(casing)],
                decoration: const InputDecoration(
                  labelText: 'Bank Name *',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: accNameCtrl,
                inputFormatters: [DynamicCaseTextInputFormatter(casing)],
                decoration: const InputDecoration(
                  labelText: 'Account Holder / Firm Name',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: accNoCtrl,
                decoration: const InputDecoration(
                  labelText: 'Account Number',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ifscCtrl,
                inputFormatters: const [
                  DynamicCaseTextInputFormatter(TextCasingStyle.uppercase),
                ],
                decoration: const InputDecoration(
                  labelText: 'IFSC Code (Optional)',
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          AppPrimaryButton(
            label: AppStrings.save,
            onPressed: () {
              if (bankCtrl.text.trim().isEmpty) return;
              Navigator.of(ctx).pop(
                account.copyWith(
                  bankName: bankCtrl.text.trim(),
                  accountName: accNameCtrl.text.trim(),
                  accountNumber: accNoCtrl.text.trim(),
                  ifscCode: ifscCtrl.text.trim(),
                ),
              );
            },
          ),
        ],
      ),
    );

    bankCtrl.dispose();
    accNameCtrl.dispose();
    accNoCtrl.dispose();
    ifscCtrl.dispose();

    if (updated != null) {
      await provider.updateBankAccount(updated);
    }
  }

  void _openBankLedger(BankAccount account) {
    showDialog(
      context: context,
      builder: (_) => BankLedgerDialog(account: account),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final casing = provider.textCasingStyle;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 820;
    final q = _searchQuery.trim().toLowerCase();

    final accounts = provider.bankAccounts.where((b) {
      if (q.isEmpty) return true;
      return b.bankName.toLowerCase().contains(q) ||
          b.accountName.toLowerCase().contains(q) ||
          b.accountNumber.toLowerCase().contains(q) ||
          b.ifscCode.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: Padding(
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSectionHeader(
              title: 'Bank Accounts',
              subtitle:
                  'Click any bank account to view Party-wise Cheque deposits & Jama (Cleared) hisab',
            ),
            const SizedBox(height: 12),

            // COMPACT INLINE ADD BANK BAR
            AppCard(
              padding: const EdgeInsets.all(12),
              child: isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _bankNameController,
                          style: const TextStyle(fontSize: 12.5),
                          inputFormatters: [DynamicCaseTextInputFormatter(casing)],
                          decoration: const InputDecoration(
                            labelText: 'Bank Name * (e.g. HDFC BANK)',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _accountNameController,
                          style: const TextStyle(fontSize: 12.5),
                          inputFormatters: [DynamicCaseTextInputFormatter(casing)],
                          decoration: const InputDecoration(
                            labelText: 'Account Name (e.g. OM MAVTAR GROUP)',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _accountNumberController,
                                style: const TextStyle(fontSize: 12.5),
                                decoration: const InputDecoration(
                                  labelText: 'Account No.',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _ifscController,
                                style: const TextStyle(fontSize: 12.5),
                                inputFormatters: const [
                                  DynamicCaseTextInputFormatter(
                                    TextCasingStyle.uppercase,
                                  ),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'IFSC (Opt.)',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        AppPrimaryButton(
                          icon: Icons.add,
                          label: 'Add Bank Account',
                          onPressed: () => _addBank(provider),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _bankNameController,
                            style: const TextStyle(fontSize: 12.5),
                            inputFormatters: [
                              DynamicCaseTextInputFormatter(casing),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Bank Name * (e.g. HDFC BANK)',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                            ),
                            onSubmitted: (_) => _addBank(provider),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _accountNameController,
                            style: const TextStyle(fontSize: 12.5),
                            inputFormatters: [
                              DynamicCaseTextInputFormatter(casing),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Account Name (e.g. OM MAVTAR)',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                            ),
                            onSubmitted: (_) => _addBank(provider),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _accountNumberController,
                            style: const TextStyle(fontSize: 12.5),
                            decoration: const InputDecoration(
                              labelText: 'Account No.',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                            ),
                            onSubmitted: (_) => _addBank(provider),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _ifscController,
                            style: const TextStyle(fontSize: 12.5),
                            inputFormatters: const [
                              DynamicCaseTextInputFormatter(
                                TextCasingStyle.uppercase,
                              ),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'IFSC (Opt.)',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                            ),
                            onSubmitted: (_) => _addBank(provider),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AppPrimaryButton(
                          icon: Icons.add,
                          label: 'Add Bank',
                          onPressed: () => _addBank(provider),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 10),

            AppSearchField(
              controller: _searchController,
              hintText: 'Search by Bank Name, Account Name, Account No., or IFSC...',
              currentQuery: _searchQuery,
              onChanged: (val) => setState(() => _searchQuery = val),
              onClear: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
            ),
            const SizedBox(height: 10),

            Expanded(
              child: accounts.isEmpty
                  ? Center(
                      child: Text(
                        _searchQuery.isEmpty
                            ? 'No bank accounts added yet. Add your first deposit bank above.'
                            : 'No bank accounts match "$_searchQuery".',
                        style: TextStyle(color: AppColors.mutedBodyText(context)),
                      ),
                    )
                  : AppDataTableShell(
                      minWidth: 920,
                      header: const Row(
                        children: [
                          SizedBox(width: 34, child: AppTableHeaderCell('#')),
                          Expanded(
                            flex: 3,
                            child: AppTableHeaderCell('BANK NAME'),
                          ),
                          Expanded(
                            flex: 3,
                            child: AppTableHeaderCell('ACCOUNT NAME'),
                          ),
                          Expanded(
                            flex: 2,
                            child: AppTableHeaderCell('ACCOUNT NO.'),
                          ),
                          Expanded(
                            flex: 2,
                            child: AppTableHeaderCell('IFSC'),
                          ),
                          Expanded(
                            flex: 2,
                            child: AppTableHeaderCell(
                              'CHEQUES',
                              alignment: Alignment.centerRight,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: AppTableHeaderCell(
                              'JAMA (CLEARED)',
                              alignment: Alignment.centerRight,
                            ),
                          ),
                          SizedBox(
                            width: 72,
                            child: AppTableHeaderCell(
                              'ACTIONS',
                              alignment: Alignment.centerRight,
                            ),
                          ),
                        ],
                      ),
                      body: ListView.separated(
                        shrinkWrap: true,
                        itemCount: accounts.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          color: AppColors.dividerLine(context, alpha: 0.12),
                        ),
                        itemBuilder: (_, index) {
                          final acc = accounts[index];
                          final matched = matchChallansForBankAccount(
                            acc,
                            provider.challans,
                          );
                          double clearedSum = 0;
                          double pendingSum = 0;
                          for (final c in matched) {
                            final amt = c.chequeDetails?.chequeAmount ?? c.finalAmount;
                            if (c.chequeDetails?.status == ChequeStatus.cleared) {
                              clearedSum += amt;
                            } else if (c.chequeDetails?.status == ChequeStatus.pending) {
                              pendingSum += amt;
                            }
                          }

                          return Material(
                            color: AppColors.tableRowBg(isDark, index.isEven),
                            child: InkWell(
                              onTap: () => _openBankLedger(acc),
                              hoverColor: AppColors.primary.withValues(alpha: 0.06),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 34,
                                      child: Text(
                                        '${index + 1}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.mutedBodyText(context),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.account_balance,
                                            size: 14,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              acc.bankName,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        acc.accountName.isNotEmpty
                                            ? acc.accountName
                                            : '-',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        acc.accountNumber.isNotEmpty
                                            ? acc.accountNumber
                                            : '-',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        acc.ifscCode.isNotEmpty
                                            ? acc.ifscCode
                                            : '-',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.mutedBodyText(context),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        matched.isEmpty
                                            ? '0'
                                            : '${matched.length} Chq',
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: matched.isEmpty
                                              ? AppColors.mutedBodyText(context)
                                              : null,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            Formatters.currency(clearedSum),
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.bold,
                                              color: clearedSum > 0
                                                  ? AppColors.successText
                                                  : AppColors.mutedBodyText(context),
                                            ),
                                          ),
                                          if (pendingSum > 0)
                                            Text(
                                              '+${Formatters.currency(pendingSum)} Pend.',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: AppColors.pendingText,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(
                                      width: 72,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          SizedBox(
                                            width: 28,
                                            height: 28,
                                            child: IconButton(
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                                size: 16,
                                              ),
                                              padding: EdgeInsets.zero,
                                              tooltip: AppStrings.edit,
                                              onPressed: () =>
                                                  _showEditDialog(provider, acc),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          SizedBox(
                                            width: 28,
                                            height: 28,
                                            child: IconButton(
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                size: 16,
                                                color: AppColors.warningAccent,
                                              ),
                                              padding: EdgeInsets.zero,
                                              tooltip: AppStrings.delete,
                                              onPressed: () =>
                                                  _confirmDeleteBank(provider, acc),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen Bank Account Ledger showing which Party deposited how much
/// Cheque amount into this specific bank account, with status filter & drill-down.
class BankLedgerDialog extends StatefulWidget {
  final BankAccount account;

  const BankLedgerDialog({super.key, required this.account});

  @override
  State<BankLedgerDialog> createState() => _BankLedgerDialogState();
}

class _BankLedgerDialogState extends State<BankLedgerDialog> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  ChequeStatus? _statusFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allEntries = matchChallansForBankAccount(
      widget.account,
      provider.challans,
    );

    double totalCleared = 0;
    double totalPending = 0;
    double totalBounced = 0;
    for (final c in allEntries) {
      final amt = c.chequeDetails?.chequeAmount ?? c.finalAmount;
      final st = c.chequeDetails?.status;
      if (st == ChequeStatus.cleared) {
        totalCleared += amt;
      } else if (st == ChequeStatus.bounced) {
        totalBounced += amt;
      } else {
        totalPending += amt;
      }
    }

    final q = _query.trim().toLowerCase();
    final filtered = allEntries.where((c) {
      if (_statusFilter != null && c.chequeDetails?.status != _statusFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return c.partyName.toLowerCase().contains(q) ||
          c.challanNo.toLowerCase().contains(q) ||
          (c.chequeDetails?.chequeNo.toLowerCase().contains(q) ?? false);
    }).toList();

    return Dialog.fullscreen(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.account.bankName,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Text(
                [
                  if (widget.account.accountName.isNotEmpty)
                    widget.account.accountName,
                  if (widget.account.accountNumber.isNotEmpty)
                    'A/c ${widget.account.accountNumber}',
                  if (widget.account.ifscCode.isNotEmpty)
                    'IFSC: ${widget.account.ifscCode}',
                ].join('  •  '),
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.mutedBodyText(context),
                ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, size: 17),
              label: const Text(AppStrings.close),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // KPI SUMMARY ROW
              Row(
                children: [
                  Expanded(
                    child: AppKpiCard(
                      label: 'Jama / Cleared',
                      value: Formatters.currency(totalCleared),
                      icon: Icons.check_circle_outline,
                      color: AppColors.successText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppKpiCard(
                      label: 'Pending Cheques',
                      value: Formatters.currency(totalPending),
                      icon: Icons.schedule,
                      color: AppColors.pendingText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppKpiCard(
                      label: 'Bounced',
                      value: Formatters.currency(totalBounced),
                      icon: Icons.error_outline,
                      color: AppColors.warningText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppKpiCard(
                      label: 'Total Entries',
                      value: '${allEntries.length}',
                      icon: Icons.receipt_long,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // SEARCH + STATUS FILTER
              Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: _searchCtrl,
                      hintText: 'Search Party Name, Challan #, or Cheque No...',
                      currentQuery: _query,
                      onChanged: (v) => setState(() => _query = v),
                      onClear: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('All', style: TextStyle(fontSize: 11.5)),
                        selected: _statusFilter == null,
                        onSelected: (_) => setState(() => _statusFilter = null),
                      ),
                      ...ChequeStatus.values.map(
                        (s) => ChoiceChip(
                          label: Text(s.label, style: const TextStyle(fontSize: 11.5)),
                          selected: _statusFilter == s,
                          onSelected: (_) => setState(() => _statusFilter = s),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // PARTY-WISE DEPOSIT LIST
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          allEntries.isEmpty
                              ? 'No Cheque entries deposited in this bank account yet.'
                              : 'No matching Cheque entries.',
                          style: TextStyle(color: AppColors.mutedBodyText(context)),
                        ),
                      )
                    : AppDataTableShell(
                        minWidth: 780,
                        header: const Row(
                          children: [
                            SizedBox(width: 96, child: AppTableHeaderCell('DATE')),
                            SizedBox(width: 90, child: AppTableHeaderCell('CHALLAN #')),
                            Expanded(flex: 3, child: AppTableHeaderCell('PARTY NAME')),
                            Expanded(flex: 2, child: AppTableHeaderCell('CHEQUE NO.')),
                            SizedBox(width: 96, child: AppTableHeaderCell('CHQ DATE')),
                            SizedBox(
                              width: 145,
                              child: AppTableHeaderCell(
                                'STATUS',
                                alignment: Alignment.center,
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: AppTableHeaderCell(
                                'AMOUNT (₹)',
                                alignment: Alignment.centerRight,
                              ),
                            ),
                          ],
                        ),
                        body: ListView.separated(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: AppColors.dividerLine(context, alpha: 0.12),
                          ),
                          itemBuilder: (_, idx) {
                            final c = filtered[idx];
                            final chq = c.chequeDetails!;
                            final stColor = chq.status == ChequeStatus.cleared
                                ? AppColors.successText
                                : (chq.status == ChequeStatus.bounced
                                    ? AppColors.warningText
                                    : AppColors.pendingText);
                            return Material(
                              color: AppColors.tableRowBg(isDark, idx.isEven),
                              child: InkWell(
                                onTap: () => showDialog(
                                  context: context,
                                  builder: (_) => ViewChallanDialog(entry: c),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 7,
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 96,
                                        child: Text(
                                          Formatters.date(c.date),
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 90,
                                        child: Text(
                                          '#${c.challanNo}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 3,
                                        child: Text(
                                          c.partyName,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          chq.chequeNo,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 96,
                                        child: Text(
                                          Formatters.date(chq.chequeDate),
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 145,
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: stColor.withValues(alpha: 0.14),
                                                borderRadius: BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                chq.status.label,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: stColor,
                                                ),
                                              ),
                                            ),
                                            if (chq.status != ChequeStatus.cleared)
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.check_circle_outline,
                                                  size: 16,
                                                  color: AppColors.successText,
                                                ),
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(
                                                  minWidth: 26,
                                                  minHeight: 26,
                                                ),
                                                tooltip: 'Mark Cheque Cleared',
                                                onPressed: () async {
                                                  final updated = c.copyWith(
                                                    chequeDetails: chq.copyWith(
                                                      status: ChequeStatus.cleared,
                                                    ),
                                                  );
                                                  await provider.updateChallan(updated);
                                                },
                                              ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: AppTableAmountCell(
                                          text: Formatters.currency(chq.chequeAmount),
                                          fontWeight: FontWeight.bold,
                                          color: stColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
