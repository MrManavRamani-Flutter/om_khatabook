import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/bank_account.dart';
import '../models/challan_entry.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/common/app_ui.dart';

/// Dedicated section to manage Bank Accounts for Cheque deposit tracking.
/// Selected bank details are saved as a snapshot on each Challan's ChequeDetails
/// so editing or deleting master banks never affects previous challans.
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

    await provider.addBankAccount(
      bankName: bank,
      accountName: accName,
      accountNumber: accNo,
      ifscCode: ifsc,
    );
    _bankNameController.clear();
    _accountNameController.clear();
    _accountNumberController.clear();
    _ifscController.clear();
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
                  'Add your deposit bank accounts here — select directly when entering Cheque Challans',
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
                      minWidth: 720,
                      header: const Row(
                        children: [
                          SizedBox(width: 36, child: AppTableHeaderCell('#')),
                          Expanded(
                            flex: 3,
                            child: AppTableHeaderCell('BANK NAME'),
                          ),
                          Expanded(
                            flex: 3,
                            child: AppTableHeaderCell('ACCOUNT NAME'),
                          ),
                          Expanded(
                            flex: 3,
                            child: AppTableHeaderCell('ACCOUNT NO.'),
                          ),
                          Expanded(
                            flex: 2,
                            child: AppTableHeaderCell('IFSC'),
                          ),
                          SizedBox(
                            width: 84,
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
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            color: AppColors.tableRowBg(isDark, index.isEven),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 36,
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
                                  child: Text(
                                    acc.bankName,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    acc.accountName.isNotEmpty
                                        ? acc.accountName
                                        : '-',
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    acc.accountNumber.isNotEmpty
                                        ? acc.accountNumber
                                        : '-',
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
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.mutedBodyText(context),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 84,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      IconButton(
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 16,
                                        ),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 28,
                                        ),
                                        tooltip: AppStrings.edit,
                                        onPressed: () =>
                                            _showEditDialog(provider, acc),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          size: 16,
                                          color: AppColors.warningAccent,
                                        ),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 28,
                                        ),
                                        tooltip: AppStrings.delete,
                                        onPressed: () =>
                                            provider.deleteBankAccount(acc.id),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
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
