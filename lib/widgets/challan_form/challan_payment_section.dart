import 'package:flutter/material.dart';
import '../../models/challan_entry.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';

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
  final VoidCallback onPickChequeDate;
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
    required this.onPickChequeDate,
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
          if (cashPaymentMode != CashPaymentMode.fullyPaid) ...[
            const SizedBox(height: 14),
            PaymentDueDateSection(
              isDark: isDark,
              selectedDate: selectedDate,
              paymentDueDate: paymentDueDate,
              customDaysController: customDaysController,
              onPaymentDueDateChanged: onPaymentDueDateChanged,
            ),
          ],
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
                child: InkWell(
                  onTap: onPickChequeDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Cheque Date *',
                      prefixIcon: Icon(Icons.date_range, size: 18),
                    ),
                    child: Text(
                      Formatters.date(chequeDate),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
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
                child: TextFormField(
                  controller: bankNameController,
                  inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
                  textCapitalization: casingStyle == TextCasingStyle.uppercase
                      ? TextCapitalization.characters
                      : (casingStyle == TextCasingStyle.titleCase
                          ? TextCapitalization.words
                          : TextCapitalization.none),
                  decoration: InputDecoration(
                    labelText: 'Bank Name *',
                    hintText: casingStyle.apply('e.g. HDFC, State Bank of India'),
                    prefixIcon: const Icon(Icons.account_balance, size: 18),
                  ),
                  validator: (v) {
                    if (paymentOption == PaymentOption.cheque &&
                        (v == null || v.trim().isEmpty)) {
                      return 'Bank Name is required';
                    }
                    return null;
                  },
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
          if (chequeStatus != ChequeStatus.cleared) ...[
            const SizedBox(height: 14),
            PaymentDueDateSection(
              isDark: isDark,
              selectedDate: selectedDate,
              paymentDueDate: paymentDueDate,
              customDaysController: customDaysController,
              onPaymentDueDateChanged: onPaymentDueDateChanged,
            ),
          ],
        ],
      ),
    );
  }
}

/// Payment Due Date selector with overdue badge, preset day chips, and custom days.
class PaymentDueDateSection extends StatelessWidget {
  final bool isDark;
  final DateTime selectedDate;
  final DateTime? paymentDueDate;
  final TextEditingController customDaysController;
  final ValueChanged<DateTime?> onPaymentDueDateChanged;

  static const _quickDays = [7, 15, 30, 45, 60, 90];

  const PaymentDueDateSection({
    super.key,
    required this.isDark,
    required this.selectedDate,
    required this.paymentDueDate,
    required this.customDaysController,
    required this.onPaymentDueDateChanged,
  });

  @override
  Widget build(BuildContext context) {
    int? days;
    bool isOverdue = false;
    if (paymentDueDate != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final due = DateTime(
        paymentDueDate!.year,
        paymentDueDate!.month,
        paymentDueDate!.day,
      );
      days = due.difference(today).inDays;
      isOverdue = today.isAfter(due);
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkGradientMid : AppColors.lightScaffold,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isOverdue
              ? AppColors.overdueBorder
              : (isDark
                  ? AppColors.white.withValues(alpha: 0.12)
                  : AppColors.lightInputBorder),
          width: isOverdue ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.event_available,
                    size: 16,
                    color: isOverdue
                        ? AppColors.overdueBorder
                        : AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Payment Due Date *',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.white : AppColors.lightText,
                    ),
                  ),
                ],
              ),
              if (paymentDueDate != null && days != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isOverdue
                        ? AppColors.overdueBorder.withValues(alpha: 0.15)
                        : (days == 0 || days == 1
                            ? AppColors.amberHighlight.withValues(alpha: 0.15)
                            : AppColors.primary.withValues(alpha: 0.15)),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isOverdue
                          ? AppColors.overdueBorder
                          : (days == 0 || days == 1
                              ? AppColors.amberHighlight
                              : AppColors.primary),
                    ),
                  ),
                  child: Text(
                    isOverdue
                        ? '🚨 ${days.abs()} Days Overdue'
                        : (days == 0
                            ? '⚠️ Due Today'
                            : (days == 1
                                ? '⚠️ Due Tomorrow'
                                : '⏳ $days Days Left')),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isOverdue
                          ? AppColors.overdueBorder
                          : (days == 0 || days == 1
                              ? AppColors.amberAccent
                              : AppColors.primary),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: paymentDueDate ??
                          selectedDate.add(const Duration(days: 30)),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      onPaymentDueDateChanged(picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Due Date',
                      prefixIcon: Icon(Icons.calendar_today, size: 16),
                      isDense: true,
                    ),
                    child: Text(
                      paymentDueDate != null
                          ? Formatters.date(paymentDueDate!)
                          : 'Select payment due date...',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: paymentDueDate != null
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: paymentDueDate != null ? null : AppColors.grey,
                      ),
                    ),
                  ),
                ),
              ),
              if (paymentDueDate != null) ...[
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Clear Due Date',
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => onPaymentDueDateChanged(null),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: _quickDays
                .map(
                  (d) => ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text('+$d Days', style: const TextStyle(fontSize: 11)),
                    onPressed: () => onPaymentDueDateChanged(
                      selectedDate.add(Duration(days: d)),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.tune, size: 15, color: AppColors.primary),
              const SizedBox(width: 6),
              const Text(
                'Custom Days:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 72,
                child: TextField(
                  controller: customDaysController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 12),
                  decoration: const InputDecoration(
                    hintText: 'e.g. 75',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: const Text('+ Set', style: TextStyle(fontSize: 11)),
                onPressed: () {
                  final n = int.tryParse(customDaysController.text.trim());
                  if (n != null && n > 0) {
                    onPaymentDueDateChanged(
                      selectedDate.add(Duration(days: n)),
                    );
                    customDaysController.clear();
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

