import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../models/challan_entry.dart';
import '../../models/party.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../add_edit_challan_dialog.dart';
import '../app_snack_bar.dart';
import '../export_report_dialog.dart';
import '../invoice_preview_dialog.dart';
import '../password_confirmation_dialog.dart';
import '../view_challan_dialog.dart';

/// Shared Challan dialog, invoice preview, delete confirmation, and date picker actions.
class ChallanDialogsHelper {
  ChallanDialogsHelper._();

  static void openAddDialog(BuildContext context, {Party? initialParty}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AddEditChallanDialog(initialParty: initialParty),
    );
  }

  static void openEditDialog(BuildContext context, ChallanEntry entry) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AddEditChallanDialog(entryToEdit: entry),
    );
  }

  static void openViewDialog(BuildContext context, ChallanEntry entry) {
    showDialog(
      context: context,
      builder: (_) => ViewChallanDialog(entry: entry),
    );
  }

  static void openInvoiceDialog(BuildContext context, ChallanEntry entry, {String? partyIdHint}) {
    final provider = context.read<ChallanProvider>();
    Party? party;
    try {
      party = provider.parties.firstWhere(
        (p) =>
            (partyIdHint != null && p.id == partyIdHint) ||
            p.id == entry.partyId ||
            p.name.trim().toUpperCase() == entry.partyName.trim().toUpperCase(),
      );
    } catch (_) {
      party = null;
    }

    showDialog(
      context: context,
      builder: (_) => InvoicePreviewDialog(entry: entry, party: party),
    );
  }

  static void openExportDialog(BuildContext context, {String? initialPartyId}) {
    showDialog(
      context: context,
      builder: (_) => ExportReportDialog(initialPartyId: initialPartyId),
    );
  }

  static Future<void> confirmDelete(BuildContext context, ChallanEntry entry) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Move to Recycle Bin',
      message: 'Enter password to move Challan #${entry.challanNo} to Recycle Bin.',
      actionLabel: AppStrings.moveToBin,
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );

    if (!confirmed || !context.mounted) return;

    context.read<ChallanProvider>().moveToBinChallan(entry.id);
    AppSnackBar.showRecycleBinSnackBar(
      context,
      message: 'Challan #${entry.challanNo} moved to Recycle Bin',
      onUndo: () => context.read<ChallanProvider>().restoreChallan(entry.id),
    );
  }

  static Future<DateTimeRange?> pickCustomDateRange(
    BuildContext context, {
    DateTime? initialStart,
    DateTime? initialEnd,
  }) {
    final now = DateTime.now();
    final s = initialStart ?? now.subtract(const Duration(days: 30));
    final e = initialEnd ?? now;
    return showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: DateTimeRange(
        start: s.isBefore(DateTime(2020)) ? DateTime(2020) : s,
        end: e.isAfter(DateTime(2035)) ? DateTime(2035) : e,
      ),
      helpText: 'Select Date Range (From - To)',
      cancelText: AppStrings.cancel,
      confirmText: AppStrings.applyFilter,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: AppColors.primary,
                  onPrimary: AppColors.white,
                ),
          ),
          child: child!,
        );
      },
    );
  }
}

