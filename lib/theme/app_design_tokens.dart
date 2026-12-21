import 'package:flutter/material.dart';

/// Centralized design tokens for uniform Excel forms, tables, cards, and spacing
/// across every module in OM Mavtar Group Khata Book.
class AppDesignTokens {
  AppDesignTokens._();

  // Radii
  static const double radiusSm = 6.0;
  static const double radiusMd = 8.0;
  static const double radiusLg = 12.0;
  static const double radiusXl = 14.0;

  // Compact Excel Entry Heights & Padding
  static const double excelFieldHeight = 36.0;
  static const double excelRowHeight = 38.0;
  static const EdgeInsets excelFieldPadding =
      EdgeInsets.symmetric(horizontal: 9, vertical: 10);
  static const EdgeInsets excelCellPadding =
      EdgeInsets.symmetric(horizontal: 8, vertical: 6);
  static const EdgeInsets cardPadding = EdgeInsets.all(16);
  static const EdgeInsets compactCardPadding =
      EdgeInsets.symmetric(horizontal: 10, vertical: 10);

  // Spacing
  static const double gapXs = 4.0;
  static const double gapSm = 8.0;
  static const double gapMd = 12.0;
  static const double gapLg = 16.0;
  static const double gapXl = 20.0;

  // Typography Sizes
  static const double fontXs = 10.5;
  static const double fontSm = 11.5;
  static const double fontMd = 12.5;
  static const double fontBase = 13.0;
  static const double fontLg = 15.0;
  static const double fontTitle = 18.0;

  // Shared Compact Text Styles
  static const TextStyle compactLabelStyle = TextStyle(fontSize: 12.0);
  static const TextStyle compactFloatingLabelStyle = TextStyle(fontSize: 11.0);
  static const TextStyle compactHintStyle = TextStyle(fontSize: 12.0);
  static const TextStyle tableHeaderStyle = TextStyle(
    fontSize: 11.0,
    fontWeight: FontWeight.bold,
    letterSpacing: 0.3,
  );
}

