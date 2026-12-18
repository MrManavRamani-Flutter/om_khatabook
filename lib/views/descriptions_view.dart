import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/password_confirmation_dialog.dart';

/// Dedicated section to manage Challan Item Descriptions and Sizes.
/// Both lists are automatically combined (`Description - Size`) inside
/// Challan Entry's searchable Description/Size field.
class DescriptionsView extends StatefulWidget {
  const DescriptionsView({super.key});

  @override
  State<DescriptionsView> createState() => _DescriptionsViewState();
}

class _DescriptionsViewState extends State<DescriptionsView> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _newDescController = TextEditingController();
  final TextEditingController _newSizeController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _newDescController.dispose();
    _newSizeController.dispose();
    super.dispose();
  }

  Future<void> _addDescription(ChallanProvider provider) async {
    final text = _newDescController.text.trim();
    if (text.isEmpty) return;
    await provider.addChallanDescription(text);
    _newDescController.clear();
  }

  Future<void> _addSize(ChallanProvider provider) async {
    final text = _newSizeController.text.trim();
    if (text.isEmpty) return;
    await provider.addChallanSize(text);
    _newSizeController.clear();
  }

  Future<void> _confirmDeleteDescription(
    ChallanProvider provider,
    int idx,
    String label,
  ) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Delete Description',
      message: 'Enter your password/PIN to delete "$label" from presets.',
      actionLabel: AppStrings.delete,
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );
    if (confirmed == true && mounted) {
      await provider.deleteChallanDescription(idx);
    }
  }

  Future<void> _confirmDeleteSize(
    ChallanProvider provider,
    int idx,
    String label,
  ) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Delete Size',
      message: 'Enter your password/PIN to delete size "$label" from presets.',
      actionLabel: AppStrings.delete,
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );
    if (confirmed == true && mounted) {
      await provider.deleteChallanSize(idx);
    }
  }

  Future<void> _showRenameDialog({
    required String title,
    required String initialValue,
    required ValueChanged<String> onSave,
  }) async {
    final ctrl = TextEditingController(text: initialValue);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          inputFormatters: [
            DynamicCaseTextInputFormatter(
              context.read<ChallanProvider>().textCasingStyle,
            ),
          ],
          decoration: const InputDecoration(
            labelText: 'Value',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (val) => Navigator.of(ctx).pop(val.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          AppPrimaryButton(
            label: AppStrings.save,
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved != null && saved.isNotEmpty) {
      onSave(saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isMobile = MediaQuery.of(context).size.width < 820;
    final q = _searchQuery.trim().toLowerCase();

    final descriptions = provider.challanDescriptions;
    final sizes = provider.challanSizes;

    final filteredDescriptions = descriptions
        .asMap()
        .entries
        .where((e) => q.isEmpty || e.value.toLowerCase().contains(q))
        .toList();
    final filteredSizes = sizes
        .asMap()
        .entries
        .where((e) => q.isEmpty || e.value.toLowerCase().contains(q))
        .toList();

    final previewCombos = provider.combinedDescriptionSizeOptions
        .where((c) => c.contains(' - ') && (q.isEmpty || c.toLowerCase().contains(q)))
        .take(18)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: Padding(
        padding: EdgeInsets.all(isMobile ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSectionHeader(
              title: 'Descriptions & Sizes',
              subtitle:
                  'Manage Description & Size presets — combined automatically inside Challan Entry',
              actions: [
                AppSecondaryButton(
                  icon: Icons.restart_alt,
                  label: 'Reset Defaults',
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Reset Descriptions & Sizes?'),
                        content: const Text(
                          'This will restore the default Descriptions and Farma Sizes (18–42). Previously saved challans will not be affected.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text(AppStrings.cancel),
                          ),
                          AppPrimaryButton(
                            label: 'Reset',
                            onPressed: () => Navigator.of(ctx).pop(true),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await provider.resetDefaultDescriptionsAndSizes();
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppSearchField(
              controller: _searchController,
              hintText: 'Search descriptions, sizes, or combined presets...',
              currentQuery: _searchQuery,
              onChanged: (val) => setState(() => _searchQuery = val),
              onClear: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
            ),
            const SizedBox(height: 14),
            Expanded(
              child: isMobile
                  ? ListView(
                      children: [
                        _buildSectionPanel(
                          context: context,
                          title: '1. Descriptions (${descriptions.length})',
                          icon: Icons.short_text_rounded,
                          accentColor: AppColors.primary,
                          hintText: 'Add description (e.g. TOP, KALLI, SLEEV)',
                          controller: _newDescController,
                          onAdd: () => _addDescription(provider),
                          items: filteredDescriptions,
                          onEdit: (idx, current) => _showRenameDialog(
                            title: 'Edit Description',
                            initialValue: current,
                            onSave: (v) => provider.updateChallanDescription(idx, v),
                          ),
                          onDelete: (idx) => _confirmDeleteDescription(
                            provider,
                            idx,
                            descriptions[idx],
                          ),
                          shrinkWrap: true,
                        ),
                        const SizedBox(height: 14),
                        _buildSectionPanel(
                          context: context,
                          title: '2. Sizes (${sizes.length})',
                          icon: Icons.straighten_rounded,
                          accentColor: AppColors.cashInGreen,
                          hintText: 'Add size (e.g. 18, 20, 22, ..., 42, 44)',
                          controller: _newSizeController,
                          onAdd: () => _addSize(provider),
                          items: filteredSizes,
                          onEdit: (idx, current) => _showRenameDialog(
                            title: 'Edit Size',
                            initialValue: current,
                            onSave: (v) => provider.updateChallanSize(idx, v),
                          ),
                          onDelete: (idx) => _confirmDeleteSize(
                            provider,
                            idx,
                            sizes[idx],
                          ),
                          shrinkWrap: true,
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _buildSectionPanel(
                            context: context,
                            title: '1. Descriptions (${descriptions.length})',
                            icon: Icons.short_text_rounded,
                            accentColor: AppColors.primary,
                            hintText: 'Add description (e.g. TOP, KALLI, SLEEV)',
                            controller: _newDescController,
                            onAdd: () => _addDescription(provider),
                            items: filteredDescriptions,
                            onEdit: (idx, current) => _showRenameDialog(
                              title: 'Edit Description',
                              initialValue: current,
                              onSave: (v) =>
                                  provider.updateChallanDescription(idx, v),
                            ),
                            onDelete: (idx) => _confirmDeleteDescription(
                              provider,
                              idx,
                              descriptions[idx],
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildSectionPanel(
                            context: context,
                            title: '2. Sizes (${sizes.length})',
                            icon: Icons.straighten_rounded,
                            accentColor: AppColors.cashInGreen,
                            hintText: 'Add size (e.g. 18, 20, 22, ..., 42, 44)',
                            controller: _newSizeController,
                            onAdd: () => _addSize(provider),
                            items: filteredSizes,
                            onEdit: (idx, current) => _showRenameDialog(
                              title: 'Edit Size',
                              initialValue: current,
                              onSave: (v) => provider.updateChallanSize(idx, v),
                            ),
                            onDelete: (idx) => _confirmDeleteSize(
                            provider,
                            idx,
                            sizes[idx],
                          ),
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome, size: 16, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Combined Challan Search Presets (${descriptions.length * sizes.length} Desc + Size combinations ready)',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (previewCombos.isEmpty)
                    Text(
                      'Add at least one Description and one Size above to see combined suggestions in Challan Entry.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.mutedBodyText(context),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: previewCombos
                          .map(
                            (combo) => AppStatusBadge(
                              label: combo,
                              color: AppColors.primary,
                              backgroundColor:
                                  AppColors.primary.withValues(alpha: 0.1),
                              borderColor:
                                  AppColors.primary.withValues(alpha: 0.3),
                            ),
                          )
                          .toList(),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionPanel({
    required BuildContext context,
    required String title,
    required IconData icon,
    required Color accentColor,
    required String hintText,
    required TextEditingController controller,
    required VoidCallback onAdd,
    required List<MapEntry<int, String>> items,
    required void Function(int index, String current) onEdit,
    required ValueChanged<int> onDelete,
    bool shrinkWrap = false,
  }) {
    final casingStyle = context.read<ChallanProvider>().textCasingStyle;
    final listWidget = items.isEmpty
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                'No items found',
                style: TextStyle(color: AppColors.mutedBodyText(context)),
              ),
            ),
          )
        : SingleChildScrollView(
            physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items.map((entry) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () => onEdit(entry.key, entry.value),
                        child: Text(
                          entry.value,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () => onEdit(entry.key, entry.value),
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Icon(
                            Icons.edit_outlined,
                            size: 14,
                            color: AppColors.mutedBodyText(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () => onDelete(entry.key),
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: AppColors.warningAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          );

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 17),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  style: const TextStyle(fontSize: 12.5),
                  inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
                  decoration: InputDecoration(
                    hintText: hintText,
                    hintStyle: const TextStyle(fontSize: 12),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onSubmitted: (_) => onAdd(),
                ),
              ),
              const SizedBox(width: 8),
              AppPrimaryButton(
                icon: Icons.add,
                label: 'Add',
                backgroundColor: accentColor,
                onPressed: onAdd,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (shrinkWrap) listWidget else Expanded(child: listWidget),
        ],
      ),
    );
  }
}

