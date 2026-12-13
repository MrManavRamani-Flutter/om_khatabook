import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/challan_provider.dart';
import '../theme/app_theme.dart';
import 'password_confirmation_dialog.dart';

class AddEditPartyDialog extends StatefulWidget {
  final Party? partyToEdit;
  final String? initialName;

  const AddEditPartyDialog({super.key, this.partyToEdit, this.initialName});

  @override
  State<AddEditPartyDialog> createState() => _AddEditPartyDialogState();
}

class _AddEditPartyDialogState extends State<AddEditPartyDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _gstController = TextEditingController();
  final _discountPercentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.partyToEdit != null) {
      final p = widget.partyToEdit!;
      _nameController.text = p.name;
      _phoneController.text = p.phone;
      _addressController.text = p.address;
      _gstController.text = p.gstNumber;
      if (p.defaultDiscountPercent > 0) {
        _discountPercentController.text = p.defaultDiscountPercent % 1 == 0
            ? p.defaultDiscountPercent.toStringAsFixed(0)
            : p.defaultDiscountPercent.toStringAsFixed(2);
      }
    } else if (widget.initialName != null && widget.initialName!.trim().isNotEmpty) {
      _nameController.text = widget.initialName!.trim();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _gstController.dispose();
    _discountPercentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<ChallanProvider>();

    final formattedName = provider.formatCasedText(_nameController.text.trim());
    final formattedAddress = provider.formatCasedText(_addressController.text.trim());
    final phone = _phoneController.text.trim();
    final gstin = _gstController.text.trim().toUpperCase();
    final discountPct = double.tryParse(_discountPercentController.text.trim()) ?? 0.0;

    const uName = 'OM MAVTAR';
    const uRole = 'MASTER';

    final isEdit = widget.partyToEdit != null;
    if (isEdit) {
      final confirmed = await promptPasswordConfirmation(
        context,
        title: 'Confirm Edit Party',
        message: 'Enter password to confirm updating party "$formattedName".',
        actionLabel: 'Save Changes',
        icon: Icons.edit,
        iconColor: AppColors.primary,
      );

      if (!confirmed) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Password verification cancelled. Party details preserved.'),
              backgroundColor: AppColors.primaryDark,
              duration: const Duration(seconds: 2),
            ),
          );
        }
        return;
      }
    }

    if (widget.partyToEdit != null) {
      final updated = widget.partyToEdit!.copyWith(
        name: formattedName,
        phone: phone,
        address: formattedAddress,
        gstNumber: gstin,
        defaultDiscountPercent: discountPct.clamp(0.0, 100.0),
      );
      await provider.updateParty(updated, performedBy: uName, userRole: uRole);
      if (mounted) Navigator.of(context).pop(updated);
    } else {
      final created = await provider.addParty(
        name: formattedName,
        phone: phone,
        address: formattedAddress,
        gstNumber: gstin,
        defaultDiscountPercent: discountPct.clamp(0.0, 100.0),
        performedBy: uName,
        userRole: uRole,
      );
      if (mounted) Navigator.of(context).pop(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.partyToEdit != null;
    final provider = context.watch<ChallanProvider>();
    final casingStyle = provider.textCasingStyle;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _submit,
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _submit,
        const SingleActivator(LogicalKeyboardKey.enter, control: true): _submit,
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): _submit,
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop(),
      },
      child: Dialog.fullscreen(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            isEdit ? 'Edit Party' : 'Add New Party',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isMobile ? 640 : 1180),
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isMobile ? 16 : 24),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(isMobile ? 16 : 20),
                  child: Form(
                    key: _formKey,
                    child: FocusTraversalGroup(
                      policy: OrderedTraversalPolicy(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!isMobile) ...[
                            Text(
                              'EXCEL ROW ENTRY (Press Tab or Enter to move to next cell)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.4,
                                color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: TextFormField(
                                    controller: _nameController,
                                    autofocus: true,
                                    textInputAction: TextInputAction.next,
                                    onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                                    inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
                                    textCapitalization: casingStyle == TextCasingStyle.uppercase
                                        ? TextCapitalization.characters
                                        : (casingStyle == TextCasingStyle.titleCase
                                            ? TextCapitalization.words
                                            : TextCapitalization.none),
                                    decoration: InputDecoration(
                                      labelText: 'Party / Business Name *',
                                      isDense: true,
                                      hintText: casingStyle.apply('Manav Fab'),
                                    ),
                                    validator: (v) => v == null || v.trim().isEmpty
                                        ? 'Required'
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: _phoneController,
                                    keyboardType: TextInputType.phone,
                                    textInputAction: TextInputAction.next,
                                    onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                                    decoration: const InputDecoration(
                                      labelText: 'Phone',
                                      isDense: true,
                                      hintText: '98250 12345',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 3,
                                  child: TextFormField(
                                    controller: _addressController,
                                    textInputAction: TextInputAction.next,
                                    onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                                    inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
                                    textCapitalization: casingStyle == TextCasingStyle.uppercase
                                        ? TextCapitalization.characters
                                        : (casingStyle == TextCasingStyle.titleCase
                                            ? TextCapitalization.words
                                            : TextCapitalization.none),
                                    decoration: InputDecoration(
                                      labelText: 'Address / City',
                                      isDense: true,
                                      hintText: casingStyle.apply('Ring Road, Surat'),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: _gstController,
                                    textInputAction: TextInputAction.next,
                                    onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                                    textCapitalization: TextCapitalization.characters,
                                    decoration: const InputDecoration(
                                      labelText: 'GSTIN (Optional)',
                                      isDense: true,
                                      hintText: '24AAA...1Z5',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: _discountPercentController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => _submit(),
                                    decoration: const InputDecoration(
                                      labelText: 'Default Disc %',
                                      isDense: true,
                                      hintText: 'e.g. 5',
                                    ),
                                    validator: (v) {
                                      if (v == null || v.trim().isEmpty) return null;
                                      final n = double.tryParse(v.trim());
                                      if (n == null || n < 0 || n > 100) {
                                        return '0-100%';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: const Text('Cancel'),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                                  ),
                                  onPressed: _submit,
                                  icon: const Icon(Icons.save, size: 18),
                                  label: Text(
                                    isEdit ? 'Update Party' : 'Save Party',
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            TextFormField(
                              controller: _nameController,
                              autofocus: true,
                              textInputAction: TextInputAction.next,
                              onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                              inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
                              textCapitalization: casingStyle == TextCasingStyle.uppercase
                                  ? TextCapitalization.characters
                                  : (casingStyle == TextCasingStyle.titleCase
                                      ? TextCapitalization.words
                                      : TextCapitalization.none),
                              decoration: InputDecoration(
                                labelText: 'Party / Business Name *',
                                prefixIcon: const Icon(Icons.business, size: 20),
                                hintText: casingStyle.apply('Manav Fab'),
                              ),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Party name is required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                              decoration: const InputDecoration(
                                labelText: 'Contact Phone Number',
                                prefixIcon: Icon(Icons.phone, size: 20),
                                hintText: 'e.g. 98250 12345',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _addressController,
                              textInputAction: TextInputAction.next,
                              onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                              inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
                              textCapitalization: casingStyle == TextCasingStyle.uppercase
                                  ? TextCapitalization.characters
                                  : (casingStyle == TextCasingStyle.titleCase
                                      ? TextCapitalization.words
                                      : TextCapitalization.none),
                              decoration: InputDecoration(
                                labelText: 'Address / City',
                                prefixIcon: const Icon(Icons.location_on, size: 20),
                                hintText: casingStyle.apply('Ring Road, Surat'),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _gstController,
                              textInputAction: TextInputAction.next,
                              onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'GSTIN Number (Optional)',
                                prefixIcon: Icon(Icons.verified, size: 20),
                                hintText: 'e.g. 24AAAAA0000A1Z5',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _discountPercentController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submit(),
                              decoration: const InputDecoration(
                                labelText: 'Default Discount % (Optional)',
                                prefixIcon: Icon(Icons.percent, size: 20),
                                hintText: 'e.g. 2 or 5 (auto-applied in Challan)',
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return null;
                                final n = double.tryParse(v.trim());
                                if (n == null || n < 0 || n > 100) {
                                  return 'Enter % between 0 and 100';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: _submit,
                                child: Text(
                                  isEdit ? 'Update Party' : 'Save Party',
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}

