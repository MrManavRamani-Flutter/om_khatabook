import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/challan_provider.dart';
import '../services/bulk_import_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'app_snack_bar.dart';
import 'common/app_ui.dart';

class BulkImportDialog extends StatefulWidget {
  final BulkImportType type;

  const BulkImportDialog({super.key, required this.type});

  @override
  State<BulkImportDialog> createState() => _BulkImportDialogState();
}

class _BulkImportDialogState extends State<BulkImportDialog> {
  String? _fileName;
  ChallanImportPreview? _challanPreview;
  PaymentReceiveImportPreview? _payRecPreview;
  bool _isBusy = false;

  Future<void> _downloadSampleCsv() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final isChallan = widget.type == BulkImportType.challan;
      final name = isChallan
          ? 'OM_Mavtar_Challan_Import_Template.csv'
          : 'OM_Mavtar_PaymentReceive_Import_Template.csv';
      final file = File('${dir.path}/$name');
      await file.writeAsString(
        isChallan
            ? BulkImportService.sampleChallanCsv()
            : BulkImportService.samplePaymentReceiveCsv(),
      );
      if (!mounted) return;
      AppSnackBar.show(
        context,
        message: 'Sample template saved: ${file.path}',
        backgroundColor: AppColors.cashInGreen,
        icon: Icons.check_circle_outline,
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.show(
        context,
        message: 'Failed to save template: $e',
        backgroundColor: AppColors.warningText,
        icon: Icons.error_outline,
      );
    }
  }

  Future<void> _pickFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx', 'xls'],
      );
      if (files.isEmpty) return;
      final picked = files.first;
      final path = picked.path;
      if (path == null || path.isEmpty) return;
      final bytes = await File(path).readAsBytes();
      if (bytes.isEmpty) return;
      if (!mounted) return;

      final prov = context.read<ChallanProvider>();
      setState(() {
        _fileName = picked.name;
        if (widget.type == BulkImportType.challan) {
          _challanPreview = BulkImportService.parseChallanImport(
            bytes: bytes,
            fileName: picked.name,
            existingChallans: prov.challans,
            existingParties: prov.parties,
          );
          _payRecPreview = null;
        } else {
          _payRecPreview = BulkImportService.parsePaymentReceiveImport(
            bytes: bytes,
            fileName: picked.name,
            existingEntries: prov.paymentReceiveEntries,
          );
          _challanPreview = null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.show(
        context,
        message: 'Could not read file: $e',
        backgroundColor: AppColors.warningText,
        icon: Icons.error_outline,
      );
    }
  }

  Future<void> _commitImport() async {
    final prov = context.read<ChallanProvider>();
    setState(() => _isBusy = true);
    try {
      if (widget.type == BulkImportType.challan && _challanPreview != null) {
        final preview = _challanPreview!;
        final createdParties = <String, Party>{};
        for (final name in preview.missingParties) {
          final p = await prov.addParty(name: name);
          createdParties[name.trim().toLowerCase()] = p;
        }
        int added = 0;
        for (final c in preview.validEntries) {
          final resolvedParty = createdParties[c.partyName.trim().toLowerCase()];
          final entry = resolvedParty != null
              ? c.copyWith(partyId: resolvedParty.id, partyName: resolvedParty.name)
              : c;
          await prov.addChallan(
            date: entry.date,
            challanNo: entry.challanNo,
            partyId: entry.partyId,
            partyName: entry.partyName,
            designNo: entry.designNo,
            description: entry.description,
            qty: entry.qty,
            rate: entry.rate,
            items: entry.items,
            challanAmount: entry.challanAmount,
            finalAmount: entry.finalAmount,
            gstBillNo: entry.gstBillNo,
            paymentOption: PaymentOption.cash,
            notes: entry.notes,
          );
          added++;
        }
        if (!mounted) return;
        Navigator.of(context).pop();
        AppSnackBar.show(
          context,
          message:
              'Imported $added Challans (${preview.duplicateSkipped} duplicates skipped)!',
          backgroundColor: AppColors.cashInGreen,
          icon: Icons.check_circle_outline,
        );
      } else if (widget.type == BulkImportType.paymentReceive &&
          _payRecPreview != null) {
        final preview = _payRecPreview!;
        for (final p in preview.validEntries) {
          await prov.addPaymentReceiveEntry(p);
        }
        if (!mounted) return;
        Navigator.of(context).pop();
        AppSnackBar.show(
          context,
          message:
              'Imported ${preview.validEntries.length} Payment Receive entries (${preview.duplicateSkipped} duplicates skipped)!',
          backgroundColor: AppColors.cashInGreen,
          icon: Icons.check_circle_outline,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isChallan = widget.type == BulkImportType.challan;
    final validCount = isChallan
        ? (_challanPreview?.validEntries.length ?? 0)
        : (_payRecPreview?.validEntries.length ?? 0);
    final dupCount = isChallan
        ? (_challanPreview?.duplicateSkipped ?? 0)
        : (_payRecPreview?.duplicateSkipped ?? 0);
    final errors = isChallan
        ? (_challanPreview?.errors ?? const <String>[])
        : (_payRecPreview?.errors ?? const <String>[]);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Icon(Icons.upload_file_rounded, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(
            isChallan
                ? 'Bulk Import Challans (CSV / Excel)'
                : 'Bulk Import Payment Receive (CSV / Excel)',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pick a .csv or .xlsx file. Duplicate rows (matching Date + Party + Challan/Amount) are skipped automatically.',
              style: TextStyle(fontSize: 12.5, color: AppColors.mutedBodyText(context)),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                AppPrimaryButton(
                  label: _fileName == null ? 'Choose CSV / Excel File' : 'Change File',
                  icon: Icons.folder_open,
                  onPressed: _isBusy ? null : _pickFile,
                ),
                AppSecondaryButton(
                  label: 'Save Sample CSV Template',
                  icon: Icons.download_outlined,
                  onPressed: _isBusy ? null : _downloadSampleCsv,
                ),
              ],
            ),
            if (_fileName != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: AppColors.primary.withValues(alpha: 0.06),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'File: $_fileName',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Valid to Import: $validCount  •  Duplicates Skipped: $dupCount  •  Warnings: ${errors.length}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    if (_challanPreview != null &&
                        _challanPreview!.missingParties.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'New Parties to Auto-Create: ${_challanPreview!.missingParties.join(', ')}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.amberAccent,
                          ),
                        ),
                      ),
                    if (validCount > 0) ...[
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 150),
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: isChallan
                                ? _challanPreview!.validEntries
                                    .take(5)
                                    .map(
                                      (c) => Text(
                                        '• #${c.challanNo} | ${Formatters.shortDate(c.date)} | ${c.partyName} | ${Formatters.currency(c.finalAmount)}',
                                        style: const TextStyle(fontSize: 11.5),
                                      ),
                                    )
                                    .toList()
                                : _payRecPreview!.validEntries
                                    .take(5)
                                    .map(
                                      (p) => Text(
                                        '• ${Formatters.shortDate(p.aavelDate)} | ${p.partyName} | ${p.firmName} | ${Formatters.currency(p.billAmount)}',
                                        style: const TextStyle(fontSize: 11.5),
                                      ),
                                    )
                                    .toList(),
                          ),
                        ),
                      ),
                    ],
                    if (errors.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        errors.take(3).join('\n'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.warningText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isBusy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        AppPrimaryButton(
          label: _isBusy ? 'Importing...' : 'Import $validCount Rows',
          icon: Icons.check_circle_outline,
          onPressed: (_isBusy || validCount == 0) ? null : _commitImport,
        ),
      ],
    );
  }
}
