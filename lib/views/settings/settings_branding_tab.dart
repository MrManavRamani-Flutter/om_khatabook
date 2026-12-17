import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/branding_dialogs.dart';
import '../../widgets/common/app_ui.dart';
import '../../widgets/password_confirmation_dialog.dart';

/// Company & Branding Settings Tab (Official Logo, GSTIN, Bank Details & Operator Profile).
class SettingsBrandingTab extends StatefulWidget {
  const SettingsBrandingTab({super.key});

  @override
  State<SettingsBrandingTab> createState() => _SettingsBrandingTabState();
}

class _SettingsBrandingTabState extends State<SettingsBrandingTab> {
  late final TextEditingController _companyNameController;
  late final TextEditingController _companyTaglineController;
  late final TextEditingController _companyAddressController;
  late final TextEditingController _companyGstinController;
  late final TextEditingController _companyPhoneController;
  late final TextEditingController _companyEmailController;
  late final TextEditingController _bankNameController;
  late final TextEditingController _bankAccountNoController;
  late final TextEditingController _bankIfscController;
  late final TextEditingController _bankBranchController;
  late final TextEditingController _manualLogoPathController;
  late final TextEditingController _adminNameController;
  late final TextEditingController _adminRoleController;
  late final TextEditingController _manualAvatarPathController;

  @override
  void initState() {
    super.initState();
    final provider = context.read<ChallanProvider>();
    _companyNameController = TextEditingController(text: provider.companyName);
    _companyTaglineController = TextEditingController(text: provider.companyTagline);
    _companyAddressController = TextEditingController(text: provider.companyAddress);
    _companyGstinController = TextEditingController(text: provider.companyGstin);
    _companyPhoneController = TextEditingController(text: provider.companyPhone);
    _companyEmailController = TextEditingController(text: provider.companyEmail);
    _bankNameController = TextEditingController(text: provider.bankName);
    _bankAccountNoController = TextEditingController(text: provider.bankAccountNo);
    _bankIfscController = TextEditingController(text: provider.bankIfsc);
    _bankBranchController = TextEditingController(text: provider.bankBranch);
    _manualLogoPathController = TextEditingController();
    _adminNameController = TextEditingController(text: provider.adminName);
    _adminRoleController = TextEditingController(text: provider.adminRole);
    _manualAvatarPathController = TextEditingController();
  }

  @override
  void dispose() {
    _companyNameController.dispose();
    _companyTaglineController.dispose();
    _companyAddressController.dispose();
    _companyGstinController.dispose();
    _companyPhoneController.dispose();
    _companyEmailController.dispose();
    _bankNameController.dispose();
    _bankAccountNoController.dispose();
    _bankIfscController.dispose();
    _bankBranchController.dispose();
    _manualLogoPathController.dispose();
    _adminNameController.dispose();
    _adminRoleController.dispose();
    _manualAvatarPathController.dispose();
    super.dispose();
  }

