import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/bank_account.dart';
import '../../models/challan_entry.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/app_ui.dart';

enum CashPaymentMode {
  fullyPaid('Fully Paid'),
  partiallyPaid('Partially Paid'),
  unpaid('Unpaid / Due');

  final String label;
  const CashPaymentMode(this.label);
}

/// Payment option selector (Cash vs Cheque), cash partial/paid/unpaid controls,
/// cheque details form, and payment due-date presets.
class ChallanPaymentSection extends StatelessWidget {
  final bool isDark;
  final TextCasingStyle casingStyle;
  final PaymentOption paymentOption;
  final CashPaymentMode cashPaymentMode;
  final ChequeStatus chequeStatus;
  final DateTime selectedDate;
  final DateTime chequeDate;
  final DateTime? paymentDueDate;
  final TextEditingController finalAmountController;
  final TextEditingController paidAmountController;
  final TextEditingController chequeNoController;
  final TextEditingController bankNameController;
  final TextEditingController chequeAmountController;
  final TextEditingController customDaysController;
  final ValueChanged<PaymentOption> onPaymentOptionChanged;
  final ValueChanged<CashPaymentMode> onCashPaymentModeChanged;
  final VoidCallback onPaidAmountChanged;
  final ValueChanged<DateTime> onChequeDateChanged;
  final ValueChanged<ChequeStatus> onChequeStatusChanged;
  final ValueChanged<DateTime?> onPaymentDueDateChanged;

