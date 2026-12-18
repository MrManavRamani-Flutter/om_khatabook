import 'package:flutter/material.dart';
import '../../models/challan_entry.dart';
import '../../models/party.dart';
import '../../theme/app_colors.dart';

/// Party / Business Autocomplete input with quick-add button, highlighted
/// keyboard scroll support, and locked-selection state.
class ChallanPartyAutocompleteField extends StatelessWidget {
  final List<Party> parties;
  final TextCasingStyle casingStyle;
  final Party? selectedParty;
  final TextEditingController partySearchController;
  final ValueChanged<Party> onSelected;
  final VoidCallback onUnlock;
  final VoidCallback onClearQuery;
  final VoidCallback? onQuickAddParty;
  final bool showQuickAddButton;
  final bool compact;
  final void Function(
    TextEditingController controller,
    FocusNode focusNode,
    VoidCallback onEditingComplete,
  ) onFieldBinding;

  const ChallanPartyAutocompleteField({
    super.key,
    required this.parties,
    required this.casingStyle,
    required this.selectedParty,
    required this.partySearchController,
    required this.onSelected,
    required this.onUnlock,
    required this.onClearQuery,
    this.onQuickAddParty,
    this.showQuickAddButton = false,
    this.compact = false,
    required this.onFieldBinding,
  });

