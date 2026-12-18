import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../constants/app_strings.dart';
import '../../theme/app_colors.dart';
import '../common/app_ui.dart';

/// Formats a [description] with one or more [selectedSizes] ordered according to [masterSizes].
///
/// Examples:
/// - `TOP` + `['32']` -> `TOP - 32`
/// - `TOP` + `['24','26','28','30','32','34','36']` -> `TOP (24 TO 36)`
/// - `TOP` + `['20','24','30','40']` (non-contiguous) -> `TOP (20 + 24 + 30 + 40)`
String formatDescriptionWithSizes(
  String description,
  List<String> selectedSizes,
  List<String> masterSizes, {
  bool preferPlusList = false,
}) {
  final desc = description.trim();
  if (desc.isEmpty) return '';

  // Preserve masterSizes ordering first, then any custom sizes in selection order.
  final ordered = <String>[];
  final selectedSet = selectedSizes.map((s) => s.trim()).where((s) => s.isNotEmpty).toSet();
  for (final m in masterSizes) {
    if (selectedSet.contains(m) && !ordered.contains(m)) {
      ordered.add(m);
    }
  }
  for (final s in selectedSizes) {
    final clean = s.trim();
    if (clean.isNotEmpty && !ordered.contains(clean)) {
      ordered.add(clean);
    }
  }

  if (ordered.isEmpty) return desc;
  if (ordered.length == 1) return '$desc - ${ordered.first}';

  // Check if all selected sizes form a contiguous slice of [masterSizes].
  final indices = <int>[];
  bool allInMaster = true;
  for (final s in ordered) {
    final idx = masterSizes.indexOf(s);
    if (idx == -1) {
      allInMaster = false;
      break;
    }
    indices.add(idx);
  }

  if (!preferPlusList && allInMaster && indices.length >= 2) {
    indices.sort();
    bool isContiguous = true;
    for (int i = 1; i < indices.length; i++) {
      if (indices[i] != indices[i - 1] + 1) {
        isContiguous = false;
        break;
      }
    }
    if (isContiguous) {
      return '$desc (${masterSizes[indices.first]} TO ${masterSizes[indices.last]})';
    }
  }

  return '$desc (${ordered.join(' + ')})';
}

/// Builds smart Autocomplete suggestions for `Desc / Size` even when the user types
/// custom odd/even sizes or inline ranges like `TOP (23 TO 30)`, `TOP 23 30`, or `TOP 20+24+30`.
List<String> buildDynamicDescriptionSuggestions(
  String rawInput,
  List<String> masterDescriptions,
  List<String> combinedOptions,
) {
  final raw = rawInput.trim();
  if (raw.isEmpty) return combinedOptions.take(25).toList();

  final lower = raw.toLowerCase();
  final dynamicMatches = <String>[];

  // Match pattern: <desc> followed by numbers / range separators like `(23 TO 30)`, `23-30`, `20+24+30`, `23 30`
  final firstDigitIdx = raw.indexOf(RegExp(r'[\d(]'));
  if (firstDigitIdx > 0) {
    final descPart = raw.substring(0, firstDigitIdx).replaceAll(RegExp(r'[-:]+$'), '').trim();
    final restPart = raw.substring(firstDigitIdx);
    final nums = RegExp(r'\d+(?:\.\d+)?')
        .allMatches(restPart)
        .map((m) => m.group(0)!)
        .toList();

    if (descPart.isNotEmpty && nums.isNotEmpty) {
      final upperDesc = descPart.toUpperCase();
      if (nums.length == 1) {
        dynamicMatches.add('$upperDesc - ${nums.first}');
      } else if (nums.length == 2) {
        final hasPlus = restPart.contains('+');
        if (hasPlus) {
          dynamicMatches.add('$upperDesc (${nums.join(' + ')})');
          dynamicMatches.add('$upperDesc (${nums.first} TO ${nums.last})');
        } else {
          dynamicMatches.add('$upperDesc (${nums.first} TO ${nums.last})');
          dynamicMatches.add('$upperDesc (${nums.join(' + ')})');
        }
      } else {
        dynamicMatches.add('$upperDesc (${nums.join(' + ')})');
      }
    }
  }

  final tokens = lower
      .replaceAll(RegExp(r'[()+,]'), ' ')
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty && t != 'to')
      .toList();

  final presetMatches = combinedOptions.where((opt) {
    final optLower = opt.toLowerCase();
    return tokens.every((t) => optLower.contains(t));
  }).take(25);

  final result = <String>[];
  for (final d in dynamicMatches) {
    if (!result.contains(d)) result.add(d);
  }
  for (final p in presetMatches) {
    if (!result.contains(p)) result.add(p);
  }
  return result.take(30).toList();
}

/// Interactive picker allowing one Description + multiple Farma Sizes (or a To-From range),
/// plus appending multiple Description-Size groups (e.g. `TOP (24 TO 36), KALLI (20 TO 40)`).
class DescriptionMultiSizeDialog extends StatefulWidget {
  final List<String> descriptions;
  final List<String> sizes;
  final String initialText;

