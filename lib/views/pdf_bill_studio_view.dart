import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../widgets/branding_dialogs.dart';
import '../widgets/common/app_pdf_zoom_preview.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/payment_receive/payment_receive_pdf_builder.dart';

/// Sidebar screen for editing Challan Bill PDF format, Owner/Company details,
/// Logo/Icon presets, and viewing a live interactive PDF preview.
class PdfBillStudioView extends StatefulWidget {
  final int initialTab;
  const PdfBillStudioView({super.key, this.initialTab = 0});

  @override
  State<PdfBillStudioView> createState() => _PdfBillStudioViewState();
}

class _PdfBillStudioViewState extends State<PdfBillStudioView> {
  late final TextEditingController _billTitleCtrl;
  late final TextEditingController _termsCtrl;
  late final TextEditingController _companyNameCtrl;
  late final TextEditingController _companyTaglineCtrl;
  late final TextEditingController _companyAddressCtrl;
  late final TextEditingController _companyGstinCtrl;
  late final TextEditingController _companyPhoneCtrl;
  late final TextEditingController _companyEmailCtrl;
  late final TextEditingController _bankNameCtrl;
  late final TextEditingController _bankAccountCtrl;
  late final TextEditingController _bankIfscCtrl;
  late final TextEditingController _bankBranchCtrl;
  late final TextEditingController _adminNameCtrl;
  late final TextEditingController _adminRoleCtrl;

  int _previewRevision = 0;
  late int _studioTab; // 0 = Challan Bill Studio, 1 = Payment Receive PDF Builder

  @override
  void initState() {
    super.initState();
    _studioTab = widget.initialTab;
    final p = context.read<ChallanProvider>();
    _billTitleCtrl = TextEditingController(text: p.pdfBillTitle);
    _termsCtrl = TextEditingController(text: p.pdfTermsText);
    _companyNameCtrl = TextEditingController(text: p.companyName);
    _companyTaglineCtrl = TextEditingController(text: p.companyTagline);
    _companyAddressCtrl = TextEditingController(text: p.companyAddress);
    _companyGstinCtrl = TextEditingController(text: p.companyGstin);
    _companyPhoneCtrl = TextEditingController(text: p.companyPhone);
    _companyEmailCtrl = TextEditingController(text: p.companyEmail);
    _bankNameCtrl = TextEditingController(text: p.bankName);
    _bankAccountCtrl = TextEditingController(text: p.bankAccountNo);
    _bankIfscCtrl = TextEditingController(text: p.bankIfsc);
    _bankBranchCtrl = TextEditingController(text: p.bankBranch);
    _adminNameCtrl = TextEditingController(text: p.adminName);
    _adminRoleCtrl = TextEditingController(text: p.adminRole);
  }

  @override
  void dispose() {
    _billTitleCtrl.dispose();
    _termsCtrl.dispose();
    _companyNameCtrl.dispose();
    _companyTaglineCtrl.dispose();
    _companyAddressCtrl.dispose();
    _companyGstinCtrl.dispose();
    _companyPhoneCtrl.dispose();
    _companyEmailCtrl.dispose();
    _bankNameCtrl.dispose();
    _bankAccountCtrl.dispose();
    _bankIfscCtrl.dispose();
    _bankBranchCtrl.dispose();
    _adminNameCtrl.dispose();
    _adminRoleCtrl.dispose();
    super.dispose();
  }

