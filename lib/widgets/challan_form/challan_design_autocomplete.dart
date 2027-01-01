import 'package:flutter/material.dart';
import '../../models/challan_entry.dart';
import '../../models/repeated_design.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';

/// Party-filtered Design No. autocomplete field that suggests saved
/// [RepeatedDesign] presets and auto-fills Design No., Description, Size, and Rate.
class ChallanDesignAutocompleteField extends StatefulWidget {
  final TextEditingController controller;
  final List<RepeatedDesign> designs;
  final TextCasingStyle casingStyle;
  final bool useCompact;
  final ValueChanged<RepeatedDesign> onDesignSelected;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onFieldSubmitted;

  const ChallanDesignAutocompleteField({
    super.key,
    required this.controller,
    required this.designs,
    required this.casingStyle,
    required this.useCompact,
    required this.onDesignSelected,
    this.onChanged,
    this.onFieldSubmitted,
  });

  @override
  State<ChallanDesignAutocompleteField> createState() =>
      _ChallanDesignAutocompleteFieldState();
}

class _ChallanDesignAutocompleteFieldState
    extends State<ChallanDesignAutocompleteField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const compactPadding = EdgeInsets.symmetric(horizontal: 9, vertical: 10);
    const compactLabelStyle = TextStyle(fontSize: 12);
    const compactFloatingLabelStyle = TextStyle(fontSize: 11);
    const compactHintStyle = TextStyle(fontSize: 12);

    return RawAutocomplete<RepeatedDesign>(
      textEditingController: widget.controller,
      focusNode: _focusNode,
      displayStringForOption: (d) => d.designNo.trim().toUpperCase(),
      optionsBuilder: (TextEditingValue textEditingValue) {
        if (widget.designs.isEmpty) {
          return const Iterable<RepeatedDesign>.empty();
        }
        final q = textEditingValue.text.trim().toLowerCase();
        if (q.isEmpty) return widget.designs;
        final starts = widget.designs.where(
          (d) => d.designNo.trim().toLowerCase().startsWith(q),
        );
        final contains = widget.designs.where(
          (d) =>
              !d.designNo.trim().toLowerCase().startsWith(q) &&
              (d.designNo.trim().toLowerCase().contains(q) ||
                  d.description.trim().toLowerCase().contains(q) ||
                  d.size.trim().toLowerCase().contains(q)),
        );
        return [...starts, ...contains];
      },
      onSelected: (RepeatedDesign selection) {
        widget.onDesignSelected(selection);
      },
      fieldViewBuilder: (
        context,
        textEditingController,
        focusNode,
        onFieldSubmitted,
      ) {
        return TextFormField(
          validator: (_) => null,
          controller: textEditingController,
          focusNode: focusNode,
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) {
            if (widget.onFieldSubmitted != null) {
              widget.onFieldSubmitted!();
            } else {
              FocusScope.of(context).nextFocus();
            }
          },
          style: TextStyle(fontSize: widget.useCompact ? 12.5 : 13),
          inputFormatters: const [
            DynamicCaseTextInputFormatter(TextCasingStyle.uppercase),
          ],
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: widget.useCompact ? 'Design' : 'Design No.',
            isDense: true,
            labelStyle: widget.useCompact ? compactLabelStyle : null,
            floatingLabelStyle:
                widget.useCompact ? compactFloatingLabelStyle : null,
            hintStyle: widget.useCompact ? compactHintStyle : null,
            contentPadding: widget.useCompact ? compactPadding : null,
            prefixIcon: widget.useCompact
                ? null
                : const Icon(Icons.style_outlined, size: 17),
            suffixIcon: widget.designs.isNotEmpty
                ? Tooltip(
                    message:
                        '${widget.designs.length} saved design(s) for this party',
                    child: Icon(
                      Icons.auto_awesome_outlined,
                      size: 14,
                      color: AppColors.primary.withValues(alpha: 0.75),
                    ),
                  )
                : null,
            suffixIconConstraints:
                const BoxConstraints(minWidth: 26, minHeight: 26),
            hintText: 'D-101',
          ),
          onChanged: widget.onChanged,
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        final optionList = options.toList(growable: false);
        if (optionList.isEmpty) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(10),
            color: Theme.of(context).cardColor,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxHeight: 240,
                maxWidth: 380,
                minWidth: 280,
              ),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shrinkWrap: true,
                itemCount: optionList.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  color: AppColors.dividerLine(context, alpha: 0.12),
                ),
                itemBuilder: (context, index) {
                  final d = optionList[index];
                  final isHighlighted =
                      AutocompleteHighlightedOption.of(context) == index;
                  return InkWell(
                    onTap: () => onSelected(d),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      color: isHighlighted
                          ? AppColors.primary.withValues(alpha: 0.12)
                          : null,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              d.designNo.trim().toUpperCase(),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (d.description.trim().isNotEmpty)
                                  Text(
                                    widget.casingStyle.apply(d.description),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                if (d.size.trim().isNotEmpty)
                                  Text(
                                    'Size: ${widget.casingStyle.apply(d.size)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: AppColors.mutedBodyText(context),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            Formatters.currency(d.fixedRate),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.cashInGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
