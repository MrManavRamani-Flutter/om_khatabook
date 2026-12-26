import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/bank_account.dart';
import '../models/challan_entry.dart';
import '../models/firm_account.dart';
import '../models/payment_receive_entry.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/view_challan_dialog.dart';
import '../widgets/app_snack_bar.dart';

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

/// Matches all PaymentReceive cheque entries deposited into or received for [account].
List<PaymentReceiveEntry> matchPaymentReceivesForBankAccount(
  BankAccount account,
  List<PaymentReceiveEntry> entries,
) {
  final targetLabel = account.displayLabel.trim().toLowerCase();
  final targetBank = account.bankName.trim().toLowerCase();
  final targetAccNo = account.accountNumber.trim().toLowerCase();

  bool matchesBank(String storedRaw) {
    final stored = storedRaw.trim().toLowerCase();
    if (stored.isEmpty) return false;
    if (stored == targetLabel) return true;
    if (targetAccNo.isNotEmpty &&
        stored.contains(targetBank) &&
        stored.contains(targetAccNo)) {
      return true;
    }
    return stored == targetBank || stored.startsWith('$targetBank •');
  }

  return entries.where((e) {
    if (e.isCash) return false;
    return matchesBank(e.gaiBankName) || matchesBank(e.aavelBankName);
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
  final _firmNameController = TextEditingController();
  final _firmGstinController = TextEditingController();
  String _selectedFirmBankId = '';
  int _activeTab = 0; // 0 = Bank Accounts, 1 = Firms Master (18+ Firms)
  String _searchQuery = '';
  int? _selectedIndex;

  @override
  void dispose() {
    _searchController.dispose();
    _bankNameController.dispose();
    _accountNameController.dispose();
    _accountNumberController.dispose();
    _ifscController.dispose();
    _firmNameController.dispose();
    _firmGstinController.dispose();
    super.dispose();
  }

  Future<void> _addBank(ChallanProvider provider) async {
    final bank = _bankNameController.text.trim();
    final accName = _accountNameController.text.trim();
    final accNo = _accountNumberController.text.trim();
    final ifsc = _ifscController.text.trim();
    if (bank.isEmpty) {
      AppSnackBar.showRaw(context, 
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
        AppSnackBar.showRaw(context, 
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

  Future<void> _addFirm(ChallanProvider provider) async {
    final name = _firmNameController.text.trim().toUpperCase();
    if (name.isEmpty) {
      AppSnackBar.show(
        context,
        message: 'Please enter Firm Name',
        backgroundColor: AppColors.warningText,
      );
      return;
    }
    final bank = provider.bankAccounts
        .where((b) => b.id == _selectedFirmBankId)
        .firstOrNull;
    final added = await provider.addFirm(
      name: name,
      gstin: _firmGstinController.text.trim(),
      defaultBankId: bank?.id ?? '',
      defaultBankName: bank?.bankName ?? '',
    );
    if (!mounted) return;
    if (!added) {
      AppSnackBar.show(
        context,
        message: 'Firm "$name" already exists',
        backgroundColor: AppColors.warningText,
      );
      return;
    }
    _firmNameController.clear();
    _firmGstinController.clear();
    setState(() => _selectedFirmBankId = '');
    AppSnackBar.show(context, message: 'Firm "$name" added');
  }

  Future<void> _editFirm(ChallanProvider provider, FirmAccount firm) async {
    final nameCtrl = TextEditingController(text: firm.name);
    final gstCtrl = TextEditingController(text: firm.gstin);
    String bankId = firm.defaultBankId;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Edit Firm: ${firm.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Firm Name *', isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: gstCtrl,
                decoration: const InputDecoration(labelText: 'GSTIN (Optional)', isDense: true),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: provider.bankAccounts.any((b) => b.id == bankId) ? bankId : '',
                isDense: true,
                decoration: const InputDecoration(labelText: 'Default Deposit Bank', isDense: true),
                items: [
                  const DropdownMenuItem(value: '', child: Text('None')),
                  ...provider.bankAccounts.map(
                    (b) => DropdownMenuItem(value: b.id, child: Text(b.displayLabel)),
                  ),
                ],
                onChanged: (v) => setDlgState(() => bankId = v ?? ''),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            AppPrimaryButton(
              label: 'Save',
              onPressed: () async {
                final bank = provider.bankAccounts.where((b) => b.id == bankId).firstOrNull;
                await provider.updateFirm(
                  firm.copyWith(
                    name: nameCtrl.text.trim().toUpperCase(),
                    gstin: gstCtrl.text.trim().toUpperCase(),
                    defaultBankId: bank?.id ?? '',
                    defaultBankName: bank?.bankName ?? '',
                  ),
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    gstCtrl.dispose();
  }

  Future<void> _deleteFirm(ChallanProvider provider, FirmAccount firm) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Delete Firm',
      message: 'Delete firm "${firm.name}"?',
    );
    if (!confirmed || !mounted) return;
    await provider.deleteFirm(firm.id);
    if (mounted) AppSnackBar.show(context, message: 'Firm "${firm.name}" deleted');
  }

  Future<void> _performUndoMerge(ChallanProvider provider) async {
    final label = await provider.undoLastMerge();
    if (!mounted) return;
    if (label != null) {
      AppSnackBar.show(context, message: 'Reverted: $label');
    }
  }

  Future<void> _openMergeFirmsDialog(ChallanProvider provider) async {
    final firms = provider.firms;
    if (firms.length < 2) return;
    String sourceId = firms.last.id;
    String targetId = firms.first.id;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.merge_type, color: AppColors.amberAccent),
              SizedBox(width: 8),
              Text('Merge Duplicate Firms'),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'All Payment Receives and Challan GST Bill prefixes from Source Firm will move into Target Firm. You can Undo anytime.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.grey),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: sourceId,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Source Firm (Will be removed)',
                    isDense: true,
                  ),
                  items: firms
                      .map((f) => DropdownMenuItem(value: f.id, child: Text(f.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => sourceId = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: targetId,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Target Firm (Will be kept)',
                    isDense: true,
                  ),
                  items: firms
                      .map((f) => DropdownMenuItem(value: f.id, child: Text(f.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => targetId = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            AppPrimaryButton(
              label: 'Merge Firms',
              icon: Icons.merge_type,
              onPressed: sourceId == targetId
                  ? null
                  : () async {
                      final res = await provider.mergeFirms(
                        sourceFirmId: sourceId,
                        targetFirmId: targetId,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (!mounted) return;
                      AppSnackBar.show(
                        context,
                        message:
                            'Merged! ${res.paymentReceivesUpdated} Payments, ${res.challansUpdated} Challans updated.',
                        action: SnackBarAction(
                          label: 'UNDO',
                          textColor: AppColors.amberAccentDark,
                          onPressed: () => _performUndoMerge(provider),
                        ),
                      );
                    },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMergeBanksDialog(ChallanProvider provider) async {
    final banks = provider.bankAccounts;
    if (banks.length < 2) return;
    String sourceId = banks.last.id;
    String targetId = banks.first.id;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.merge_type, color: AppColors.amberAccent),
              SizedBox(width: 8),
              Text('Merge Duplicate Banks'),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'All Payment Receive banks, Challan cheque banks, and Firm linked banks from Source Bank will move into Target Bank. You can Undo anytime.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.grey),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: sourceId,
                  isDense: true,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Source Bank (Will be removed)',
                    isDense: true,
                  ),
                  items: banks
                      .map((b) => DropdownMenuItem(value: b.id, child: Text(b.displayLabel, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => sourceId = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: targetId,
                  isDense: true,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Target Bank (Will be kept)',
                    isDense: true,
                  ),
                  items: banks
                      .map((b) => DropdownMenuItem(value: b.id, child: Text(b.displayLabel, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => targetId = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            AppPrimaryButton(
              label: 'Merge Banks',
              icon: Icons.merge_type,
              onPressed: sourceId == targetId
                  ? null
                  : () async {
                      final res = await provider.mergeBanks(
                        sourceBankId: sourceId,
                        targetBankId: targetId,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (!mounted) return;
                      AppSnackBar.show(
                        context,
                        message:
                            'Merged! ${res.paymentReceivesUpdated} Payments, ${res.challansUpdated} Challans, ${res.firmsUpdated} Firms updated.',
                        action: SnackBarAction(
                          label: 'UNDO',
                          textColor: AppColors.amberAccentDark,
                          onPressed: () => _performUndoMerge(provider),
                        ),
                      );
                    },
            ),
          ],
        ),
      ),
    );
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
              title: _activeTab == 0 ? 'Bank Accounts' : 'Firms & Deposit Banks (18+ Firms)',
              subtitle: _activeTab == 0
                  ? 'Click any bank account to view Party-wise Cheque deposits & Jama (Cleared) hisab'
                  : 'Add all 18+ GST Firms and link each Firm to its Cheque Deposit Bank',
              actions: [
                if (provider.canUndoMerge)
                  AppSecondaryButton(
                    label: 'Undo Merge',
                    icon: Icons.undo_rounded,
                    onPressed: () => _performUndoMerge(provider),
                  ),
                if (_activeTab == 0 && provider.bankAccounts.length >= 2)
                  AppSecondaryButton(
                    label: 'Merge Banks',
                    icon: Icons.merge_type,
                    onPressed: () => _openMergeBanksDialog(provider),
                  ),
                if (_activeTab == 1 && provider.firms.length >= 2)
                  AppSecondaryButton(
                    label: 'Merge Firms',
                    icon: Icons.merge_type,
                    onPressed: () => _openMergeFirmsDialog(provider),
                  ),
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(
                      value: 0,
                      label: Text('Banks (${provider.bankAccounts.length})'),
                      icon: const Icon(Icons.account_balance_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('Firms (${provider.firms.length})'),
                      icon: const Icon(Icons.business_outlined, size: 16),
                    ),
                  ],
                  selected: {_activeTab},
                  onSelectionChanged: (s) => setState(() => _activeTab = s.first),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_activeTab == 1) ...[
              AppCard(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 200,
                      child: TextField(
                        controller: _firmNameController,
                        style: const TextStyle(fontSize: 12.5),
                        inputFormatters: [DynamicCaseTextInputFormatter(casing)],
                        decoration: const InputDecoration(
                          labelText: 'Firm Name * (e.g. OM / JK / FIRM-5)',
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: TextField(
                        controller: _firmGstinController,
                        style: const TextStyle(fontSize: 12.5),
                        decoration: const InputDecoration(
                          labelText: 'GSTIN (Optional)',
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: DropdownButtonFormField<String>(
                        initialValue: provider.bankAccounts.any((b) => b.id == _selectedFirmBankId)
                            ? _selectedFirmBankId
                            : '',
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText: 'Linked Deposit Bank',
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('Select Bank (Optional)')),
                          ...provider.bankAccounts.map(
                            (b) => DropdownMenuItem(
                              value: b.id,
                              child: Text(b.displayLabel, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _selectedFirmBankId = v ?? ''),
                      ),
                    ),
                    AppPrimaryButton(
                      label: 'Add Firm',
                      icon: Icons.add,
                      onPressed: () => _addFirm(provider),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: AppExcelDataGrid<FirmAccount>(
                  items: provider.firms,
                  minWidth: 700,
                  emptyMessage: 'No firms added yet.',
                  columns: [
                    AppExcelColumn<FirmAccount>(
                      label: '#',
                      fixedWidth: 44,
                      cellBuilder: (c, f, idx) => Text('${idx + 1}', style: const TextStyle(fontSize: 12)),
                    ),
                    AppExcelColumn<FirmAccount>(
                      label: 'FIRM NAME',
                      flex: 2,
                      cellBuilder: (c, f, _) => Text(
                        f.name,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                    AppExcelColumn<FirmAccount>(
                      label: 'GSTIN',
                      flex: 2,
                      cellBuilder: (c, f, _) => Text(
                        f.gstin.isEmpty ? '-' : f.gstin,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    AppExcelColumn<FirmAccount>(
                      label: 'DEFAULT DEPOSIT BANK',
                      flex: 3,
                      cellBuilder: (c, f, _) => Text(
                        f.defaultBankName.isEmpty ? 'Not linked' : f.defaultBankName,
                        style: TextStyle(
                          fontSize: 12,
                          color: f.defaultBankName.isEmpty
                              ? AppColors.mutedBodyText(c)
                              : AppColors.primary,
                          fontWeight: f.defaultBankName.isEmpty ? FontWeight.normal : FontWeight.w600,
                        ),
                      ),
                    ),
                    AppExcelColumn<FirmAccount>(
                      label: 'ACTIONS',
                      fixedWidth: 84,
                      cellBuilder: (c, f, _) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(Icons.edit_outlined, size: 17, color: AppColors.primary),
                            tooltip: 'Edit Firm',
                            onPressed: () => _editFirm(provider, f),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 17, color: AppColors.overdueRed),
                            tooltip: 'Delete Firm',
                            onPressed: () => _deleteFirm(provider, f),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[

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
              child: AppExcelDataGrid<BankAccount>(
                items: accounts,
                minWidth: 920,
                selectedIndex: _selectedIndex,
                onSelectIndex: (idx) => setState(() => _selectedIndex = idx),
                onActivate: _openBankLedger,
                onEdit: (acc) => _showEditDialog(provider, acc),
                onDelete: (acc) => _confirmDeleteBank(provider, acc),
                emptyMessage: _searchQuery.isEmpty
                    ? 'No bank accounts added yet. Add your first deposit bank above.'
                    : 'No bank accounts match "$_searchQuery".',
                columns: [
                  AppExcelColumn<BankAccount>(
                    label: '#',
                    fixedWidth: 34,
                    cellBuilder: (ctx, acc, idx) => Text(
                      '${idx + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.mutedBodyText(ctx),
                      ),
                    ),
                  ),
                  AppExcelColumn<BankAccount>(
                    label: 'Bank Name',
                    flex: 3,
                    cellBuilder: (_, acc, _) => Row(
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
                  AppExcelColumn<BankAccount>(
                    label: 'Account Name',
                    flex: 3,
                    cellBuilder: (_, acc, _) => Text(
                      acc.accountName.isNotEmpty ? acc.accountName : '-',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  AppExcelColumn<BankAccount>(
                    label: 'Account No.',
                    flex: 2,
                    cellBuilder: (_, acc, _) => Text(
                      acc.accountNumber.isNotEmpty ? acc.accountNumber : '-',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  AppExcelColumn<BankAccount>(
                    label: 'IFSC',
                    flex: 2,
                    cellBuilder: (ctx, acc, _) => Text(
                      acc.ifscCode.isNotEmpty ? acc.ifscCode : '-',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.mutedBodyText(ctx),
                      ),
                    ),
                  ),
                  AppExcelColumn<BankAccount>(
                    label: 'Cheques',
                    flex: 2,
                    align: TextAlign.right,
                    cellBuilder: (ctx, acc, _) {
                      final matchedChallans = matchChallansForBankAccount(
                        acc,
                        provider.challans,
                      );
                      final matchedPayRec = matchPaymentReceivesForBankAccount(
                        acc,
                        provider.paymentReceiveEntries,
                      );
                      final totalCount =
                          matchedChallans.length + matchedPayRec.length;
                      return Text(
                        totalCount == 0 ? '0' : '$totalCount Chq',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: totalCount == 0
                              ? AppColors.mutedBodyText(ctx)
                              : null,
                        ),
                      );
                    },
                  ),
                  AppExcelColumn<BankAccount>(
                    label: 'Jama (Cleared)',
                    flex: 2,
                    align: TextAlign.right,
                    cellBuilder: (ctx, acc, _) {
                      final matched = matchChallansForBankAccount(
                        acc,
                        provider.challans,
                      );
                      final matchedPayRec = matchPaymentReceivesForBankAccount(
                        acc,
                        provider.paymentReceiveEntries,
                      );
                      double clearedSum = 0;
                      double pendingSum = 0;
                      for (final c in matched) {
                        final amt =
                            c.chequeDetails?.chequeAmount ?? c.finalAmount;
                        if (c.chequeDetails?.status == ChequeStatus.cleared) {
                          clearedSum += amt;
                        } else if (c.chequeDetails?.status ==
                            ChequeStatus.pending) {
                          pendingSum += amt;
                        }
                      }
                      for (final p in matchedPayRec) {
                        clearedSum += p.billAmount;
                      }
                      return Text(
                        pendingSum > 0
                            ? '${Formatters.currency(clearedSum)} (+${Formatters.currency(pendingSum)})'
                            : Formatters.currency(clearedSum),
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: clearedSum > 0
                              ? AppColors.successText
                              : AppColors.mutedBodyText(ctx),
                        ),
                      );
                    },
                  ),
                  AppExcelColumn<BankAccount>(
                    label: 'Actions',
                    fixedWidth: 72,
                    align: TextAlign.right,
                    cellBuilder: (_, acc, _) => Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            padding: EdgeInsets.zero,
                            tooltip: AppStrings.edit,
                            onPressed: () => _showEditDialog(provider, acc),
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
                            onPressed: () => _confirmDeleteBank(provider, acc),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ],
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
    final payRecEntries = matchPaymentReceivesForBankAccount(
      widget.account,
      provider.paymentReceiveEntries,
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
    for (final p in payRecEntries) {
      totalCleared += p.billAmount;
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
                child: Builder(
                  builder: (ctx) {
                    final filteredPayRec = payRecEntries.where((p) {
                      if (_statusFilter != null &&
                          _statusFilter != ChequeStatus.cleared) {
                        return false;
                      }
                      if (q.isEmpty) return true;
                      return p.partyName.toLowerCase().contains(q) ||
                          p.gstBillNo.toLowerCase().contains(q) ||
                          p.aavelChqNo.toLowerCase().contains(q) ||
                          p.gaiChqNo.toLowerCase().contains(q);
                    }).toList();

                    if (filtered.isEmpty && filteredPayRec.isEmpty) {
                      return Center(
                        child: Text(
                          allEntries.isEmpty && payRecEntries.isEmpty
                              ? 'No Cheque entries deposited in this bank account yet.'
                              : 'No matching Cheque entries.',
                          style: TextStyle(color: AppColors.mutedBodyText(ctx)),
                        ),
                      );
                    }

                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (filteredPayRec.isNotEmpty) ...[
                            Text(
                              'Payment Receive Cheques (${filteredPayRec.length})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            AppExcelDataGrid<PaymentReceiveEntry>(
                              items: filteredPayRec,
                              minWidth: 780,
                              columns: [
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'AAVEL DATE',
                                  fixedWidth: 96,
                                  cellBuilder: (_, p, _) => Text(
                                    Formatters.shortDate(p.aavelDate),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'PARTY NAME',
                                  flex: 3,
                                  cellBuilder: (_, p, _) => Text(
                                    p.partyName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'GST BILL',
                                  fixedWidth: 92,
                                  cellBuilder: (_, p, _) => Text(
                                    p.gstBillNo.isEmpty ? '-' : p.gstBillNo,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'CHQ NO.',
                                  fixedWidth: 96,
                                  cellBuilder: (_, p, _) => Text(
                                    p.gaiChqNo.isNotEmpty
                                        ? p.gaiChqNo
                                        : (p.aavelChqNo.isEmpty ? '-' : p.aavelChqNo),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'FIRM',
                                  fixedWidth: 64,
                                  cellBuilder: (_, p, _) => Text(
                                    p.firmName.isEmpty ? '-' : p.firmName,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'BILL AMT (₹)',
                                  flex: 2,
                                  align: TextAlign.right,
                                  cellBuilder: (_, p, _) => Text(
                                    Formatters.currency(p.billAmount),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.successText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (filtered.isNotEmpty) ...[
                            Text(
                              'Challan Cheques (${filtered.length})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            AppDataTableShell(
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
                        body: SizedBox(
                          height: (filtered.length * 44.0).clamp(120.0, 340.0),
                          child: ListView.separated(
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
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