  void _saveAllChanges(ChallanProvider p) {
    p.setCompanyDetails(
      name: _companyNameCtrl.text.trim().isEmpty
          ? 'OM Mavtar Group'
          : _companyNameCtrl.text.trim(),
      tagline: _companyTaglineCtrl.text.trim(),
      address: _companyAddressCtrl.text.trim(),
      gstin: _companyGstinCtrl.text.trim().toUpperCase(),
      phone: _companyPhoneCtrl.text.trim(),
      email: _companyEmailCtrl.text.trim(),
      bankName: _bankNameCtrl.text.trim(),
      bankAccountNo: _bankAccountCtrl.text.trim(),
      bankIfsc: _bankIfscCtrl.text.trim().toUpperCase(),
      bankBranch: _bankBranchCtrl.text.trim(),
    );
    p.setAdminProfile(
      name: _adminNameCtrl.text.trim().isEmpty
          ? 'OM Mavtar Admin'
          : _adminNameCtrl.text.trim(),
      role: _adminRoleCtrl.text.trim().isEmpty
          ? 'Administrator'
          : _adminRoleCtrl.text.trim(),
    );
    p.setPdfFormatSettings(
      billTitle: _billTitleCtrl.text.trim(),
      termsText: _termsCtrl.text.trim(),
    );
    setState(() => _previewRevision++);
    AppSnackBar.showRaw(context, 
      SnackBar(
        content: const Text('PDF format & Owner details saved and preview updated.'),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  ChallanEntry _previewEntry(ChallanProvider p) {
    if (p.challans.isNotEmpty) {
      return p.challans.first;
    }
    final now = DateTime.now();
    return ChallanEntry(
      id: 'sample_preview',
      date: now,
      challanNo: '101',
      partyId: 'sample_party',
      partyName: 'SAMPLE TEXTILES SURAT',
      designNo: 'D-101',
      description: 'TOP (24 TO 36)',
      qty: 20,
      rate: 500,
      challanAmount: 10000,
      discountPercent: 10,
      discountAmount: 1000,
      gstBillNo: 'OM-101',
      gstAmount: 450,
      finalAmount: 9450,
      paidAmount: 0,
      paymentOption: PaymentOption.cash,
      isCashPaid: false,
      paymentDueDate: now.add(const Duration(days: 60)),
      createdAt: now,
      items: const [
        ChallanLineItem(
          designNo: 'D-101',
          description: 'TOP (24 TO 36)',
          qty: 10,
          rate: 500,
          amount: 5000,
        ),
        ChallanLineItem(
          designNo: 'D-102',
          description: 'KALLI (20 TO 40)',
          qty: 10,
          rate: 500,
          amount: 5000,
        ),
      ],
    );
  }

  Party? _previewParty(ChallanProvider p, ChallanEntry entry) {
    for (final party in p.parties) {
      if (party.id == entry.partyId ||
          party.name.trim().toUpperCase() ==
              entry.partyName.trim().toUpperCase()) {
        return party;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenW = MediaQuery.of(context).size.width;
    final isWide = screenW >= 1060;
    final sampleEntry = _previewEntry(p);
    final sampleParty = _previewParty(p, sampleEntry);
    final pageFormat =
        p.pdfPageFormat == 'a5' ? PdfPageFormat.a5 : PdfPageFormat.a4;

    final editorPane = SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildIconSelectorCard(context, p, isDark),
          const SizedBox(height: 14),
          _buildPdfFormatCard(context, p),
          const SizedBox(height: 14),
          _buildOwnerDetailsCard(context, p),
          const SizedBox(height: 16),
          AppPrimaryButton(
            icon: Icons.save_rounded,
            label: 'Save Owner & PDF Format',
            padding: const EdgeInsets.symmetric(vertical: 14),
            onPressed: () => _saveAllChanges(p),
          ),
        ],
      ),
    );

    final previewPane = Container(
      margin: EdgeInsets.fromLTRB(isWide ? 0 : 16, 16, 16, 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.dividerLine(context, alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: AppColors.dividerLine(context, alpha: 0.16),
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.picture_as_pdf_rounded,
                    size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Live Bill PDF Preview (Challan #${sampleEntry.challanNo})',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _saveAllChanges(p),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Apply & Refresh', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(14)),
              child: AppPdfZoomPreview(
                leading: const Text(
                  'Zoom & Pan',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                child: PdfPreview(
                key: ValueKey(
                  'studio_${_previewRevision}_${p.pdfPageFormat}_${p.pdfShowLogo}_${p.pdfShowBankDetails}_${p.pdfShowQrCode}_${p.pdfShowTerms}_${p.selectedLogoPreset}_${p.appLogoBase64.hashCode}',
                ),
                build: (_) => ExportService.generateSingleInvoicePdfData(
                  entry: sampleEntry,
                  party: sampleParty,
                  pageFormat: pageFormat,
                  companyName: _companyNameCtrl.text.trim().isNotEmpty
                      ? _companyNameCtrl.text.trim()
                      : p.companyName,
                  companyTagline: _companyTaglineCtrl.text.trim(),
                  companyAddress: _companyAddressCtrl.text.trim(),
                  companyGstin: _companyGstinCtrl.text.trim(),
                  companyPhone: _companyPhoneCtrl.text.trim(),
                  companyEmail: _companyEmailCtrl.text.trim(),
                  bankName: _bankNameCtrl.text.trim(),
                  bankAccountNo: _bankAccountCtrl.text.trim(),
                  bankIfsc: _bankIfscCtrl.text.trim(),
                  bankBranch: _bankBranchCtrl.text.trim(),
                  customLogoBytes: p.appLogoBase64.isNotEmpty
                      ? base64Decode(p.appLogoBase64)
                      : null,
                  defaultLogoAsset: p.selectedLogoPreset,
                  billTitleOverride: _billTitleCtrl.text.trim(),
                  showLogo: p.pdfShowLogo,
                  showBankDetails: p.pdfShowBankDetails,
                  showQrCode: p.pdfShowQrCode,
                  showTerms: p.pdfShowTerms,
                  customTermsText: _termsCtrl.text.trim(),
                ),
                initialPageFormat: pageFormat,
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
                allowPrinting: true,
                allowSharing: true,
                maxPageWidth: 660,
                pdfFileName: 'Bill_Format_Preview.pdf',
              ),
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 14),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(
                bottom: BorderSide(
                  color: AppColors.dividerLine(context, alpha: 0.16),
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.picture_as_pdf_outlined,
                      color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PDF Bill Format & Owner Studio',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Customize Challan PDF layout, Owner/Company details, Logo icons, or build custom Payment Receive PDFs.',
                        style: TextStyle(fontSize: 12, color: AppColors.grey),
                      ),
                    ],
                  ),
                ),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      label: Text('Challan Bill Studio'),
                      icon: Icon(Icons.receipt_long_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('Payment Receive PDF Builder'),
                      icon: Icon(Icons.view_column_outlined, size: 16),
                    ),
                  ],
                  selected: {_studioTab},
                  onSelectionChanged: (s) => setState(() => _studioTab = s.first),
                ),
              ],
            ),
          ),
          Expanded(
            child: _studioTab == 1
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: PaymentReceivePdfBuilder(),
                  )
                : (isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(width: 470, child: editorPane),
                          Expanded(child: previewPane),
                        ],
                      )
                    : Column(
                        children: [
                          Expanded(flex: 5, child: editorPane),
                          Expanded(flex: 5, child: previewPane),
                        ],
                      )),
          ),
        ],
      ),
    );
  }

  Widget _buildIconSelectorCard(
    BuildContext context,
    ChallanProvider p,
    bool isDark,
  ) {
    final hasCustom = p.appLogoBase64.isNotEmpty;
    return AppCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'App & Bill Icon Presets',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Select default icon, switch back to classic icon anytime, or upload a custom logo.',
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.mutedBodyText(context),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final preset in ChallanProvider.logoPresets)
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    p.setSelectedLogoPreset(preset.assetPath);
                    setState(() => _previewRevision++);
                    AppSnackBar.show(
                      context,
                      message: 'App & Desktop Icon switched to ${preset.label}',
                      icon: Icons.check_circle_outline,
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: !hasCustom && p.selectedLogoPreset == preset.assetPath
                          ? AppColors.primary.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: !hasCustom &&
                                p.selectedLogoPreset == preset.assetPath
                            ? AppColors.primary
                            : AppColors.dividerLine(context, alpha: 0.3),
                        width: !hasCustom &&
                                p.selectedLogoPreset == preset.assetPath
                            ? 1.5
                            : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset(
                            preset.assetPath,
                            width: 32,
                            height: 32,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          preset.label,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () {
                  final nextPreset = p.selectedLogoPreset == StorageService.defaultLogoAsset
                      ? StorageService.classicLogoAsset
                      : StorageService.defaultLogoAsset;
                  p.setSelectedLogoPreset(nextPreset, restartApp: true);
                },
                icon: const Icon(Icons.restart_alt, size: 16),
                label: const Text('Switch Icon & Restart App'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final b64 = await BrandingDialogs.pickImageAsBase64();
                  if (b64 != null && b64.isNotEmpty) {
                    p.setAppLogoBase64(b64);
                    if (mounted) setState(() => _previewRevision++);
                  }
                },
                icon: const Icon(Icons.upload_outlined, size: 16),
                label: Text(
                  hasCustom ? 'Custom Logo Active' : 'Upload Custom...',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPdfFormatCard(BuildContext context, ChallanProvider p) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bill PDF Format & Sections',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _billTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Custom Bill Title (Optional)',
                    hintText: 'DELIVERY CHALLAN / TAX INVOICE',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'a4', label: Text('A4')),
                  ButtonSegment(value: 'a5', label: Text('A5')),
                ],
                selected: {p.pdfPageFormat},
                onSelectionChanged: (s) {
                  p.setPdfFormatSettings(pageFormat: s.first);
                  setState(() => _previewRevision++);
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Company Logo in PDF', style: TextStyle(fontSize: 12.5)),
                  value: p.pdfShowLogo,
                  onChanged: (v) {
                    p.setPdfFormatSettings(showLogo: v);
                    setState(() => _previewRevision++);
                  },
                ),
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Bank Account Details', style: TextStyle(fontSize: 12.5)),
                  value: p.pdfShowBankDetails,
                  onChanged: (v) {
                    p.setPdfFormatSettings(showBankDetails: v);
                    setState(() => _previewRevision++);
                  },
                ),
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show GST Verification QR Code', style: TextStyle(fontSize: 12.5)),
                  value: p.pdfShowQrCode,
                  onChanged: (v) {
                    p.setPdfFormatSettings(showQrCode: v);
                    setState(() => _previewRevision++);
                  },
                ),
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Terms & Conditions', style: TextStyle(fontSize: 12.5)),
                  value: p.pdfShowTerms,
                  onChanged: (v) {
                    p.setPdfFormatSettings(showTerms: v);
                    setState(() => _previewRevision++);
                  },
                ),
              ],
            ),
          ),
          if (p.pdfShowTerms) ...[
            const SizedBox(height: 6),
            TextField(
              controller: _termsCtrl,
              maxLines: 3,
              style: const TextStyle(fontSize: 12),
              decoration: const InputDecoration(
                labelText: 'Terms & Conditions Lines',
                isDense: true,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOwnerDetailsCard(BuildContext context, ChallanProvider p) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Owner & Company Details',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _companyNameCtrl,
                  decoration: const InputDecoration(labelText: 'Company / Business Name', isDense: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _companyTaglineCtrl,
                  decoration: const InputDecoration(labelText: 'Tagline', isDense: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _companyAddressCtrl,
            decoration: const InputDecoration(labelText: 'Business Address', isDense: true),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _companyGstinCtrl,
                  decoration: const InputDecoration(labelText: 'Company GSTIN', isDense: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _companyPhoneCtrl,
                  decoration: const InputDecoration(labelText: 'Phone / WhatsApp', isDense: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _companyEmailCtrl,
            decoration: const InputDecoration(labelText: 'Email Address', isDense: true),
          ),
          const SizedBox(height: 14),
          const Text(
            'Invoice Bank Details & Operator',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _bankNameCtrl,
                  decoration: const InputDecoration(labelText: 'Bank Name', isDense: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _bankAccountCtrl,
                  decoration: const InputDecoration(labelText: 'Account No.', isDense: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _bankIfscCtrl,
                  decoration: const InputDecoration(labelText: 'IFSC Code', isDense: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _bankBranchCtrl,
                  decoration: const InputDecoration(labelText: 'Branch', isDense: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _adminNameCtrl,
                  decoration: const InputDecoration(labelText: 'Owner / Admin Name', isDense: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _adminRoleCtrl,
                  decoration: const InputDecoration(labelText: 'Role / Title', isDense: true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

