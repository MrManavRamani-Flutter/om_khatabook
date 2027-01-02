import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../models/challan_entry.dart';
import '../services/export_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/common/app_pdf_zoom_preview.dart';

class ReportPdfPreviewDialog extends StatefulWidget {
  final List<ChallanEntry> entries;
  final String title;
  final String subtitle;
  final String filterSummary;
  final bool sortAscending;
  final Uint8List? initialBytes;
  final Future<Uint8List> Function()? pdfBuilder;
  final String dialogTitle;
  final String fileNamePrefix;
  final PdfPageFormat pageFormat;

  const ReportPdfPreviewDialog({
    super.key,
    this.entries = const [],
    this.title = 'OM Mavtar Group',
    this.subtitle = 'Challan & Billing Ledger Report',
    this.filterSummary = 'All Records',
    this.sortAscending = false,
    this.initialBytes,
    this.pdfBuilder,
    this.dialogTitle = 'Financial Report PDF Preview',
    this.fileNamePrefix = 'OM_Mavtar_Report',
    PdfPageFormat? pageFormat,
  }) : pageFormat = pageFormat ?? PdfPageFormat.a4;

  @override
  State<ReportPdfPreviewDialog> createState() => _ReportPdfPreviewDialogState();
}

class _ReportPdfPreviewDialogState extends State<ReportPdfPreviewDialog> {
  bool _isSaving = false;
  Uint8List? _cachedBytes;
  late final Future<Uint8List> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _cachedBytes = widget.initialBytes;
    _bytesFuture = _loadBytes();
  }

  Future<Uint8List> _loadBytes() async {
    if (_cachedBytes != null) return _cachedBytes!;
    if (widget.pdfBuilder != null) {
      _cachedBytes = await widget.pdfBuilder!();
      return _cachedBytes!;
    }
    _cachedBytes = await ExportService.generatePdfData(
      entries: widget.entries,
      title: widget.title,
      subtitle: widget.subtitle,
      filterSummary: widget.filterSummary,
      sortAscending: widget.sortAscending,
    );
    return _cachedBytes!;
  }

  Future<void> _saveAndOpenPdf() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final bytes = await _bytesFuture;
      final dir = await getApplicationDocumentsDirectory();
      final filename =
          '${widget.fileNamePrefix}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File('${dir.path}/$filename');
      await file.writeAsBytes(bytes);

      if (Platform.isMacOS) {
        await Process.run('open', [file.path]);
      }
      if (mounted) {
        AppSnackBar.showRaw(context, 
          SnackBar(
            content: Text('PDF saved to: ${file.path}'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showRaw(context, 
          SnackBar(content: Text('Could not save PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _printPdf() async {
    try {
      final bytes = await _bytesFuture;
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: '${widget.fileNamePrefix}_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } catch (e) {
      if (mounted) {
        AppSnackBar.showRaw(context, 
          SnackBar(content: Text('Print unavailable: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveFormat = widget.pdfBuilder == null && widget.initialBytes == null
        ? PdfPageFormat.a4.landscape
        : widget.pageFormat;

    return Dialog.fullscreen(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.dialogTitle,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              Text(
                widget.entries.isNotEmpty
                    ? '${widget.entries.length} records • ${widget.filterSummary}'
                    : widget.filterSummary,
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
          actions: [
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
            const SizedBox(width: 12),
          ],
        ),
        body: FutureBuilder<Uint8List>(
          future: _bytesFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, color: Colors.red, size: 40),
                      const SizedBox(height: 12),
                      Text(
                        'Failed to generate PDF: ${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Generating PDF Preview...'),
                  ],
                ),
              );
            }
            final pdfData = snapshot.data!;
            return AppPdfZoomPreview(
              leading: const Text(
                'Zoom & Pan',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
              child: PdfPreview(
                build: (_) async => pdfData,
                initialPageFormat: effectiveFormat,
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
                allowPrinting: true,
                allowSharing: !Platform.isMacOS,
                maxPageWidth: 1080,
                pdfFileName: '${widget.fileNamePrefix}.pdf',
              ),
            );
          },
        ),
      ),
    );
  }
}
