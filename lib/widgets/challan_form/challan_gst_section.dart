import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/challan_entry.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';

/// GST Bill checkbox, company bill prefix selector (`JK`, `OM`, `MK`, `KK`),
/// GST rate selector (`5%..28%`), and manual/auto GST amount inputs.
class ChallanGstSection extends StatelessWidget {
  final bool hasGst;
  final String? activePrefix;
  final TextEditingController gstBillNoController;
  final TextEditingController gstPercentageController;
  final TextEditingController gstAmountController;
  final ValueNotifier<int> calcVersion;
  final String Function() calcHintBuilder;
  final ValueChanged<bool> onToggleGst;
  final ValueChanged<String> onSelectPrefix;
  final ValueChanged<String> onGstBillNoChanged;
  final VoidCallback onRateChanged;
  final ValueChanged<String> onRateChipSelected;
  final ValueChanged<String> onManualGstAmountChanged;
  final void Function(
    TextEditingController controller,
    FocusNode focusNode,
    VoidCallback onEditingComplete,
  ) onGstFieldBinding;

  const ChallanGstSection({
    super.key,
    required this.hasGst,
    required this.activePrefix,
    required this.gstBillNoController,
    required this.gstPercentageController,
    required this.gstAmountController,
    required this.calcVersion,
    required this.calcHintBuilder,
    required this.onToggleGst,
    required this.onSelectPrefix,
    required this.onGstBillNoChanged,
    required this.onRateChanged,
    required this.onRateChipSelected,
    required this.onManualGstAmountChanged,
    required this.onGstFieldBinding,
  });

  @override
  Widget build(BuildContext context) {
    final prefixes = context
        .watch<ChallanProvider>()
        .firms
        .map((f) => f.name.trim().toUpperCase())
        .where((s) => s.isNotEmpty)
        .toList();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: hasGst
            ? AppColors.primary.withValues(alpha: 0.05)
            : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: hasGst
              ? AppColors.primary.withValues(alpha: 0.35)
              : AppColors.dividerLine(context, alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                  value: hasGst,
                  activeColor: AppColors.primary,
                  onChanged: (val) => onToggleGst(val ?? false),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => onToggleGst(!hasGst),
                child: const Text(
                  'Apply GST Bill',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
              ),
              const Spacer(),
            ],
          ),
          if (hasGst) ...[
            const SizedBox(height: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Firm Name: ',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.grey,
                      ),
                    ),
                    ...prefixes.map((prefix) {
                      final isSelected = activePrefix == prefix;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          onTap: () => onSelectPrefix(prefix),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.primary.withValues(alpha: 0.35),
                                width: isSelected ? 1.5 : 1.0,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.25),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1.5),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isSelected) ...[
                                  const Icon(
                                    Icons.check,
                                    size: 12,
                                    color: AppColors.white,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  prefix,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected
                                        ? AppColors.white
                                        : AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
                const SizedBox(height: 8),
                Autocomplete<String>(
                  initialValue: TextEditingValue(text: gstBillNoController.text),
                  optionsBuilder: (TextEditingValue textVal) {
                    final q = textVal.text.trim().toUpperCase();
                    if (q.isEmpty) return prefixes;
                    return prefixes
                        .where((p) => p.startsWith(q) || q.startsWith(p));
                  },
                  onSelected: onSelectPrefix,
                  optionsViewBuilder: (context, onOptionSelected, options) {
                    return Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        elevation: 6,
                        borderRadius: BorderRadius.circular(10),
                        color: Theme.of(context).cardColor,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxHeight: 200,
                            maxWidth: 260,
                          ),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(options.length, (index) {
                                final opt = options.elementAt(index);
                                return Builder(
                                  builder: (optContext) {
                                    final isHighlighted =
                                        AutocompleteHighlightedOption.of(
                                              optContext,
                                            ) ==
                                            index;
                                    return Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isHighlighted
                                            ? AppColors.primary
                                                .withValues(alpha: 0.14)
                                            : AppColors.transparent,
                                        borderRadius: BorderRadius.circular(8),
                                        border: isHighlighted
                                            ? Border.all(
                                                color: AppColors.primary,
                                                width: 1.2,
                                              )
                                            : null,
                                      ),
                                      child: ListTile(
                                        dense: true,
                                        title: Text(
                                          opt,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: isHighlighted
                                                ? AppColors.primary
                                                : null,
                                          ),
                                        ),
                                        onTap: () => onOptionSelected(opt),
                                      ),
                                    );
                                  },
                                );
                              }),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  fieldViewBuilder:
                      (context, controller, focusNode, onEditingComplete) {
                    onGstFieldBinding(controller, focusNode, onEditingComplete);
                    if (gstBillNoController.text.isNotEmpty &&
                        controller.text.isEmpty) {
                      controller.text = gstBillNoController.text;
                    }
                    return TextFormField(
                      controller: controller,
                      focusNode: focusNode,
                      validator: (_) => null,
                      textInputAction: TextInputAction.next,
                      onFieldSubmitted: (_) => onEditingComplete(),
                      onChanged: onGstBillNoChanged,
                      inputFormatters: const [
                        DynamicCaseTextInputFormatter(
                          TextCasingStyle.uppercase,
                        ),
                      ],
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'GST Bill No.',
                        prefixIcon: Icon(Icons.receipt_long, size: 18),
                        hintText: 'e.g. JK-101, OM-045, MK-99, KK-12',
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
