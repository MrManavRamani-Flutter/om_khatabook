import 'package:flutter/material.dart';
import '../../constants/app_strings.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_ui.dart';

/// Version & Release Changelog Tab in Settings.
class SettingsChangelogTab extends StatelessWidget {
  const SettingsChangelogTab({super.key});

  static const _releases = <({
    String version,
    String build,
    String date,
    bool isCurrent,
    String title,
    List<String> changes,
  })>[
    (
      version: 'v2.5.0',
      build: 'Build 9',
      date: 'Current Release',
      isCurrent: true,
      title: 'GST-in-Final-Amount Sync, Shortcuts, Last-2-Days Logs & Modular UI',
      changes: [
        'Added automatic GST addition to Final Amount when Apply GST Bill is checked, plus backward-compatible Tax Invoice PDF & Edit-mode GST % calculation.',
        'Defaulted Activity Logs to show the Last 2 Days (Today & Yesterday) with quick period filters.',
        'Added full Windows (Ctrl) + macOS (Cmd) keyboard shortcuts across navigation and all entry dialogs, single-word sidebar labels, and centralized AppColors / AppStrings / common UI widgets.',
      ],
    ),
    (
      version: 'v2.4.0',
      build: 'Build 8',
      date: 'Previous Release',
      isCurrent: false,
      title: 'Search Up/Down Arrows, Excel-Row Data Entry & PDF/Excel Updates',
      changes: [
        'Fixed Up/Down arrow navigation directly from Search fields across Challan Ledger, Parties Directory, and Party Ledger Detail, plus Autocomplete option highlight & auto-scroll.',
        'Converted Challan Entry, Party Entry, Ledger Category Item, and Expense/Income Entry forms into clean Excel-style horizontal row-wise entry with Tab/Enter progression.',
        'Updated PDF & Excel exports to include Design No. and Payment Due Date columns cleanly.',
      ],
    ),
    (
      version: 'v2.3.2',
      build: 'Build 7',
      date: 'Previous Release',
      isCurrent: false,
      title: 'App-Wide macOS PDF Preview, Save & Open Fix',
      changes: [
        'Fixed Net Profit & Loss Share/Open PDF on macOS to open the interactive PDF Preview dialog and save/open directly in macOS Preview.app without hanging.',
        'Updated generic table PDF exports on macOS to save cleanly to Documents and open in Preview.app.',
        'Added FutureBuilder error handling and single-pass PDF generation in ReportPdfPreviewDialog.',
      ],
    ),
    (
      version: 'v2.3.1',
      build: 'Build 6',
      date: 'Previous Release',
      isCurrent: false,
      title: 'macOS Financial Reports PDF Preview & Save Fix',
      changes: [
        'Fixed Financial Reports Quick PDF and Export Report PDF Preview on macOS by opening an interactive in-app PDF Preview dialog with Save & Open in Preview.app.',
        'Added empty-record guards and error SnackBar feedback for Financial Reports PDF export.',
      ],
    ),
    (
      version: 'v2.3.0',
      build: 'Build 5',
      date: 'Previous Release',
      isCurrent: false,
      title: 'Single-Line Amounts, Theme Icons & Clean Tabbed Settings',
      changes: [
        'Locked all table amount cells to a single line using FittedBox so amounts never wrap to 2-3 lines.',
        'Redesigned Settings to remove the redundant second sidebar and cleanly separated Settings into top horizontal tabs.',
      ],
    ),
    (
      version: 'v2.2.0',
      build: 'Build 4',
      date: 'Previous Release',
      isCurrent: false,
      title: 'Global Font & UI Scale, Clean TOTAL Footer Alignment',
      changes: [
        'Fixed TOTAL footer rows in Challan Ledger, Party Ledger Detail, Parties Directory, and Net Profit & Loss.',
        'Added global Font Size & UI Scale (85% – 125% presets + slider).',
      ],
    ),
    (
      version: 'v2.1.0',
      build: 'Build 3',
      date: 'Previous Release',
      isCurrent: false,
      title: 'Full Scrollable Tables, Smart Confirmation & Audit Logs in Settings',
      changes: [
        'Removed 50-row truncation across tables and added Activity & Audit Logs directly inside Settings.',
        'Password confirmation now triggers only on Update and Delete actions.',
      ],
    ),
    (
      version: 'v2.0.0',
      build: 'Build 2',
      date: 'Performance & Integrity Release',
      isCurrent: false,
      title: 'Zero-Hang Performance, Full-Screen Entry & Data Safeguards',
      changes: [
        'Converted Challan & Party entry dialogs into full-screen theme-matched views for faster keyboard-driven data entry.',
        'Added duplicate Challan Number warning, quick-add Party prompt, and background isolate JSON encoding.',
      ],
    ),
    (
      version: 'v1.0.0',
      build: 'Build 1',
      date: 'Initial Desktop Release',
      isCurrent: false,
      title: 'OM Mavtar Group Khata Book Core Platform',
      changes: [
        'Challan & Billing Ledger with GST bill support, Cash/Cheque modes, and due-date tracking.',
        'Parties Directory, Party Ledger Details, Expense & Income Categories, and Net Profit & Loss.',
        'Financial Reports with PDF & Excel export, Role-Based Access Control, Recycle Bin, and JSON Backup/Restore.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppCard(
                padding: const EdgeInsets.all(20),
                borderRadius: 14,
                borderColor: AppColors.primary.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                      child: Icon(
                        Icons.verified_outlined,
                        color: AppColors.primary,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            AppStrings.appTitle,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Installed Version: 2.5.0 (Build 9)  •  Desktop',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.mutedBodyText(context, alpha: 0.75),
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppStatusBadge(
                      label: 'v2.5.0+9',
                      color: AppColors.primary,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                      borderColor: AppColors.primary.withValues(alpha: 0.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Release History & Changelog',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ..._releases.map((release) {
                return AppCard(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(18),
                  borderRadius: 14,
                  borderColor: release.isCurrent
                      ? AppColors.primary.withValues(alpha: 0.4)
                      : AppColors.dividerLine(context, alpha: 0.18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: release.isCurrent
                                  ? AppColors.primary
                                  : AppColors.dividerLine(context, alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${release.version} (${release.build})',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: release.isCurrent ? AppColors.white : null,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            release.date,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.mutedBodyText(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        release.title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...release.changes.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Icon(
                                  Icons.circle,
                                  size: 6,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.4,
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withValues(alpha: 0.9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