  const ChallanPaymentSection({
    super.key,
    required this.isDark,
    required this.casingStyle,
    required this.paymentOption,
    required this.cashPaymentMode,
    required this.chequeStatus,
    required this.selectedDate,
    required this.chequeDate,
    required this.paymentDueDate,
    required this.finalAmountController,
    required this.paidAmountController,
    required this.chequeNoController,
    required this.bankNameController,
    required this.chequeAmountController,
    required this.customDaysController,
    required this.onPaymentOptionChanged,
    required this.onCashPaymentModeChanged,
    required this.onPaidAmountChanged,
    required this.onChequeDateChanged,
    required this.onChequeStatusChanged,
    required this.onPaymentDueDateChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Payment Option *',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        SegmentedButton<PaymentOption>(
          segments: const [
            ButtonSegment(
              value: PaymentOption.cash,
              label: Text('Cash'),
              icon: Icon(Icons.money),
            ),
            ButtonSegment(
              value: PaymentOption.cheque,
              label: Text('Cheque'),
              icon: Icon(Icons.account_balance),
            ),
          ],
          selected: {paymentOption},
          onSelectionChanged: (val) => onPaymentOptionChanged(val.first),
        ),
        const SizedBox(height: 14),
        if (paymentOption == PaymentOption.cash)
          _buildCashPanel(context)
        else
          _buildChequePanel(context),
      ],
    );
  }

  Widget _buildCashPanel(BuildContext context) {
    final bgColor = isDark
        ? (cashPaymentMode == CashPaymentMode.fullyPaid
            ? AppColors.primary.withValues(alpha: 0.08)
            : cashPaymentMode == CashPaymentMode.partiallyPaid
                ? AppColors.amberHighlight.withValues(alpha: 0.1)
                : AppColors.warningText.withValues(alpha: 0.08))
        : (cashPaymentMode == CashPaymentMode.fullyPaid
            ? AppColors.successBgLight
            : cashPaymentMode == CashPaymentMode.partiallyPaid
                ? AppColors.pendingBgLight
                : AppColors.warningBgLight);

    final borderColor = isDark
        ? (cashPaymentMode == CashPaymentMode.fullyPaid
            ? AppColors.primary.withValues(alpha: 0.4)
            : cashPaymentMode == CashPaymentMode.partiallyPaid
                ? AppColors.amberHighlight.withValues(alpha: 0.4)
                : AppColors.warningText.withValues(alpha: 0.4))
        : (cashPaymentMode == CashPaymentMode.fullyPaid
            ? AppColors.successBorder
            : cashPaymentMode == CashPaymentMode.partiallyPaid
                ? AppColors.pendingBorderSoft
                : AppColors.warningBorder);

    final accentColor = isDark
        ? (cashPaymentMode == CashPaymentMode.fullyPaid
            ? AppColors.primary
            : cashPaymentMode == CashPaymentMode.partiallyPaid
                ? AppColors.amberAccentDark
                : AppColors.overdueBorderSoft)
        : (cashPaymentMode == CashPaymentMode.fullyPaid
            ? AppColors.successText
            : cashPaymentMode == CashPaymentMode.partiallyPaid
                ? AppColors.pendingText
                : AppColors.warningText);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                cashPaymentMode == CashPaymentMode.fullyPaid
                    ? Icons.check_circle
                    : cashPaymentMode == CashPaymentMode.partiallyPaid
                        ? Icons.pie_chart
                        : Icons.warning_amber_rounded,
                color: accentColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Cash Payment Status *',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<CashPaymentMode>(
            showSelectedIcon: true,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: isDark
                  ? (cashPaymentMode == CashPaymentMode.fullyPaid
                      ? AppColors.primary.withValues(alpha: 0.28)
                      : cashPaymentMode == CashPaymentMode.partiallyPaid
                          ? AppColors.amberHighlight.withValues(alpha: 0.28)
                          : AppColors.warningText.withValues(alpha: 0.28))
                  : (cashPaymentMode == CashPaymentMode.fullyPaid
                      ? AppColors.successText
                      : cashPaymentMode == CashPaymentMode.partiallyPaid
                          ? AppColors.amberAccent
                          : AppColors.warningText),
              selectedForegroundColor: isDark ? accentColor : AppColors.white,
              foregroundColor:
                  isDark ? AppColors.lightInputBorder : AppColors.slateText,
              side: BorderSide(
                color: isDark
                    ? AppColors.white.withValues(alpha: 0.15)
                    : AppColors.lightInputBorder,
              ),
            ),
            segments: const [
              ButtonSegment(
                value: CashPaymentMode.fullyPaid,
                label: Text('Fully Paid'),
                icon: Icon(Icons.check_circle_outline, size: 16),
              ),
              ButtonSegment(
                value: CashPaymentMode.partiallyPaid,
                label: Text('Partially Paid'),
                icon: Icon(Icons.pie_chart_outline, size: 16),
              ),
              ButtonSegment(
                value: CashPaymentMode.unpaid,
                label: Text('Unpaid / Due'),
                icon: Icon(Icons.pending_actions, size: 16),
              ),
            ],
            selected: {cashPaymentMode},
            onSelectionChanged: (val) => onCashPaymentModeChanged(val.first),
          ),
          const SizedBox(height: 14),
          if (cashPaymentMode == CashPaymentMode.fullyPaid)
            Text(
              'Full cash amount has been received. This transaction will be marked as Cleared / Paid.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isDark ? AppColors.primary : AppColors.successText,
              ),
            )
          else if (cashPaymentMode == CashPaymentMode.partiallyPaid) ...[
            TextFormField(
              controller: paidAmountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Cash Received / Paid Amount (₹) *',
                labelStyle: TextStyle(
                  color: isDark ? AppColors.amberAccentDark : null,
                ),
                prefixIcon: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  child: Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                prefixIconConstraints:
                    const BoxConstraints(minWidth: 0, minHeight: 0),
                hintText: 'Enter partial amount received',
              ),
              validator: (v) {
                if (paymentOption != PaymentOption.cash ||
                    cashPaymentMode != CashPaymentMode.partiallyPaid) {
                  return null;
                }
                if (v == null || v.trim().isEmpty) {
                  return 'Please enter partial cash received';
                }
                final paid = double.tryParse(v.trim());
                final finalAmt =
                    double.tryParse(finalAmountController.text.trim()) ?? 0.0;
                if (paid == null || paid <= 0) {
                  return 'Must be greater than 0';
                }
                if (paid >= finalAmt && finalAmt > 0) {
                  return 'Should be less than Final Amount (use Fully Paid instead)';
                }
                return null;
              },
              onChanged: (_) => onPaidAmountChanged(),
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final finalAmt =
                    double.tryParse(finalAmountController.text.trim()) ?? 0.0;
                final paidAmt =
                    double.tryParse(paidAmountController.text.trim()) ?? 0.0;
                final remaining =
                    (finalAmt - paidAmt).clamp(0.0, double.infinity);

                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.black.withValues(alpha: 0.3)
                        : AppColors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark
                          ? AppColors.amberHighlight.withValues(alpha: 0.35)
                          : AppColors.pendingBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Cash Received: ${Formatters.currency(paidAmt)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.pendingTextDark
                              : AppColors.pendingText,
                        ),
                      ),
                      Text(
                        'Remaining Due: ${Formatters.currency(remaining)}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AppColors.overdueBorder
                              : AppColors.warningText,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ] else
            Text(
              'Warning: Zero cash received. Full amount will remain pending and highlighted in RED in ledger.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isDark ? AppColors.overdueBorder : AppColors.warningText,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChequePanel(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.dividerLine(context, alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cheque Details',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: AppDateInputField(
                  labelText: 'Cheque Date *',
                  selectedDate: chequeDate,
                  onDateChanged: (d) {
                    if (d != null) onChequeDateChanged(d);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: TextFormField(
                  controller: chequeNoController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Cheque No. *',
                    hintText: 'e.g. 408912',
                    prefixIcon: Icon(Icons.confirmation_number, size: 18),
                  ),
                  validator: (v) {
                    if (paymentOption == PaymentOption.cheque &&
                        (v == null || v.trim().isEmpty)) {
                      return 'Cheque No. is required';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 5,
                child: BankAccountAutocompleteField(
                  bankAccounts: context.watch<ChallanProvider>().bankAccounts,
                  controller: bankNameController,
                  casingStyle: casingStyle,
                  requiredField: paymentOption == PaymentOption.cheque,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: TextFormField(
                  controller: chequeAmountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Cheque Amount (₹) *',
                    prefixIcon: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      child:
                          Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    prefixIconConstraints:
                        BoxConstraints(minWidth: 0, minHeight: 0),
                  ),
                  validator: (v) {
                    if (paymentOption == PaymentOption.cheque) {
                      if (v == null || v.trim().isEmpty) return 'Required';
                      final amt = double.tryParse(v.trim());
                      if (amt == null || amt <= 0) return 'Must be > 0';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ChequeStatus>(
            initialValue: chequeStatus,
            decoration: const InputDecoration(
              labelText: 'Cheque Clearance Status',
              prefixIcon: Icon(Icons.rule, size: 18),
            ),
            items: ChequeStatus.values
                .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                .toList(),
            onChanged: (val) {
              if (val != null) onChequeStatusChanged(val);
            },
          ),
        ],
      ),
    );
  }
}

/// Compact Payment Due Days field that auto-calculates Due Date from Challan Date.
class PaymentDueDateSection extends StatelessWidget {
  final bool isDark;
  final DateTime selectedDate;
  final DateTime? paymentDueDate;
  final TextEditingController customDaysController;
  final ValueChanged<DateTime?> onPaymentDueDateChanged;
  final bool compact;

  const PaymentDueDateSection({
    super.key,
    required this.isDark,
    required this.selectedDate,
    required this.paymentDueDate,
    required this.customDaysController,
    required this.onPaymentDueDateChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    int? daysLeft;
    bool isOverdue = false;
    if (paymentDueDate != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final due = DateTime(
        paymentDueDate!.year,
        paymentDueDate!.month,
        paymentDueDate!.day,
      );
      daysLeft = due.difference(today).inDays;
      isOverdue = today.isAfter(due);
    }

    final dueDateLabel = paymentDueDate != null
        ? 'Due: ${Formatters.date(paymentDueDate!)}'
        : 'No Due Date';

    final badgeColor = isOverdue
        ? AppColors.overdueBorder
        : (daysLeft == 0 || daysLeft == 1
            ? AppColors.amberAccent
            : AppColors.primary);

    return Row(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: compact ? 86 : 110,
          child: TextFormField(
            controller: customDaysController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
            style: TextStyle(
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.bold,
            ),
            decoration: InputDecoration(
              labelText: 'Due Days *',
              hintText: '60',
              isDense: true,
              labelStyle: compact ? const TextStyle(fontSize: 12) : null,
              floatingLabelStyle: compact ? const TextStyle(fontSize: 11) : null,
              hintStyle: compact ? const TextStyle(fontSize: 12) : null,
              contentPadding: compact
                  ? const EdgeInsets.symmetric(horizontal: 9, vertical: 10)
                  : null,
            ),
            validator: (val) {
              final trimmed = (val ?? '').trim();
              if (trimmed.isEmpty) return 'Req';
              final n = int.tryParse(trimmed);
              if (n == null || n < 0) return 'Invalid';
              return null;
            },
            onChanged: (val) {
              final trimmed = val.trim();
              if (trimmed.isEmpty) {
                onPaymentDueDateChanged(null);
                return;
              }
              final n = int.tryParse(trimmed);
              if (n != null && n >= 0) {
                onPaymentDueDateChanged(selectedDate.add(Duration(days: n)));
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
          ),
          child: Text(
            daysLeft != null
                ? '$dueDateLabel (${isOverdue ? '${daysLeft.abs()}d Overdue' : '${daysLeft}d'})'
                : dueDateLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: badgeColor,
            ),
          ),
        ),
      ],
    );
  }
}

/// Searchable Bank Account selector for Cheque deposits (selects saved
/// Bank Name • Account Name • A/c No. or allows custom typing).
class BankAccountAutocompleteField extends StatelessWidget {
  final List<BankAccount> bankAccounts;
  final TextEditingController controller;
  final TextCasingStyle casingStyle;
  final bool compact;
  final bool requiredField;
  final ValueChanged<String>? onFieldSubmitted;

  const BankAccountAutocompleteField({
    super.key,
    required this.bankAccounts,
    required this.controller,
    required this.casingStyle,
    this.compact = false,
    this.requiredField = true,
    this.onFieldSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Autocomplete<BankAccount>(
      initialValue: TextEditingValue(text: controller.text),
      displayStringForOption: (b) => b.displayLabel,
      optionsBuilder: (textVal) {
        if (bankAccounts.isEmpty) return const Iterable<BankAccount>.empty();
        final q = textVal.text.trim().toLowerCase();
        if (q.isEmpty) return bankAccounts;
        return bankAccounts.where(
          (b) =>
              b.bankName.toLowerCase().contains(q) ||
              b.accountName.toLowerCase().contains(q) ||
              b.accountNumber.toLowerCase().contains(q) ||
              b.displayLabel.toLowerCase().contains(q),
        );
      },
      onSelected: (b) {
        controller.text = b.displayLabel;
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
              constraints: const BoxConstraints(maxHeight: 220, maxWidth: 360),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: list.map((b) {
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        Icons.account_balance,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        b.bankName,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        [
                          if (b.accountName.isNotEmpty) b.accountName,
                          if (b.accountNumber.isNotEmpty) 'A/c ${b.accountNumber}',
                        ].join(' • '),
                        style: const TextStyle(fontSize: 11),
                      ),
                      onTap: () => onOptionSelected(b),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        );
      },
      fieldViewBuilder: (ctx, textCtrl, focusNode, onEditingComplete) {
        if (controller.text.isNotEmpty && textCtrl.text.isEmpty) {
          textCtrl.text = controller.text;
        }
        return TextFormField(
          controller: textCtrl,
          focusNode: focusNode,
          textInputAction: TextInputAction.next,
          style: TextStyle(fontSize: compact ? 12 : 13),
          inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
          textCapitalization: casingStyle == TextCasingStyle.uppercase
              ? TextCapitalization.characters
              : (casingStyle == TextCasingStyle.titleCase
                  ? TextCapitalization.words
                  : TextCapitalization.none),
          decoration: InputDecoration(
            labelText: compact ? 'Deposit Bank *' : 'Bank Account / Name *',
            hintText: bankAccounts.isNotEmpty
                ? 'Select or search saved bank...'
                : casingStyle.apply('e.g. HDFC, State Bank of India'),
            isDense: compact,
            labelStyle: compact ? const TextStyle(fontSize: 12) : null,
            floatingLabelStyle: compact ? const TextStyle(fontSize: 11) : null,
            hintStyle: compact ? const TextStyle(fontSize: 12) : null,
            contentPadding: compact
                ? const EdgeInsets.symmetric(horizontal: 9, vertical: 10)
                : null,
            prefixIcon: compact
                ? null
                : const Icon(Icons.account_balance, size: 18),
          ),
          onChanged: (val) => controller.text = val,
          onFieldSubmitted: (val) {
            onEditingComplete();
            onFieldSubmitted?.call(val);
          },
          validator: (v) {
            if (requiredField && (v == null || v.trim().isEmpty)) {
              return compact ? 'Required' : 'Bank Name is required';
            }
            return null;
          },
        );
      },
    );
  }
}