  Future<void> _loadImageFromPath({
    required TextEditingController controller,
    required ValueChanged<String> onLoaded,
    required String successMessage,
  }) async {
    final path = controller.text.trim();
    if (path.isEmpty) return;

    try {
      final file = File(path);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        onLoaded(base64Encode(bytes));
        controller.clear();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(successMessage),
              backgroundColor: AppColors.primary,
            ),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File does not exist at specified path.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading file: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 768;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 14 : 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppSectionHeader(
                title: AppStrings.settingsTabBranding,
                subtitle:
                    'Manage your company logo, GSTIN, invoice/bank details, and operator profile.',
              ),
              const SizedBox(height: 20),
              _buildCompanyBrandingCard(context, provider, isDark),
              const SizedBox(height: 18),
              _buildAdminProfileCard(context, provider, isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompanyBrandingCard(
    BuildContext context,
    ChallanProvider provider,
    bool isDark,
  ) {
    final hasCustomLogo = provider.appLogoBase64.isNotEmpty;

    return AppCard(
      padding: const EdgeInsets.all(22),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCardHeader(
            context,
            icon: Icons.business_center,
            title: AppStrings.companyBrandingCardTitle,
            subtitle: 'Applied to invoices, reports, and header.',
          ),
          const SizedBox(height: 18),
          const Divider(height: 1),
          const SizedBox(height: 18),
          _buildImageBanner(
            context,
            isDark: isDark,
            avatarWidget: const AppLogoWidget(
              size: 64,
              borderRadius: 14,
              showEditBadge: false,
            ),
            title: hasCustomLogo ? 'Custom Brand Logo' : 'Default OM Mavtar Logo',
            badgeLabel: hasCustomLogo ? 'Active' : 'Built-in Asset',
            isCustom: hasCustomLogo,
            description: 'Upload PNG, JPG, or WEBP logo.',
            actions: [
              AppPrimaryButton(
                icon: Icons.file_upload_outlined,
                label: 'Change Brand Logo...',
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                onPressed: () async {
                  final b64 = await BrandingDialogs.pickImageAsBase64();
                  if (b64 != null && b64.isNotEmpty) {
                    provider.setAppLogoBase64(b64);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Company brand logo updated successfully!'),
                          backgroundColor: AppColors.primary,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  }
                },
              ),
              if (hasCustomLogo)
                AppSecondaryButton(
                  icon: Icons.restore,
                  label: 'Reset to Default Logo',
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onPressed: () {
                    provider.setAppLogoBase64('');
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Brand logo reset to default OM Mavtar Group logo.'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manualLogoPathController,
                  decoration: InputDecoration(
                    labelText: 'Or Local Logo File Path',
                    hintText: '/path/to/logo.png',
                    isDense: true,
                    prefixIcon: const Icon(Icons.folder_open, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AppPrimaryButton(
                label: 'Load File',
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                onPressed: () => _loadImageFromPath(
                  controller: _manualLogoPathController,
                  onLoaded: provider.setAppLogoBase64,
                  successMessage: 'Loaded and saved logo from file path!',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Company & Invoice Details (Dynamic for PDF Statements & Reports)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.mutedBodyText(context, alpha: 0.9),
            ),
          ),
          const SizedBox(height: 10),
          _buildInputField(
            controller: _companyNameController,
            label: 'Company / Business Legal Name *',
            hint: 'e.g. OM Mavtar Group',
            icon: Icons.storefront_outlined,
            isDark: isDark,
          ),
          const SizedBox(height: 14),
          _buildInputField(
            controller: _companyTaglineController,
            label: 'Business Tagline / Subtitle',
            hint: 'e.g. Khata Book Desktop & Mobile',
            icon: Icons.subtitles_outlined,
            isDark: isDark,
          ),
          const SizedBox(height: 14),
          _buildInputField(
            controller: _companyAddressController,
            label: 'Office / Factory Address (Printed on Invoices)',
            hint: 'e.g. Ring Road, Surat, Gujarat - 395002',
            icon: Icons.location_on_outlined,
            isDark: isDark,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildInputField(
                  controller: _companyGstinController,
                  label: 'Company GSTIN No.',
                  hint: 'e.g. 24AAAFO8899M1Z3',
                  icon: Icons.receipt_outlined,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInputField(
                  controller: _companyPhoneController,
                  label: 'Company Contact Phone',
                  hint: 'e.g. +91 98250 12345',
                  icon: Icons.phone_outlined,
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildInputField(
                  controller: _companyEmailController,
                  label: 'Company Official Email',
                  hint: 'e.g. info@ommavtar.com',
                  icon: Icons.email_outlined,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInputField(
                  controller: _bankNameController,
                  label: 'Bank Name (Invoice Payment)',
                  hint: 'e.g. State Bank of India',
                  icon: Icons.account_balance_outlined,
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildInputField(
                  controller: _bankAccountNoController,
                  label: 'Bank Account Number',
                  hint: 'e.g. 39820011002233',
                  icon: Icons.credit_card_outlined,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInputField(
                  controller: _bankIfscController,
                  label: 'Bank IFSC Code',
                  hint: 'e.g. SBIN0001234',
                  icon: Icons.tag_outlined,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInputField(
                  controller: _bankBranchController,
                  label: 'Branch Name',
                  hint: 'e.g. Ring Road Branch, Surat',
                  icon: Icons.store_outlined,
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: AppPrimaryButton(
              icon: Icons.check,
              label: 'Save Company & Invoice Details',
              onPressed: () => _saveCompanyDetails(context, provider),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveCompanyDetails(
    BuildContext context,
    ChallanProvider provider,
  ) async {
    final name = _companyNameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Company name cannot be blank.'),
          backgroundColor: AppColors.warningText,
        ),
      );
      return;
    }

    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Update Branding',
      message:
          'Enter password to confirm updating company and invoice details for "$name".',
      actionLabel: 'Save Details',
      icon: Icons.branding_watermark,
      iconColor: AppColors.primary,
    );
    if (!confirmed || !context.mounted) return;

    provider.setCompanyDetails(
      name: name,
      tagline: _companyTaglineController.text.trim(),
      address: _companyAddressController.text.trim(),
      gstin: _companyGstinController.text.trim(),
      phone: _companyPhoneController.text.trim(),
      email: _companyEmailController.text.trim(),
      bankName: _bankNameController.text.trim(),
      bankAccountNo: _bankAccountNoController.text.trim(),
      bankIfsc: _bankIfscController.text.trim(),
      bankBranch: _bankBranchController.text.trim(),
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Company and invoice details saved successfully! All PDF outputs updated.',
        ),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildAdminProfileCard(
    BuildContext context,
    ChallanProvider provider,
    bool isDark,
  ) {
    final hasCustomPhoto = provider.profileLogoBase64.isNotEmpty;

    return AppCard(
      padding: const EdgeInsets.all(22),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCardHeader(
            context,
            icon: Icons.person_pin_circle_outlined,
            title: AppStrings.adminProfileCardTitle,
            subtitle: 'Displayed on sidebar and audit logs.',
          ),
          const SizedBox(height: 18),
          const Divider(height: 1),
          const SizedBox(height: 18),
          _buildImageBanner(
            context,
            isDark: isDark,
            avatarWidget: const ProfileAvatarWidget(radius: 32, showEditBadge: false),
            title: hasCustomPhoto ? 'Custom Profile Photo' : 'Default Initials',
            badgeLabel: hasCustomPhoto ? 'Active' : 'Auto Generated',
            isCustom: hasCustomPhoto,
            description: 'Upload photo or avatar.',
            actions: [
              AppPrimaryButton(
                icon: Icons.add_a_photo_outlined,
                label: 'Change Avatar Photo...',
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                onPressed: () async {
                  final b64 = await BrandingDialogs.pickImageAsBase64();
                  if (b64 != null && b64.isNotEmpty) {
                    provider.setProfileLogoBase64(b64);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Profile avatar updated successfully!'),
                          backgroundColor: AppColors.primary,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  }
                },
              ),
              if (hasCustomPhoto)
                AppSecondaryButton(
                  icon: Icons.restore,
                  label: 'Reset to Initial Letter',
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onPressed: () {
                    provider.setProfileLogoBase64('');
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Avatar reset to initial letter.'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manualAvatarPathController,
                  decoration: InputDecoration(
                    labelText: 'Or Local Avatar File Path',
                    hintText: '/path/to/my_photo.jpg',
                    isDense: true,
                    prefixIcon: const Icon(Icons.image_search, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AppPrimaryButton(
                label: 'Load Photo',
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                onPressed: () => _loadImageFromPath(
                  controller: _manualAvatarPathController,
                  onLoaded: provider.setProfileLogoBase64,
                  successMessage: 'Loaded and saved profile avatar from file path!',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Profile Credentials',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.mutedBodyText(context, alpha: 0.9),
            ),
          ),
          const SizedBox(height: 10),
          _buildInputField(
            controller: _adminNameController,
            label: 'Operator / Owner Full Name *',
            hint: 'e.g. Manav Ramani',
            icon: Icons.person_outline,
            isDark: isDark,
          ),
          const SizedBox(height: 14),
          _buildInputField(
            controller: _adminRoleController,
            label: 'Designation / Title',
            hint: 'e.g. Owner / Administrator',
            icon: Icons.badge_outlined,
            isDark: isDark,
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: AppPrimaryButton(
              icon: Icons.check,
              label: 'Save Profile Changes',
              onPressed: () => _saveAdminProfile(context, provider),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveAdminProfile(
    BuildContext context,
    ChallanProvider provider,
  ) async {
    final name = _adminNameController.text.trim();
    final role = _adminRoleController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Operator name cannot be blank.'),
          backgroundColor: AppColors.warningText,
        ),
      );
      return;
    }

    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Update Profile',
      message: 'Enter password to confirm updating operator profile to "$name".',
      actionLabel: 'Save Profile',
      icon: Icons.person_outline,
      iconColor: AppColors.primary,
    );
    if (!confirmed || !context.mounted) return;

    provider.setAdminProfile(
      name: name,
      role: role.isNotEmpty ? role : 'Administrator',
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Profile updated successfully!'),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildCardHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.primary, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.mutedBodyText(context, alpha: 0.75),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildImageBanner(
    BuildContext context, {
    required bool isDark,
    required Widget avatarWidget,
    required String title,
    required String badgeLabel,
    required bool isCustom,
    required String description,
    required List<Widget> actions,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.white.withValues(alpha: 0.03)
            : AppColors.lightScaffold,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.dividerLine(context, alpha: 0.2)),
      ),
      child: Row(
        children: [
          avatarWidget,
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                    const SizedBox(width: 8),
                    AppStatusBadge(
                      label: badgeLabel,
                      color: isCustom ? AppColors.primary : AppColors.slateText,
                      backgroundColor: isCustom
                          ? AppColors.primary.withValues(alpha: 0.15)
                          : AppColors.grey.withValues(alpha: 0.15),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(fontSize: 11.5, color: AppColors.mutedBodyText(context)),
                ),
                const SizedBox(height: 12),
                Wrap(spacing: 10, runSpacing: 8, children: actions),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required bool isDark,
  }) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        filled: true,
        fillColor: isDark
            ? AppColors.white.withValues(alpha: 0.03)
            : AppColors.lightScaffold,
      ),
    );
  }
}

