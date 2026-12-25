import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Cross-platform shortcut helper supporting both Windows/Linux (Ctrl) and macOS (Cmd).
class AppShortcuts {
  AppShortcuts._();

  static bool get isMacOS {
    if (kIsWeb) return false;
    try {
      return Platform.isMacOS;
    } catch (_) {
      return false;
    }
  }

  static String get primaryModifierLabel => 'Ctrl';

  /// Binds both `Cmd + key` (macOS) and `Ctrl + key` (Windows/Linux) to [callback].
  static Map<ShortcutActivator, VoidCallback> bothModifiers(
    LogicalKeyboardKey key,
    VoidCallback callback, {
    bool shift = false,
    bool alt = false,
  }) {
    return {
      SingleActivator(key, meta: true, shift: shift, alt: alt): callback,
      SingleActivator(key, control: true, shift: shift, alt: alt): callback,
    };
  }

  /// Centralized search focus registry so `Cmd/Ctrl + F` focuses the active view's search field.
  static FocusNode? _activeSearchFocusNode;

  static void registerSearchFocus(FocusNode node) {
    _activeSearchFocusNode = node;
  }

  static void unregisterSearchFocus(FocusNode node) {
    if (_activeSearchFocusNode == node) {
      _activeSearchFocusNode = null;
    }
  }

  static void focusActiveSearch() {
    final node = _activeSearchFocusNode;
    if (node != null && node.canRequestFocus) {
      node.requestFocus();
    }
  }

  /// Master shortcut reference displayed in the Keyboard Shortcuts Cheat Sheet (F1 / Ctrl+\).
  static const List<({String keys, String description, String category})> cheatSheetItems = [
    (
      keys: 'Ctrl + N',
      description: 'New Challan & Bill Entry',
      category: 'Quick Entries (Anywhere)',
    ),
    (
      keys: 'Ctrl + Shift + P',
      description: 'New Party Entry',
      category: 'Quick Entries (Anywhere)',
    ),
    (
      keys: 'Ctrl + Shift + I',
      description: 'New Cash In (Cashbook) / Income (P&L)',
      category: 'Quick Entries (Anywhere)',
    ),
    (
      keys: 'Ctrl + Shift + O',
      description: 'New Cash Out (Cashbook) / Expense (P&L)',
      category: 'Quick Entries (Anywhere)',
    ),
    (
      keys: 'Ctrl + Shift + L',
      description: 'New Category / Quick Preset Item',
      category: 'Quick Entries (Anywhere)',
    ),
    (
      keys: 'Ctrl + Shift + R',
      description: 'New Payment Receive Entry',
      category: 'Quick Entries (Anywhere)',
    ),
    (
      keys: 'Ctrl + E',
      description: 'Open Export Report (PDF / Excel)',
      category: 'Quick Entries (Anywhere)',
    ),
    (
      keys: 'Ctrl + F',
      description: 'Focus Active Screen Search Box',
      category: 'Navigation',
    ),
    (
      keys: 'Ctrl + 1..8',
      description: 'Switch Sidebar Screen (1: Challans .. 8: Cashbook)',
      category: 'Navigation',
    ),
    (
      keys: 'Ctrl + B',
      description: 'Collapse / Expand Sidebar',
      category: 'Navigation',
    ),
    (
      keys: 'F1 or Ctrl + /',
      description: 'Show This Keyboard Shortcuts Guide',
      category: 'Navigation',
    ),
    (
      keys: '↑ / ↓',
      description: 'Move Table Selection Up / Down (auto-scrolls)',
      category: 'Table Actions',
    ),
    (
      keys: 'PageUp / PageDown',
      description: 'Jump 10 Rows Up / Down',
      category: 'Table Actions',
    ),
    (
      keys: 'Home / End',
      description: 'Jump to First / Last Row',
      category: 'Table Actions',
    ),
    (
      keys: 'Enter',
      description: 'Open / View Selected Row (or pick Autocomplete Party)',
      category: 'Table Actions',
    ),
    (
      keys: 'F2 or E',
      description: 'Edit Selected Row',
      category: 'Table Actions',
    ),
    (
      keys: 'P',
      description: 'Print Tax Invoice (Selected Challan)',
      category: 'Table Actions',
    ),
    (
      keys: 'Del or Ctrl + Backspace',
      description: 'Delete / Move Selected Row to Trash',
      category: 'Table Actions',
    ),
    (
      keys: 'Tab / Enter (in Forms)',
      description: 'Move to Next Field (Excel Row Flow)',
      category: 'Form & Dialog Controls',
    ),
    (
      keys: 'Ctrl + S',
      description: 'Save & Close Entry Form',
      category: 'Form & Dialog Controls',
    ),
    (
      keys: 'Ctrl + I',
      description: 'Add Another Product / Item (in Challan Entry)',
      category: 'Form & Dialog Controls',
    ),
    (
      keys: 'Ctrl + Shift + S',
      description: 'Save & Add Next Entry (Rapid Entry)',
      category: 'Form & Dialog Controls',
    ),
    (
      keys: 'Alt + 1 / Alt + 2',
      description: 'Toggle Cash/Cheque, Cash In/Out, or Expense/Income',
      category: 'Form & Dialog Controls',
    ),
    (
      keys: 'Esc',
      description: 'Clear Search / Close Form',
      category: 'Form & Dialog Controls',
    ),
  ];
}