  Party? _findBestMatch(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    return parties.cast<Party?>().firstWhere(
      (p) => p?.name.trim().toLowerCase() == q,
      orElse: () => parties.cast<Party?>().firstWhere(
        (p) => p?.name.trim().toLowerCase().startsWith(q) ?? false,
        orElse: () => parties.cast<Party?>().firstWhere(
          (p) =>
              (p?.name.trim().toLowerCase().contains(q) ?? false) ||
              (p?.phone.contains(q) ?? false),
          orElse: () => null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Autocomplete<Party>(
            initialValue: TextEditingValue(text: partySearchController.text),
            displayStringForOption: (Party p) => casingStyle.apply(p.name),
            optionsBuilder: (TextEditingValue textEditingValue) {
              if (textEditingValue.text.isEmpty) return parties;
              final q = textEditingValue.text.trim().toLowerCase();
              final startsWith =
                  parties.where((p) => p.name.toLowerCase().startsWith(q));
              final contains = parties.where(
                (p) =>
                    !p.name.toLowerCase().startsWith(q) &&
                    (p.name.toLowerCase().contains(q) || p.phone.contains(q)),
              );
              return [...startsWith, ...contains];
            },
            optionsViewBuilder: (context, onOptionSelected, options) {
              final optionList = options.toList(growable: false);
              return Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(10),
                  color: Theme.of(context).cardColor,
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxHeight: 260, maxWidth: 400),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(optionList.length, (index) {
                          final party = optionList[index];
                          final displayName = casingStyle.apply(party.name);
                          return Builder(
                            builder: (optContext) {
                              final isHighlighted =
                                  AutocompleteHighlightedOption.of(optContext) ==
                                      index;
                              return HighlightedScrollOption(
                                isHighlighted: isHighlighted,
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isHighlighted
                                        ? AppColors.primary
                                            .withValues(alpha: 0.16)
                                        : AppColors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                    border: isHighlighted
                                        ? Border.all(
                                            color: AppColors.primary,
                                            width: 1.4,
                                          )
                                        : null,
                                  ),
                                  child: ListTile(
                                    dense: true,
                                    leading: Icon(
                                      Icons.business,
                                      size: 18,
                                      color: isHighlighted
                                          ? AppColors.primary
                                          : null,
                                    ),
                                    title: Text(
                                      displayName,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: isHighlighted
                                            ? AppColors.primary
                                            : null,
                                      ),
                                    ),
                                    subtitle: party.phone.isNotEmpty ||
                                            party.gstNumber.isNotEmpty
                                        ? Text(
                                            [
                                              if (party.phone.isNotEmpty)
                                                party.phone,
                                              if (party.gstNumber.isNotEmpty)
                                                'GST: ${party.gstNumber}',
                                            ].join(' • '),
                                            style: const TextStyle(fontSize: 11),
                                          )
                                        : null,
                                    onTap: () => onOptionSelected(party),
                                  ),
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
            onSelected: onSelected,
            fieldViewBuilder:
                (context, controller, focusNode, onEditingComplete) {
              onFieldBinding(controller, focusNode, onEditingComplete);
              final isLocked = selectedParty != null;

              if (isLocked) {
                final formatted = casingStyle.apply(selectedParty!.name);
                if (controller.text != formatted) {
                  controller.text = formatted;
                  partySearchController.text = formatted;
                }
              }

              return TextFormField(
                controller: controller,
                focusNode: focusNode,
                readOnly: isLocked,
                textInputAction: TextInputAction.next,
                onChanged: (val) {
                  if (selectedParty == null) {
                    partySearchController.text = val;
                  }
                },
                inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
                textCapitalization: casingStyle == TextCasingStyle.uppercase
                    ? TextCapitalization.characters
                    : (casingStyle == TextCasingStyle.titleCase
                        ? TextCapitalization.words
                        : TextCapitalization.none),
                style: TextStyle(fontSize: compact ? 12.5 : 13),
                decoration: InputDecoration(
                  labelText: isLocked
                      ? (compact ? 'Party (Locked) *' : 'Selected Party (Locked) *')
                      : (compact ? 'Party *' : 'Party / Business Name *'),
                  isDense: true,
                  labelStyle: compact ? const TextStyle(fontSize: 12) : null,
                  floatingLabelStyle:
                      compact ? const TextStyle(fontSize: 11) : null,
                  hintStyle: compact ? const TextStyle(fontSize: 12) : null,
                  contentPadding: compact
                      ? const EdgeInsets.symmetric(horizontal: 9, vertical: 10)
                      : null,
                  prefixIconConstraints: compact
                      ? const BoxConstraints(minWidth: 28, minHeight: 28, maxHeight: 28)
                      : null,
                  prefixIcon: Icon(
                    isLocked ? Icons.verified : Icons.business,
                    size: compact ? 14 : 18,
                    color: isLocked ? AppColors.successText : null,
                  ),
                  suffixIconConstraints: compact
                      ? const BoxConstraints(minWidth: 24, minHeight: 26, maxHeight: 28)
                      : null,
                  suffixIcon: isLocked
                      ? ExcludeFocus(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                margin: const EdgeInsets.only(right: 2),
                                padding: EdgeInsets.symmetric(
                                  horizontal: compact ? 5 : 6,
                                  vertical: compact ? 1.5 : 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.successText
                                      .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: AppColors.successText
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_circle,
                                      size: compact ? 10.5 : 12,
                                      color: AppColors.successText,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      'Locked',
                                      style: TextStyle(
                                        fontSize: compact ? 9.5 : 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.successText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.close, size: compact ? 15 : 17),
                                tooltip: 'Change / Unselect Party',
                                padding: EdgeInsets.zero,
                                constraints: BoxConstraints(
                                  minWidth: compact ? 24 : 28,
                                  minHeight: compact ? 24 : 28,
                                ),
                                onPressed: () {
                                  controller.clear();
                                  onUnlock();
                                },
                              ),
                            ],
                          ),
                        )
                      : (controller.text.isNotEmpty
                          ? ExcludeFocus(
                              child: IconButton(
                                icon: Icon(Icons.clear, size: compact ? 15 : 17),
                                tooltip: 'Clear Query',
                                padding: EdgeInsets.zero,
                                constraints: BoxConstraints(
                                  minWidth: compact ? 24 : 28,
                                  minHeight: compact ? 24 : 28,
                                ),
                                onPressed: () {
                                  controller.clear();
                                  onClearQuery();
                                },
                              ),
                            )
                          : null),
                  hintText: casingStyle.apply('Type to search or select party...'),
                ),
                onFieldSubmitted: (val) {
                  onEditingComplete();
                  if (selectedParty != null) return;
                  final match = _findBestMatch(val);
                  if (match != null) {
                    onSelected(match);
                  }
                },
                validator: (v) {
                  if (selectedParty == null) {
                    return 'Please select a party from suggestions.';
                  }
                  if (v == null || v.trim().isEmpty) {
                    return 'Party name is required';
                  }
                  return null;
                },
              );
            },
          ),
        ),
        if (showQuickAddButton && onQuickAddParty != null) ...[
          const SizedBox(width: 6),
          ExcludeFocus(
            child: SizedBox(
              width: compact ? 34 : 40,
              height: compact ? 34 : 44,
              child: IconButton.filledTonal(
                tooltip: 'Pre-add New Party',
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: Icon(Icons.person_add, size: compact ? 16 : 18),
                onPressed: onQuickAddParty,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Ensures keyboard-highlighted `Autocomplete` options scroll visibly into view.
class HighlightedScrollOption extends StatefulWidget {
  final bool isHighlighted;
  final Widget child;

  const HighlightedScrollOption({
    super.key,
    required this.isHighlighted,
    required this.child,
  });

  @override
  State<HighlightedScrollOption> createState() =>
      _HighlightedScrollOptionState();
}

class _HighlightedScrollOptionState extends State<HighlightedScrollOption> {
  void _scrollIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 60),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.isHighlighted) {
      _scrollIntoView();
    }
  }

  @override
  void didUpdateWidget(covariant HighlightedScrollOption oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isHighlighted && widget.isHighlighted) {
      _scrollIntoView();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
