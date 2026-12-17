import 'package:flutter/material.dart';
import '../../utils/app_shortcuts.dart';
import '../selectable_table_row.dart';

/// Centralized Search TextField supporting `Cmd/Ctrl + F` global focus,
/// optional table Up/Down arrow navigation via [SearchTableArrowWrapper], and Esc clear.
class AppSearchField extends StatefulWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String hintText;
  final String currentQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final ValueChanged<String>? onSubmitted;
  final int? tableItemCount;
  final int? selectedTableIndex;
  final ValueChanged<int>? onSelectTableIndex;
  final bool registerGlobalSearchShortcut;

  const AppSearchField({
    super.key,
    this.controller,
    this.focusNode,
    required this.hintText,
    required this.currentQuery,
    required this.onChanged,
    required this.onClear,
    this.onSubmitted,
    this.tableItemCount,
    this.selectedTableIndex,
    this.onSelectTableIndex,
    this.registerGlobalSearchShortcut = true,
  });

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  FocusNode? _ownedFocusNode;

  FocusNode get _effectiveFocusNode => widget.focusNode ?? _ownedFocusNode!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _ownedFocusNode = FocusNode();
    }
    if (widget.registerGlobalSearchShortcut) {
      AppShortcuts.registerSearchFocus(_effectiveFocusNode);
    }
  }

  @override
  void didUpdateWidget(covariant AppSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.registerGlobalSearchShortcut) {
      AppShortcuts.registerSearchFocus(_effectiveFocusNode);
    }
  }

  @override
  void dispose() {
    AppShortcuts.unregisterSearchFocus(_effectiveFocusNode);
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textField = TextField(
      controller: widget.controller,
      focusNode: _effectiveFocusNode,
      decoration: InputDecoration(
        hintText: widget.hintText,
        prefixIcon: const Icon(Icons.search, size: 19),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        suffixIcon: widget.currentQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, size: 17),
                onPressed: widget.onClear,
              )
            : null,
      ),
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
    );

    if (widget.tableItemCount != null && widget.onSelectTableIndex != null) {
      return SearchTableArrowWrapper(
        itemCount: widget.tableItemCount!,
        selectedIndex: widget.selectedTableIndex,
        onSelectIndex: widget.onSelectTableIndex!,
        onClear: widget.onClear,
        child: textField,
      );
    }

    return textField;
  }
}
