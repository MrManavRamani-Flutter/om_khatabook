import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/cash_book_entry.dart';
import '../models/income_expense_entry.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../utils/app_shortcuts.dart';
import '../utils/formatters.dart';
import '../widgets/add_edit_challan_dialog.dart';
import '../widgets/add_edit_ledger_item_dialog.dart';
import '../widgets/add_edit_party_dialog.dart';
import '../widgets/branding_dialogs.dart';
import '../widgets/cash_book/cash_book_entry_dialog.dart';
import '../widgets/export_report_dialog.dart';
import '../widgets/profit_loss/profit_loss_entry_dialog.dart';
import '../widgets/shortcuts_cheat_sheet_dialog.dart';
import 'banks_view.dart';
import 'cash_book_view.dart';
import 'challan_list_view.dart';
import 'descriptions_view.dart';
import 'ledger_categories_view.dart';
import 'net_profit_loss_view.dart';
import 'parties_view.dart';
import 'pdf_bill_studio_view.dart';
import 'recycle_bin_view.dart';
import 'settings_view.dart';
import 'summary_reports_view.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  int _settingsCategoryIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleGlobalKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKeyEvent);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _handleGlobalKeyEvent(KeyEvent event) {
    if (!mounted || event is! KeyDownEvent) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final provider = context.read<ChallanProvider>();
    if (provider.isLoading) return false;
    final auth = context.read<AuthProvider>();

    final pressed = HardwareKeyboard.instance;
    final hasPrimary = pressed.isMetaPressed || pressed.isControlPressed;
    final hasShift = pressed.isShiftPressed;
    final hasAlt = pressed.isAltPressed;
    if (hasAlt) return false;

    final key = event.logicalKey;

    if (!hasPrimary && !hasShift && key == LogicalKeyboardKey.f1) {
      ShortcutsCheatSheetDialog.show(context);
      return true;
    }

    if (!hasPrimary) return false;

    if (hasShift) {
      if (key == LogicalKeyboardKey.keyP && auth.canManageParties) {
        _openAddParty(context);
        return true;
      }
      if (key == LogicalKeyboardKey.keyI) {
        _openQuickInflow(context);
        return true;
      }
      if (key == LogicalKeyboardKey.keyO) {
        _openQuickOutflow(context);
        return true;
      }
      if (key == LogicalKeyboardKey.keyL) {
        _openAddCategoryItem(context);
        return true;
      }
      return false;
    }

    if (key == LogicalKeyboardKey.slash) {
      ShortcutsCheatSheetDialog.show(context);
      return true;
    }
    if (key == LogicalKeyboardKey.keyN && auth.canCreateChallan) {
      _openAddChallan(context);
      return true;
    }
    if (key == LogicalKeyboardKey.keyE && auth.canExportReports) {
      _openExportReport(context);
      return true;
    }
    if (key == LogicalKeyboardKey.keyF) {
      AppShortcuts.focusActiveSearch();
      return true;
    }
    if (key == LogicalKeyboardKey.keyB) {
      provider.toggleSidebar();
      return true;
    }

    const tabKeys = <LogicalKeyboardKey>[
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7,
      LogicalKeyboardKey.digit8,
      LogicalKeyboardKey.digit9,
    ];
    final tabIdx = tabKeys.indexOf(key);
    if (tabIdx != -1) {
      if (_selectedIndex != tabIdx) {
        setState(() => _selectedIndex = tabIdx);
      }
      return true;
    }

    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final auth = context.read<AuthProvider>();
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      auth.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      auth.onAppResumed();
    }
  }

  void _navigateToSettings({int categoryIndex = 0}) {
    setState(() {
      _selectedIndex = 6;
      _settingsCategoryIndex = categoryIndex;
    });
  }

  void _openAddChallan(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AddEditChallanDialog(),
    );
  }

  void _openAddParty(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AddEditPartyDialog(),
    );
  }

  void _openAddCategoryItem(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AddEditLedgerItemDialog(defaultType: EntryType.expense),
    );
  }

  void _openExportReport(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const ExportReportDialog(),
    );
  }

  void _openQuickInflow(BuildContext context) {
    if (_selectedIndex == 3) {
      ProfitLossEntryDialog.show(context, type: EntryType.income);
    } else {
      CashBookEntryDialog.show(context, initialType: CashBookType.cashIn);
    }
  }

  void _openQuickOutflow(BuildContext context) {
    if (_selectedIndex == 3) {
      ProfitLossEntryDialog.show(context, type: EntryType.expense);
    } else {
      CashBookEntryDialog.show(context, initialType: CashBookType.cashOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;

    if (provider.isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(
                AppStrings.loadingApp,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    final Widget contentBody = switch (_selectedIndex) {
      0 => const ChallanListView(),
      1 => const PartiesView(),
      2 => const LedgerCategoriesView(),
      3 => const NetProfitLossView(),
      4 => const SummaryReportsView(),
      5 => const RecycleBinView(),
      6 => SettingsView(
          key: ValueKey('settings_category_$_settingsCategoryIndex'),
          initialCategoryIndex: _settingsCategoryIndex,
        ),
      7 => const CashBookView(),
      8 => const DescriptionsView(),
      9 => const BanksView(),
      10 => const PdfBillStudioView(),
      _ => const ChallanListView(),
    };

    final warningCount = provider.unpaidWarningCount;
    final recycleBinCount = provider.recycleBinCount;
    final isCollapsed = provider.isSidebarCollapsed;

    if (isMobile) {
      return Scaffold(
        appBar: AppBar(
          elevation: 0,
          leading: Builder(
            builder: (ctx) => IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(ctx).openDrawer(),
            ),
          ),
          titleSpacing: 0,
          title: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  provider.selectedLogoPreset,
                  width: 26,
                  height: 26,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Icon(
                    Icons.account_balance_wallet,
                    size: 22,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  provider.companyName,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          actions: [
            if (warningCount > 0)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: InkWell(
                  onTap: () {
                    setState(() => _selectedIndex = 0);
                    provider.setStatusFilter(
                      provider.statusFilter == 'overdue' ? null : 'overdue',
                    );
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.warningAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.warningAccent.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 14,
                          color: AppColors.warningAccent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppStrings.dueCountLabel(warningCount),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.warningAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            IconButton(
              icon: Icon(
                Theme.of(context).brightness == Brightness.dark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                size: 20,
              ),
              tooltip: 'Theme',
              onPressed: () => provider.toggleTheme(),
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined, size: 20),
              tooltip: AppStrings.navSettings,
              onPressed: () => _navigateToSettings(categoryIndex: 0),
            ),
          ],
        ),
        drawer: Drawer(
          child: SafeArea(
            child: _buildSidebarContent(
              context: context,
              provider: provider,
              auth: auth,
              isCollapsed: false,
              warningCount: warningCount,
              recycleBinCount: recycleBinCount,
              isDrawer: true,
            ),
          ),
        ),
        body: contentBody,
        bottomNavigationBar: _buildMobileBottomBar(context, provider, warningCount),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            width: isCollapsed ? 74 : 244,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(
                right: BorderSide(
                  color: AppColors.dividerLine(context),
                  width: 1,
                ),
              ),
            ),
            child: _buildSidebarContent(
              context: context,
              provider: provider,
              auth: auth,
              isCollapsed: isCollapsed,
              warningCount: warningCount,
              recycleBinCount: recycleBinCount,
              isDrawer: false,
            ),
          ),
          Expanded(child: contentBody),
        ],
      ),
    );
  }

  Widget _buildSidebarContent({
    required BuildContext context,
    required ChallanProvider provider,
    required AuthProvider auth,
    required bool isCollapsed,
    required int warningCount,
    required int recycleBinCount,
    required bool isDrawer,
  }) {
    final userName =
        provider.adminName.isNotEmpty ? provider.adminName : AppStrings.defaultAdminName;

    return Column(
      children: [
        isCollapsed
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    AppLogoWidget(
                      size: 38,
                      showEditBadge: false,
                    ),
                    const SizedBox(height: 10),
                    IconButton(
                      icon: const Icon(Icons.menu, size: 20),
                      tooltip: AppStrings.expandSidebar,
                      onPressed: () => provider.toggleSidebar(),
                    ),
                  ],
                ),
              )
            : Container(
                padding: const EdgeInsets.fromLTRB(14, 14, 8, 12),
                child: Row(
                  children: [
                    const AppLogoWidget(
                      size: 40,
                      showEditBadge: false,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            provider.companyName,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            provider.companyTagline,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.mutedBodyText(context),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (!isDrawer)
                      IconButton(
                        icon: const Icon(Icons.menu_open, size: 20),
                        tooltip: AppStrings.collapseSidebar,
                        onPressed: () => provider.toggleSidebar(),
                      ),
                  ],
                ),
              ),
        const Divider(height: 1),
        const SizedBox(height: 8),

        // SINGLE-WORD NAVIGATION MENU
        Expanded(
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: isCollapsed ? 8 : 12),
            children: [
              if (!isDrawer) ...[
                _buildNavItem(
                  index: 0,
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long,
                  label: AppStrings.navChallans,
                  badge: warningCount > 0
                      ? AppStrings.alertCountLabel(warningCount)
                      : '${provider.challans.length}',
                  isWarningBadge: warningCount > 0,
                  isCollapsed: isCollapsed,
                  isDrawer: isDrawer,
                ),
                _buildNavItem(
                  index: 1,
                  icon: Icons.people_outline,
                  activeIcon: Icons.people,
                  label: AppStrings.navParties,
                  badge: '${provider.parties.length}',
                  isCollapsed: isCollapsed,
                  isDrawer: isDrawer,
                ),
              ],
              _buildNavItem(
                index: 2,
                icon: Icons.category_outlined,
                activeIcon: Icons.category,
                label: AppStrings.navCategories,
                badge: '${provider.ledgerCategoryItems.length}',
                isCollapsed: isCollapsed,
                isDrawer: isDrawer,
              ),
              _buildNavItem(
                index: 8,
                icon: Icons.straighten_outlined,
                activeIcon: Icons.straighten,
                label: AppStrings.navDescriptions,
                badge: '${provider.challanDescriptions.length + provider.challanSizes.length}',
                isCollapsed: isCollapsed,
                isDrawer: isDrawer,
              ),
              _buildNavItem(
                index: 9,
                icon: Icons.account_balance_outlined,
                activeIcon: Icons.account_balance,
                label: AppStrings.navBanks,
                badge: '${provider.bankAccounts.length}',
                isCollapsed: isCollapsed,
                isDrawer: isDrawer,
              ),
              if (!isDrawer) ...[
                _buildNavItem(
                  index: 3,
                  icon: Icons.analytics_outlined,
                  activeIcon: Icons.analytics,
                  label: AppStrings.navProfitLoss,
                  isCollapsed: isCollapsed,
                  isDrawer: isDrawer,
                ),
                _buildNavItem(
                  index: 4,
                  icon: Icons.bar_chart_outlined,
                  activeIcon: Icons.bar_chart,
                  label: AppStrings.navReports,
                  isCollapsed: isCollapsed,
                  isDrawer: isDrawer,
                ),
              ],
              _buildNavItem(
                index: 10,
                icon: Icons.picture_as_pdf_outlined,
                activeIcon: Icons.picture_as_pdf,
                label: AppStrings.navPdf,
                isCollapsed: isCollapsed,
                isDrawer: isDrawer,
              ),
              _buildNavItem(
                index: 7,
                icon: Icons.account_balance_wallet_outlined,
                activeIcon: Icons.account_balance_wallet,
                label: AppStrings.navCashbook,
                badge: provider.isCashBookLowBalance
                    ? AppStrings.lowBalanceAlert
                    : (provider.cashBookEntries.isNotEmpty
                        ? Formatters.currency(provider.cashBookBalance)
                        : null),
                isWarningBadge: provider.isCashBookLowBalance,
                isCollapsed: isCollapsed,
                isDrawer: isDrawer,
              ),
              _buildNavItem(
                index: 5,
                icon: Icons.delete_outline,
                activeIcon: Icons.delete,
                label: AppStrings.navTrash,
                badge: recycleBinCount > 0 ? '$recycleBinCount' : null,
                isCollapsed: isCollapsed,
                isDrawer: isDrawer,
              ),
            ],
          ),
        ),

        // PRIMARY ACTION & SHORTCUT GUIDE IN SIDEBAR (DESKTOP)
        if (!isDrawer)
          Padding(
            padding: EdgeInsets.all(isCollapsed ? 8 : 14),
            child: isCollapsed
                ? Column(
                    children: [
                      Tooltip(
                        message: AppStrings.newChallanEntry,
                        child: IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.white,
                            padding: const EdgeInsets.all(12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.add, size: 20),
                          onPressed: () => _openAddChallan(context),
                        ),
                      ),
                      const SizedBox(height: 6),
                      IconButton(
                        tooltip: AppStrings.shortcutsTooltip,
                        icon: const Icon(Icons.keyboard_alt_outlined, size: 19),
                        onPressed: () => ShortcutsCheatSheetDialog.show(context),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text(
                            AppStrings.newChallanEntry,
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onPressed: () => _openAddChallan(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            side: BorderSide(color: AppColors.dividerLine(context, alpha: 0.25)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          icon: Icon(Icons.keyboard_alt_outlined, size: 16, color: AppColors.primary),
                          label: const Text(
                            '${AppStrings.keyboardShortcutsBtn} (F1)',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          onPressed: () => ShortcutsCheatSheetDialog.show(context),
                        ),
                      ),
                    ],
                  ),
          ),

        const Divider(height: 1),

        // BOTTOM FOOTER: SETTINGS, LOGOUT & APP VERSION
        isCollapsed
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  children: [
                    IconButton(
                      icon: Icon(
                        _selectedIndex == 6
                            ? Icons.settings
                            : Icons.settings_outlined,
                        size: 20,
                        color: _selectedIndex == 6 ? AppColors.primary : null,
                      ),
                      tooltip: AppStrings.navSettings,
                      onPressed: () => _navigateToSettings(categoryIndex: 0),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.logout_rounded,
                        size: 19,
                        color: AppColors.warningText,
                      ),
                      tooltip: 'Logout',
                      onPressed: () => context.read<AuthProvider>().logout(),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppStrings.appVersion,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: AppColors.mutedBodyText(context, alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        if (isDrawer) Navigator.of(context).pop();
                        _navigateToSettings(categoryIndex: 0);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _selectedIndex == 6
                              ? AppColors.primary.withValues(alpha: 0.14)
                              : AppColors.dividerLine(context, alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _selectedIndex == 6
                                ? AppColors.primary.withValues(alpha: 0.45)
                                : AppColors.dividerLine(context, alpha: 0.14),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _selectedIndex == 6
                                  ? Icons.settings
                                  : Icons.settings_outlined,
                              size: 16,
                              color: _selectedIndex == 6
                                  ? AppColors.primary
                                  : null,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                AppStrings.navSettings,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              AppStrings.appVersion,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.mutedBodyText(context, alpha: 0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            userName,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: AppColors.mutedBodyText(context, alpha: 0.75),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            if (isDrawer) Navigator.of(context).pop();
                            context.read<AuthProvider>().logout();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.warningBgLight.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: AppColors.warningBorder.withValues(alpha: 0.45),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.logout_rounded,
                                  size: 13,
                                  color: AppColors.warningText,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Logout',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.warningText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
      ],
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    String? badge,
    bool isWarningBadge = false,
    bool isCollapsed = false,
    bool isDrawer = false,
  }) {
    final isSelected = _selectedIndex == index;

    if (isCollapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Tooltip(
          message: label,
          child: Material(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.15)
                : AppColors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _selectedIndex = index),
              child: SizedBox(
                height: 44,
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        isSelected ? activeIcon : icon,
                        color: isSelected
                            ? AppColors.primary
                            : Theme.of(context).iconTheme.color?.withValues(alpha: 0.7),
                        size: 22,
                      ),
                      if (badge != null)
                        Positioned(
                          top: -3,
                          right: -5,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: isWarningBadge ? AppColors.warningText : AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: isSelected
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: ListTile(
          dense: true,
          leading: Icon(
            isSelected ? activeIcon : icon,
            color: isSelected
                ? AppColors.primary
                : Theme.of(context).iconTheme.color?.withValues(alpha: 0.7),
            size: 20,
          ),
          title: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected
                  ? AppColors.primary
                  : Theme.of(context).textTheme.bodyMedium?.color,
            ),
          ),
          trailing: badge != null
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: isWarningBadge
                        ? AppColors.warningText
                        : isSelected
                            ? AppColors.primary
                            : AppColors.dividerLine(context, alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: (isWarningBadge || isSelected)
                          ? AppColors.white
                          : Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                )
              : null,
          onTap: () {
            if (isDrawer) Navigator.of(context).pop();
            setState(() => _selectedIndex = index);
          },
        ),
      ),
    );
  }

  Widget _buildMobileBottomBar(
    BuildContext context,
    ChallanProvider provider,
    int warningCount,
  ) {
    final primaryColor = provider.primaryColor;
    final items = [
      (
        index: 0,
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long,
        label: AppStrings.mobileTabChallans,
        badge: warningCount,
      ),
      (
        index: 1,
        icon: Icons.people_alt_outlined,
        activeIcon: Icons.people_alt,
        label: AppStrings.mobileTabParties,
        badge: 0,
      ),
      (
        index: 3,
        icon: Icons.analytics_outlined,
        activeIcon: Icons.analytics,
        label: AppStrings.mobileTabProfitLoss,
        badge: 0,
      ),
      (
        index: 4,
        icon: Icons.assessment_outlined,
        activeIcon: Icons.assessment,
        label: AppStrings.mobileTabReports,
        badge: 0,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(
          top: BorderSide(color: AppColors.dividerLine(context)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: items.map((item) {
              final isSelected = _selectedIndex == item.index;
              final iconWidget = Icon(
                isSelected ? item.activeIcon : item.icon,
                size: 22,
                color: isSelected
                    ? primaryColor
                    : AppColors.mutedBodyText(context),
              );

              return Expanded(
                child: InkWell(
                  onTap: () => setState(() => _selectedIndex = item.index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? primaryColor.withValues(alpha: 0.14)
                              : AppColors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: item.badge > 0
                            ? Badge(
                                label: Text('${item.badge}'),
                                backgroundColor: AppColors.warningAccent,
                                child: iconWidget,
                              )
                            : iconWidget,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected
                              ? primaryColor
                              : AppColors.mutedBodyText(context, alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
