import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/add_edit_challan_dialog.dart';
import '../widgets/branding_dialogs.dart';
import 'cash_book_view.dart';
import 'challan_list_view.dart';
import 'ledger_categories_view.dart';
import 'net_profit_loss_view.dart';
import 'parties_view.dart';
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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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
                'Loading OM Mavtar Group Khata Book...',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    Widget contentBody;
    switch (_selectedIndex) {
      case 0:
        contentBody = const ChallanListView();
        break;
      case 1:
        contentBody = const PartiesView();
        break;
      case 2:
        contentBody = const LedgerCategoriesView();
        break;
      case 3:
        contentBody = const NetProfitLossView();
        break;
      case 4:
        contentBody = const SummaryReportsView();
        break;
      case 5:
        contentBody = const RecycleBinView();
        break;
      case 6:
        contentBody = SettingsView(
          key: ValueKey('settings_category_$_settingsCategoryIndex'),
          initialCategoryIndex: _settingsCategoryIndex,
        );
        break;
      case 7:
        contentBody = const CashBookView();
        break;
      default:
        contentBody = const ChallanListView();
    }

    final warningCount = provider.unpaidWarningCount;
    final recycleBinCount = provider.recycleBinCount;
    final isCollapsed = provider.isSidebarCollapsed;

    // Mobile layout with drawer & bottom navigation bar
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
                  'assets/logo/app_logo.png',
                  width: 26,
                  height: 26,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Icon(Icons.account_balance_wallet, size: 22, color: AppColors.primary),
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
                    provider.setStatusFilter(provider.statusFilter == 'overdue' ? null : 'overdue');
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE11D48).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE11D48).withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.warning_amber_rounded, size: 14, color: Color(0xFFE11D48)),
                        const SizedBox(width: 4),
                        Text(
                          '$warningCount Due',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFE11D48)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            IconButton(
              icon: Icon(
                Theme.of(context).brightness == Brightness.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                size: 20,
              ),
              tooltip: 'Theme',
              onPressed: () => provider.toggleTheme(),
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined, size: 20),
              tooltip: 'Settings',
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

    // Desktop & Tablet Layout with animated collapsible sidebar
    void switchTab(int index) {
      if (_selectedIndex != index) {
        setState(() => _selectedIndex = index);
      }
    }

    return CallbackShortcuts(
      bindings: {
        if (auth.canCreateChallan)
          const SingleActivator(LogicalKeyboardKey.keyN, meta: true): () => _openAddChallan(context),
        if (auth.canCreateChallan)
          const SingleActivator(LogicalKeyboardKey.keyN, control: true): () => _openAddChallan(context),
        const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () => provider.toggleSidebar(),
        const SingleActivator(LogicalKeyboardKey.keyB, control: true): () => provider.toggleSidebar(),
        const SingleActivator(LogicalKeyboardKey.digit1, meta: true): () => switchTab(0),
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => switchTab(0),
        const SingleActivator(LogicalKeyboardKey.digit2, meta: true): () => switchTab(1),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () => switchTab(1),
        const SingleActivator(LogicalKeyboardKey.digit3, meta: true): () => switchTab(2),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () => switchTab(2),
        const SingleActivator(LogicalKeyboardKey.digit4, meta: true): () => switchTab(3),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () => switchTab(3),
        const SingleActivator(LogicalKeyboardKey.digit5, meta: true): () => switchTab(4),
        const SingleActivator(LogicalKeyboardKey.digit5, control: true): () => switchTab(4),
        const SingleActivator(LogicalKeyboardKey.digit6, meta: true): () => switchTab(5),
        const SingleActivator(LogicalKeyboardKey.digit6, control: true): () => switchTab(5),
        const SingleActivator(LogicalKeyboardKey.digit7, meta: true): () => switchTab(6),
        const SingleActivator(LogicalKeyboardKey.digit7, control: true): () => switchTab(6),
        const SingleActivator(LogicalKeyboardKey.digit8, meta: true): () => switchTab(7),
        const SingleActivator(LogicalKeyboardKey.digit8, control: true): () => switchTab(7),
        const SingleActivator(LogicalKeyboardKey.f1): () => _showShortcutsDialog(context),
        const SingleActivator(LogicalKeyboardKey.slash, meta: true): () => _showShortcutsDialog(context),
        const SingleActivator(LogicalKeyboardKey.slash, control: true): () => _showShortcutsDialog(context),
      },
      child: Focus(
        child: Scaffold(
      body: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            width: isCollapsed ? 74 : 260,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(
                right: BorderSide(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.15),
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
    ),
      ),
    );
  }

  void _showShortcutsDialog(BuildContext context) {
    final shortcuts = const <MapEntry<String, String>>[
      MapEntry('⌘ / Ctrl + N', 'New Challan & Bill Entry'),
      MapEntry('⌘ / Ctrl + F', 'Focus Search Box (in Ledger / Parties)'),
      MapEntry('⌘ / Ctrl + 1..7', 'Switch Sidebar Screen (1: Ledger .. 7: Settings)'),
      MapEntry('⌘ / Ctrl + B', 'Collapse / Expand Sidebar'),
      MapEntry('↑ / ↓', 'Move Table Selection Up / Down (auto-scrolls)'),
      MapEntry('PageUp / PageDown', 'Jump 10 Rows Up / Down'),
      MapEntry('Home / End', 'Jump to First / Last Row'),
      MapEntry('Enter', 'Open / View Selected Row (or select Party in dropdown)'),
      MapEntry('F2 or E', 'Edit Selected Row'),
      MapEntry('P', 'Print Tax Invoice (Selected Challan)'),
      MapEntry('⌘ + Backspace / Del', 'Delete Selected Row'),
      MapEntry('Tab / Enter (in Forms)', 'Move to Next Field (Excel Row Flow)'),
      MapEntry('⌘ / Ctrl + S or Enter', 'Save Entry in Form'),
      MapEntry('Esc', 'Clear Search / Close Form'),
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Row(
          children: [
            Icon(Icons.keyboard_alt_outlined, size: 22),
            SizedBox(width: 10),
            Text('Keyboard Shortcuts', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: shortcuts.map((s) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          s.key,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(s.value, style: const TextStyle(fontSize: 13)),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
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
    final userName = provider.adminName.isNotEmpty ? provider.adminName : 'OM Mavtar Admin';

    return Column(
      children: [
        // TOP HEADER: LOGO & PROFILE
        isCollapsed
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    Tooltip(
                      message: '$userName (Click to customize Profile & Logo)',
                      child: AppLogoWidget(
                        size: 40,
                        showEditBadge: true,
                        onTap: () => _navigateToSettings(categoryIndex: 0),
                      ),
                    ),
                    const SizedBox(height: 10),
                    IconButton(
                      icon: const Icon(Icons.menu, size: 20),
                      tooltip: 'Expand Sidebar',
                      onPressed: () => provider.toggleSidebar(),
                    ),
                  ],
                ),
              )
            : Container(
                padding: const EdgeInsets.fromLTRB(14, 16, 8, 14),
                child: Row(
                  children: [
                    Tooltip(
                      message: 'Click to customize Profile & Logo',
                      child: AppLogoWidget(
                        size: 42,
                        showEditBadge: true,
                        onTap: () => _navigateToSettings(categoryIndex: 0),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: () => _navigateToSettings(categoryIndex: 0),
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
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
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.color
                                      ?.withValues(alpha: 0.7),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (!isDrawer)
                      IconButton(
                        icon: const Icon(Icons.menu_open, size: 20),
                        tooltip: 'Collapse Sidebar',
                        onPressed: () => provider.toggleSidebar(),
                      ),
                  ],
                ),
              ),
        const Divider(height: 1),
        const SizedBox(height: 8),

        // NAV MENU ITEMS
        Expanded(
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: isCollapsed ? 8 : 12),
            children: [
              if (!isDrawer) ...[
                _buildNavItem(
                  index: 0,
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long,
                  label: 'Challan Ledger',
                  badge: warningCount > 0 ? '$warningCount Alert' : '${provider.challans.length}',
                  isWarningBadge: warningCount > 0,
                  isCollapsed: isCollapsed,
                  isDrawer: isDrawer,
                ),
                _buildNavItem(
                  index: 1,
                  icon: Icons.people_outline,
                  activeIcon: Icons.people,
                  label: 'Parties Directory',
                  badge: '${provider.parties.length}',
                  isCollapsed: isCollapsed,
                  isDrawer: isDrawer,
                ),
              ],
              _buildNavItem(
                index: 2,
                icon: Icons.category_outlined,
                activeIcon: Icons.category,
                label: 'Expense & Income Categories',
                badge: '${provider.ledgerCategoryItems.length}',
                isCollapsed: isCollapsed,
                isDrawer: isDrawer,
              ),
              if (!isDrawer) ...[
                _buildNavItem(
                  index: 3,
                  icon: Icons.analytics_outlined,
                  activeIcon: Icons.analytics,
                  label: 'Net Profit - Loss',
                  isCollapsed: isCollapsed,
                  isDrawer: isDrawer,
                ),
                _buildNavItem(
                  index: 4,
                  icon: Icons.bar_chart_outlined,
                  activeIcon: Icons.bar_chart,
                  label: 'Financial Reports',
                  isCollapsed: isCollapsed,
                  isDrawer: isDrawer,
                ),
              ],
              _buildNavItem(
                index: 7,
                icon: Icons.account_balance_wallet_outlined,
                activeIcon: Icons.account_balance_wallet,
                label: 'Cash Book (Rojmel)',
                badge: provider.isCashBookLowBalance
                    ? 'Low Alert'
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
                label: 'Recycle Bin',
                badge: recycleBinCount > 0 ? '$recycleBinCount' : null,
                isWarningBadge: false,
                isCollapsed: isCollapsed,
                isDrawer: isDrawer,
              ),
              _buildNavItem(
                index: 6,
                icon: Icons.settings_outlined,
                activeIcon: Icons.settings,
                label: 'Settings',
                isCollapsed: isCollapsed,
                isDrawer: isDrawer,
              ),
            ],
          ),
        ),

        // PRIMARY ACTION BUTTON IN SIDEBAR (DESKTOP ONLY — HIDDEN IN MOBILE DRAWER)
        if (!isDrawer)
          Padding(
            padding: EdgeInsets.all(isCollapsed ? 8 : 14),
            child: isCollapsed
                ? Tooltip(
                    message: 'New Challan Entry',
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.all(12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.add, size: 20),
                      onPressed: () => _openAddChallan(context),
                    ),
                  )
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text(
                        'New Challan Entry',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: () {
                        _openAddChallan(context);
                      },
                    ),
                  ),
          ),

        const Divider(height: 1),

        // FOOTER: PROFILE DETAILS (CLICKABLE TO OPEN SETTINGS PROFILE SECTION)
        isCollapsed
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Tooltip(
                  message: '$userName (Click to customize Profile in Settings)',
                  child: IconButton(
                    icon: const Icon(Icons.tune_outlined, size: 20),
                    tooltip: 'Settings & Profile',
                    onPressed: () => _navigateToSettings(categoryIndex: 0),
                  ),
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                child: InkWell(
                  onTap: () {
                    if (isDrawer) Navigator.of(context).pop();
                    _navigateToSettings(categoryIndex: 0);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.business_outlined, size: 18, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                provider.companyName,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                userName,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.color
                                      ?.withValues(alpha: 0.75),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 11,
                          color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.5),
                        ),
                      ],
                    ),
                  ),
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
            color: isSelected ? AppColors.primary.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                setState(() => _selectedIndex = index);
              },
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
        color: isSelected ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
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
                            : Theme.of(context).dividerColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: (isWarningBadge || isSelected)
                          ? Colors.white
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
        label: 'Challans',
        badge: warningCount,
      ),
      (
        index: 1,
        icon: Icons.people_alt_outlined,
        activeIcon: Icons.people_alt,
        label: 'Parties',
        badge: 0,
      ),
      (
        index: 3,
        icon: Icons.analytics_outlined,
        activeIcon: Icons.analytics,
        label: 'P & L',
        badge: 0,
      ),
      (
        index: 4,
        icon: Icons.assessment_outlined,
        activeIcon: Icons.assessment,
        label: 'Reports',
        badge: 0,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(
          top: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.15),
          ),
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
                    : Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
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
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: item.badge > 0
                            ? Badge(
                                label: Text('${item.badge}'),
                                backgroundColor: const Color(0xFFE11D48),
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
                              : Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.8),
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
