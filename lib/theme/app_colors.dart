import 'package:flutter/material.dart';

/// Centralized color palette for OM Mavtar Group Khata Book.
/// Every screen, card, table, button, and badge fetches colors from [AppColors].
class AppColors {
  AppColors._();

  // Brand & Primary (Dynamic via Settings / Theme Preset)
  static Color primary = const Color(0xFF0066FF);
  static Color primaryLight = const Color(0xFF3B82F6);
  static Color primaryDark = const Color(0xFF0052CC);

  // Core Neutrals
  static const Color white = Colors.white;
  static const Color white70 = Colors.white70;
  static const Color black = Colors.black;
  static const Color transparent = Colors.transparent;
  static const Color grey = Colors.grey;

  // Warning / Unpaid / Bounced
  static const Color warningBgLight = Color(0xFFFFF1F2);
  static const Color warningBgDark = Color(0xFF3B1219);
  static const Color warningSoftBgLight = Color(0xFFFEF2F2);
  static const Color warningSoftBgDark = Color(0xFF3B1E1E);
  static const Color warningAltBgDark = Color(0xFF261418);
  static const Color warningBorder = Color(0xFFFDA4AF);
  static const Color warningBorderDark = Color(0xFF9F1239);
  static const Color warningText = Color(0xFFBE123C);
  static const Color warningTextDark = Color(0xFFFDA4AF);
  static const Color warningAccent = Color(0xFFE11D48);

  // Overdue Alert
  static const Color overdueRed = Color(0xFFDC2626);
  static const Color overdueBorder = Color(0xFFEF4444);
  static const Color overdueBorderSoft = Color(0xFFFCA5A5);
  static const Color overdueDarkBannerText = Color(0xFF991B1B);
  static const Color dangerDark = Color(0xFFC62828);

  // Success / Paid / Cleared / Cash In
  static const Color successBgLight = Color(0xFFF0FDF4);
  static const Color successBgDark = Color(0xFF062E1A);
  static const Color successBorder = Color(0xFF86EFAC);
  static const Color successText = Color(0xFF15803D);
  static const Color successTextDark = Color(0xFF86EFAC);
  static const Color cashInGreen = Color(0xFF059669);
  static const Color cashInBgLight = Color(0xFFECFDF5);
  static const Color cashInBgDark = Color(0xFF064E3B);

  // Pending / Partial / Discount Amber
  static const Color pendingBgLight = Color(0xFFFFFBEB);
  static const Color pendingBgDark = Color(0xFF291E05);
  static const Color pendingSoftBgLight = Color(0xFFFFFDF5);
  static const Color pendingSoftBgDark = Color(0xFF332707);
  static const Color pendingAltBgDark = Color(0xFF2E2205);
  static const Color pendingBorder = Color(0xFFFCD34D);
  static const Color pendingBorderSoft = Color(0xFFFDE68A);
  static const Color pendingText = Color(0xFFB45309);
  static const Color pendingTextDark = Color(0xFFFDE68A);
  static const Color amberAccent = Color(0xFFD97706);
  static const Color amberAccentDark = Color(0xFFFBBF24);
  static const Color amberHighlight = Color(0xFFF59E0B);

  // Financial Indicators
  static const Color incomeGreen = Color(0xFF10B981);
  static const Color incomeGreenLight = Color(0xFFD1FAE5);
  static const Color incomeGreenDark = Color(0xFF064E3B);
  static const Color expenseRed = Color(0xFFEF4444);
  static const Color expenseRedLight = Color(0xFFFEE2E2);
  static const Color expenseRedDark = Color(0xFF7F1D1D);

  // Info & Accent Colors
  static const Color infoBlue = Color(0xFF0284C7);
  static const Color infoBlueDark = Color(0xFF38BDF8);
  static const Color infoBlueBg = Color(0xFFE0F2FE);
  static const Color designBlue = infoBlue;
  static const Color designBlueDark = infoBlueDark;
  static const Color designBlueBg = infoBlueBg;
  static const Color purpleAccent = Color(0xFF7C3AED);
  static const Color purpleAccentBg = Color(0xFFEDE9FE);

  // Social & Export Brands
  static const Color whatsapp = Color(0xFF25D366);
  static const Color whatsappDark = Color(0xFF128C7E);
  static const Color whatsappBorder = Color(0xFF16A34A);
  static const Color excel = Color(0xFF107C41);
  static const Color excelDark = Color(0xFF15803D);
  static const Color pdf = Color(0xFFD32F2F);

  // Surfaces, Borders & Typography Neutrals
  static const Color slate = Color(0xFF334155);
  static const Color slateText = Color(0xFF475569);
  static const Color lightScaffold = Color(0xFFF8FAFC);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightInputBorder = Color(0xFFCBD5E1);
  static const Color lightText = Color(0xFF0F172A);
  static const Color lightGradientTop = Color(0xFFF1F5F9);

  static const Color darkScaffold = Color(0xFF090C12);
  static const Color darkCard = Color(0xFF111622);
  static const Color darkBorder = Color(0xFF1E2636);
  static const Color darkMutedText = Color(0xFF94A3B8);
  static const Color darkGradientTop = Color(0xFF0F172A);
  static const Color darkGradientMid = Color(0xFF1E293B);
  static const Color darkGradientBottom = Color(0xFF090D16);

  // Table Grid Surfaces & Headers
  static const Color tableHeaderLight = Color(0xFFF5F5F5);
  static const Color tableHeaderDark = Color(0xFF1A1A1A);
  static const Color tableFooterLight = Color(0xFFEEEEEE);
  static const Color tableFooterDark = Color(0xFF1A1A1A);
  static const Color tableRowEvenLight = Color(0xFFFFFFFF);
  static const Color tableRowOddLight = Color(0xFFFAFAFA);
  static const Color tableRowEvenDark = Color(0xFF121212);
  static const Color tableRowOddDark = Color(0xFF1A1A1A);
  static const Color tableHeaderText = Color(0xFF64748B);
  static const Color tableHeaderTextAlt = Color(0xFF737373);

  /// Derives high-contrast color for dark theme.
  static Color getHighContrast(Color color, bool isDark) {
    if (!isDark) return color;
    final hsl = HSLColor.fromColor(color);
    if (hsl.lightness < 0.65) {
      return hsl.withLightness(0.72).toColor();
    }
    return color;
  }

  static Color tableHeaderBg(bool isDark) =>
      isDark ? tableHeaderDark : tableHeaderLight;

  static Color tableFooterBg(bool isDark) =>
      isDark ? tableFooterDark : tableFooterLight;

  static Color tableRowBg(bool isDark, bool isEven) => isEven
      ? (isDark ? tableRowEvenDark : tableRowEvenLight)
      : (isDark ? tableRowOddDark : tableRowOddLight);

  static Color cardOutline(BuildContext context, {double lightAlpha = 0.2}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? white.withValues(alpha: 0.08)
        : lightBorder.withValues(alpha: lightAlpha > 0.2 ? lightAlpha : 0.9);
  }

  static Color dividerLine(BuildContext context, {double alpha = 0.15}) =>
      Theme.of(context).dividerColor.withValues(alpha: alpha);

  static Color? mutedBodyText(BuildContext context, {double alpha = 0.7}) =>
      Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: alpha);
}

