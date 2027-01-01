import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Formats a [DateTime] as `DD/MM/YYYY`.
String formatDateDmy(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  final y = date.year.toString().padLeft(4, '0');
  return '$d/$m/$y';
}

/// Parses `DD/MM/YYYY` or `DD/MM/YY` (auto-expanding `YY` -> `20YY`) into a [DateTime].
/// Returns `null` if incomplete or invalid.
DateTime? parseDateDmy(String input) {
  final trimmed = input.trim();
  final match =
      RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{2}|\d{4})$').firstMatch(trimmed);
  if (match == null) return null;

  final day = int.tryParse(match.group(1)!);
  final month = int.tryParse(match.group(2)!);
  var year = int.tryParse(match.group(3)!);
  if (day == null || month == null || year == null) return null;
  if (match.group(3)!.length == 2) {
    year += 2000;
  }
  if (year < 1900 || year > 2100 || month < 1 || month > 12 || day < 1) {
    return null;
  }

  final candidate = DateTime(year, month, day);
  if (candidate.year != year ||
      candidate.month != month ||
      candidate.day != day) {
    return null;
  }
  return candidate;
}

/// Automatically inserts `/` separators as the user types digits in `DD/MM/YYYY` order.
/// E.g., `18` -> `18/`, `1812` -> `18/12/`, `18122026` -> `18/12/2026`.
class DateSlashTextInputFormatter extends TextInputFormatter {
  const DateSlashTextInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final isDeleting = newValue.text.length < oldValue.text.length;
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    // If the user pressed backspace on a trailing '/', remove the preceding digit too
    // so they are never trapped on the auto-inserted slash.
    if (isDeleting &&
        oldValue.text.endsWith('/') &&
        !newValue.text.endsWith('/') &&
        digits == oldValue.text.replaceAll(RegExp(r'[^0-9]'), '') &&
        digits.isNotEmpty) {
      digits = digits.substring(0, digits.length - 1);
    }

    if (digits.length > 8) {
      digits = digits.substring(0, 8);
    }

    final buf = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      buf.write(digits[i]);
      if ((i == 1 || i == 3) &&
          (i + 1 < digits.length || (!isDeleting && digits.length == i + 1))) {
        buf.write('/');
      }
    }

    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Direct-typing `DD/MM/YYYY` date field with automatic `/` insertion and optional calendar picker.
class AppDateInputField extends StatefulWidget {
  final String labelText;
  final DateTime? selectedDate;
  final ValueChanged<DateTime?> onDateChanged;
  final bool requiredField;
  final bool allowClear;
  final bool isDense;
  final bool compact;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final DateTime? initialPickerDate;

  const AppDateInputField({
    super.key,
    required this.labelText,
    required this.selectedDate,
    required this.onDateChanged,
    this.requiredField = true,
    this.allowClear = false,
    this.isDense = true,
    this.compact = false,
    this.textInputAction = TextInputAction.next,
    this.onFieldSubmitted,
    this.initialPickerDate,
  });

  @override
  State<AppDateInputField> createState() => _AppDateInputFieldState();
}

class _AppDateInputFieldState extends State<AppDateInputField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _internalUpdate = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.selectedDate != null ? formatDateDmy(widget.selectedDate!) : '',
    );
    _focusNode = FocusNode()..addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus) {
      _normalizeShortYearIfValid();
    }
  }

  void _normalizeShortYearIfValid() {
    final parsed = parseDateDmy(_controller.text);
    if (parsed == null) return;
    final formatted = formatDateDmy(parsed);
    if (_controller.text != formatted) {
      _internalUpdate = true;
      _controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
      widget.onDateChanged(parsed);
    }
  }

  @override
  void didUpdateWidget(covariant AppDateInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedDate != oldWidget.selectedDate && !_internalUpdate) {
      final target =
          widget.selectedDate != null ? formatDateDmy(widget.selectedDate!) : '';
      if (_controller.text != target) {
        _controller.value = TextEditingValue(
          text: target,
          selection: TextSelection.collapsed(offset: target.length),
        );
      }
    }
    _internalUpdate = false;
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openCalendar() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.selectedDate ?? widget.initialPickerDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2050),
    );
    if (picked != null && mounted) {
      _internalUpdate = true;
      final formatted = formatDateDmy(picked);
      _controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
      widget.onDateChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: TextInputType.datetime,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: (v) {
        _normalizeShortYearIfValid();
        widget.onFieldSubmitted?.call(v);
      },
      inputFormatters: const [DateSlashTextInputFormatter()],
      style: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: widget.compact ? 12.5 : 13,
      ),
      decoration: InputDecoration(
        labelText: widget.labelText,
        hintText: 'DD/MM/YYYY',
        isDense: widget.isDense,
        labelStyle: widget.compact ? const TextStyle(fontSize: 12) : null,
        floatingLabelStyle: widget.compact ? const TextStyle(fontSize: 11) : null,
        hintStyle: widget.compact ? const TextStyle(fontSize: 12) : null,
        contentPadding: widget.compact
            ? const EdgeInsets.symmetric(horizontal: 9, vertical: 10)
            : null,
        prefixIcon: widget.compact
            ? null
            : const Icon(Icons.calendar_today, size: 17),
        suffixIconConstraints: widget.compact
            ? const BoxConstraints(minWidth: 26, minHeight: 26, maxHeight: 28)
            : null,
        suffixIcon: ExcludeFocus(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.allowClear && _controller.text.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.clear, size: 15),
                  tooltip: 'Clear Date',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                  onPressed: () {
                    _internalUpdate = true;
                    _controller.clear();
                    widget.onDateChanged(null);
                  },
                ),
              IconButton(
                icon: Icon(Icons.date_range, size: widget.compact ? 15 : 17),
                tooltip: 'Pick from Calendar',
                padding: EdgeInsets.zero,
                constraints: BoxConstraints(
                  minWidth: widget.compact ? 24 : 30,
                  minHeight: widget.compact ? 24 : 30,
                ),
                onPressed: _openCalendar,
              ),
            ],
          ),
        ),
      ),
      onChanged: (val) {
        if (val.trim().isEmpty && !widget.requiredField) {
          _internalUpdate = true;
          widget.onDateChanged(null);
          return;
        }
        final parsed = parseDateDmy(val);
        if (parsed != null) {
          _internalUpdate = true;
          widget.onDateChanged(parsed);
        }
      },
      validator: (val) {
        final text = (val ?? '').trim();
        if (text.isEmpty) {
          return widget.requiredField ? 'Date required (DD/MM/YYYY)' : null;
        }
        if (parseDateDmy(text) == null) {
          return 'Invalid DD/MM/YYYY';
        }
        return null;
      },
    );
  }
}

