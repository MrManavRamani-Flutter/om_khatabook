import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../models/challan_entry.dart';
import '../services/export_service.dart';
import '../theme/app_theme.dart';

class ReportPdfPreviewDialog extends StatefulWidget {
  final List<ChallanEntry> entries;
  final String title;
  final String subtitle;
  final String filterSummary;
  final bool sortAscending;

  const ReportPdfPreviewDialog({
    super.key,
    required this.entries,
    this.title = 'OM Mavtar Group',
    this.subtitle = 'Challan & Billing Ledger Report',
    this.filterSummary = 'All Records',
    this.sortAscending = false,
  });

  @override
  State<ReportPdfPreviewDialog> createState() => _ReportPdfPreviewDialogState();
}

class _ReportPdfPreviewDialogState extends State<ReportPdfPreviewDialog> {
  bool _isSaving = false;
  Uint8List? _cachedBytes;

  Future<Uint8List> _buildPdfBytes() async {
    return _cachedBytes ??= await ExportService.generatePdfData(
      entries: widget.entries,
      title: widget.title,
      subtitle: widget.subtitle,
      filterSummary: widget.filterSummary,
      sortAscending: widget.sortAscending,
    );
  }

  Future<void> _saveAndOpenPdf() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final path = await ExportService.savePdfToDocuments(
        entries: widget.entries,
        title: widget.title,
        subtitle: widget.subtitle,
        filterSummary: widget.filterSummary,
        sortAscending: widget.sortAscending,
      );
      if (Platform.isMacOS) {
        await Process.run('open', [path]);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF saved to: $path'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _printPdf() async {
    try {
      final bytes = await _buildPdfBytes();
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'OM_Mavtar_Report_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Print unavailable: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.of(context).size;

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: (size.width * 0.92).clamp(360.0, 1180.0),
        height: (size.height * 0.90).clamp(420.0, 880.0),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111622) : const Color(0xFFF8FAFC),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                border: Border(
                  bottom: BorderSide(
                    color: Theme.of(context).dividerColor.withValues(alpha: 0.16),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.picture_as_pdf, color: AppColors.primary, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Financial Report PDF Preview',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${widget.entries.length} records • ${widget.filterSummary}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.color
                                ?.withValues(alpha: 0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : _saveAndOpenPdf,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_rounded, size: 17),
                    label: Text(Platform.isMacOS ? 'Save & Open PDF' : 'Save PDF'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _printPdf,
                    icon: const Icon(Icons.print_rounded, size: 17),
                    label: const Text('Print'),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'Close Preview',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                child: PdfPreview(
                  build: (_) => _buildPdfBytes(),
                  initialPageFormat: PdfPageFormat.a4.landscape,
                  canChangePageFormat: false,
                  canChangeOrientation: false,
                  canDebug: false,
                  allowPrinting: true,
                  allowSharing: true,
                  maxPageWidth: 960,
                  pdfFileName: 'OM_Mavtar_Financial_Report.pdf',
                  loadingWidget: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('Generating Financial Report PDF...'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