  const DescriptionMultiSizeDialog({
    super.key,
    required this.descriptions,
    required this.sizes,
    this.initialText = '',
  });

  static Future<String?> show(
    BuildContext context, {
    required List<String> descriptions,
    required List<String> sizes,
    String initialText = '',
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => DescriptionMultiSizeDialog(
        descriptions: descriptions,
        sizes: sizes,
        initialText: initialText,
      ),
    );
  }

  @override
  State<DescriptionMultiSizeDialog> createState() =>
      _DescriptionMultiSizeDialogState();
}

class _DescriptionMultiSizeDialogState
    extends State<DescriptionMultiSizeDialog> {
  late String _selectedDesc;
  final Set<String> _selectedSizes = {};
  final List<String> _customSizes = [];
  final TextEditingController _customSizeController = TextEditingController();
  late String _accumulatedText;
  String? _rangeAnchor;
  bool _preferPlusList = false;

  @override
  void initState() {
    super.initState();
    _selectedDesc =
        widget.descriptions.isNotEmpty ? widget.descriptions.first : '';
    _accumulatedText = widget.initialText.trim();
    _tryPreselectSingleGroup(_accumulatedText);
  }

  @override
  void dispose() {
    _customSizeController.dispose();
    super.dispose();
  }

  void _tryPreselectSingleGroup(String text) {
    if (text.isEmpty || text.contains(',')) return;
    final rangeMatch = RegExp(r'^(.+?)\s*\((.+?)\s+TO\s+(.+?)\)$', caseSensitive: false)
        .firstMatch(text);
    if (rangeMatch != null) {
      final desc = rangeMatch.group(1)!.trim();
      final from = rangeMatch.group(2)!.trim();
      final to = rangeMatch.group(3)!.trim();
      final i1 = widget.sizes.indexOf(from);
      final i2 = widget.sizes.indexOf(to);
      if (widget.descriptions.contains(desc) && i1 != -1 && i2 != -1) {
        _selectedDesc = desc;
        final low = i1 < i2 ? i1 : i2;
        final high = i1 > i2 ? i1 : i2;
        for (int i = low; i <= high; i++) {
          _selectedSizes.add(widget.sizes[i]);
        }
        _accumulatedText = '';
        return;
      }
    }
    final plusMatch = RegExp(r'^(.+?)\s*\((.+?)\)$').firstMatch(text);
    if (plusMatch != null) {
      final desc = plusMatch.group(1)!.trim();
      final parts = plusMatch.group(2)!.split(RegExp(r'\s*[+,]\s*')).where((s) => s.isNotEmpty).toList();
      if (widget.descriptions.contains(desc) && parts.isNotEmpty) {
        _selectedDesc = desc;
        for (final p in parts) {
          if (!widget.sizes.contains(p) && !_customSizes.contains(p)) {
            _customSizes.add(p);
          }
          _selectedSizes.add(p);
        }
        _accumulatedText = '';
        return;
      }
    }
    final singleMatch = RegExp(r'^(.+?)\s*-\s*(.+?)$').firstMatch(text);
    if (singleMatch != null) {
      final desc = singleMatch.group(1)!.trim();
      final sz = singleMatch.group(2)!.trim();
      if (widget.descriptions.contains(desc) && sz.isNotEmpty) {
        _selectedDesc = desc;
        if (!widget.sizes.contains(sz) && !_customSizes.contains(sz)) {
          _customSizes.add(sz);
        }
        _selectedSizes.add(sz);
        _accumulatedText = '';
      }
    }
  }

  void _addCustomSize() {
    final val = _customSizeController.text.trim().toUpperCase();
    if (val.isEmpty) return;
    setState(() {
      if (!widget.sizes.contains(val) && !_customSizes.contains(val)) {
        _customSizes.add(val);
      }
      _selectedSizes.add(val);
      _customSizeController.clear();
    });
  }

  String get _currentGroupPreview => formatDescriptionWithSizes(
        _selectedDesc,
        _selectedSizes.toList(),
        [...widget.sizes, ..._customSizes],
        preferPlusList: _preferPlusList,
      );

  void _toggleSize(String size) {
    setState(() {
      if (_selectedSizes.contains(size)) {
        _selectedSizes.remove(size);
        _rangeAnchor = null;
      } else {
        _selectedSizes.add(size);
        _rangeAnchor ??= size;
      }
    });
  }

  void _selectRangeTo(String endSize) {
    final start = _rangeAnchor;
    if (start == null) {
      _toggleSize(endSize);
      return;
    }
    final i1 = widget.sizes.indexOf(start);
    final i2 = widget.sizes.indexOf(endSize);
    if (i1 == -1 || i2 == -1) {
      _toggleSize(endSize);
      return;
    }
    final low = i1 < i2 ? i1 : i2;
    final high = i1 > i2 ? i1 : i2;
    setState(() {
      for (int i = low; i <= high; i++) {
        _selectedSizes.add(widget.sizes[i]);
      }
    });
  }

  void _appendCurrentGroup() {
    final piece = _currentGroupPreview;
    if (piece.isEmpty) return;
    setState(() {
      if (_accumulatedText.isEmpty) {
        _accumulatedText = piece;
      } else {
        _accumulatedText = '$_accumulatedText, $piece';
      }
      _selectedSizes.clear();
      _rangeAnchor = null;
    });
  }

  void _confirmAndClose() {
    final piece = _currentGroupPreview;
    String finalResult = _accumulatedText;
    if (piece.isNotEmpty && _selectedSizes.isNotEmpty) {
      finalResult =
          finalResult.isEmpty ? piece : '$finalResult, $piece';
    } else if (finalResult.isEmpty && piece.isNotEmpty) {
      finalResult = piece;
    }
    Navigator.of(context).pop(finalResult);
  }

  @override
  Widget build(BuildContext context) {
    final preview = _currentGroupPreview;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
        const SingleActivator(LogicalKeyboardKey.enter): _confirmAndClose,
      },
      child: Focus(
        autofocus: true,
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: Row(
            children: [
              Icon(Icons.checklist_rtl, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Select Description & Multi Sizes',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '1. Select Description',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: widget.descriptions.map((d) {
                      final isSel = _selectedDesc == d;
                      return ChoiceChip(
                        label: Text(
                          d,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                isSel ? FontWeight.bold : FontWeight.normal,
                            color: isSel ? AppColors.primary : null,
                          ),
                        ),
                        selected: isSel,
                        selectedColor:
                            AppColors.primary.withValues(alpha: 0.16),
                        onSelected: (_) => setState(() => _selectedDesc = d),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '2. Select Multi Sizes (Tap or Range)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_selectedSizes.isNotEmpty)
                        TextButton(
                          onPressed: () => setState(() {
                            _selectedSizes.clear();
                            _rangeAnchor = null;
                          }),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 24),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Clear Sizes',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tip: Tap first size, then use "To Size" dropdown or tap multiple sizes (e.g. 24 to 36).',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.mutedBodyText(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [...widget.sizes, ..._customSizes].map((s) {
                      final isSel = _selectedSizes.contains(s);
                      return FilterChip(
                        label: Text(
                          s,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                isSel ? FontWeight.bold : FontWeight.normal,
                            color: isSel ? AppColors.cashInGreen : null,
                          ),
                        ),
                        selected: isSel,
                        selectedColor:
                            AppColors.cashInGreen.withValues(alpha: 0.16),
                        checkmarkColor: AppColors.cashInGreen,
                        onSelected: (_) => _toggleSize(s),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      SizedBox(
                        width: 140,
                        child: TextField(
                          controller: _customSizeController,
                          style: const TextStyle(fontSize: 12),
                          decoration: const InputDecoration(
                            hintText: 'Custom size (e.g. 23)',
                            hintStyle: TextStyle(fontSize: 11.5),
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 8,
                            ),
                          ),
                          onSubmitted: (_) => _addCustomSize(),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: _addCustomSize,
                        icon: const Icon(Icons.add, size: 14),
                        label: const Text('Add Size', style: TextStyle(fontSize: 11.5)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                      const Spacer(),
                      FilterChip(
                        label: Text(
                          _preferPlusList ? 'Format: Always (+)' : 'Format: Auto (TO / +)',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                        selected: _preferPlusList,
                        onSelected: (v) => setState(() => _preferPlusList = v),
                      ),
                    ],
                  ),
                  if (widget.sizes.length >= 2) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Text(
                          'Quick Range:',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        DropdownButton<String>(
                          value: _rangeAnchor,
                          hint: const Text(
                            'From',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          isDense: true,
                          items: widget.sizes
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s, style: const TextStyle(fontSize: 12)),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _rangeAnchor = val;
                                _selectedSizes.add(val);
                              });
                            }
                          },
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Text('→', style: TextStyle(fontSize: 12)),
                        ),
                        DropdownButton<String>(
                          value: null,
                          hint: const Text(
                            'To Size',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          isDense: true,
                          items: widget.sizes
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s, style: const TextStyle(fontSize: 12)),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) _selectRangeTo(val);
                          },
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_accumulatedText.isNotEmpty) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Added: $_accumulatedText',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.clear, size: 15),
                                tooltip: 'Clear Added Items',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 22,
                                  minHeight: 22,
                                ),
                                onPressed: () =>
                                    setState(() => _accumulatedText = ''),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                        ],
                        Text(
                          preview.isNotEmpty
                              ? 'Current Selection: $preview'
                              : 'Select Description & Sizes above',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(AppStrings.cancel),
            ),
            AppSecondaryButton(
              icon: Icons.add,
              label: 'Add More (+)',
              onPressed: _selectedSizes.isNotEmpty ? _appendCurrentGroup : null,
            ),
            AppPrimaryButton(
              icon: Icons.check,
              label: 'Set Description',
              onPressed: _confirmAndClose,
            ),
          ],
        ),
      ),
    );
  }
}

