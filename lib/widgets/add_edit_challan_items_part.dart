part of 'add_edit_challan_dialog.dart';

extension _AddEditChallanItemsExt on _AddEditChallanDialogState {
  Widget _buildUnifiedItemsSection({
    required BuildContext context,
    required bool isDark,
    required TextCasingStyle casingStyle,
    required bool useCompact,
    required Widget designNoField,
    required Widget descriptionField,
    required Widget sizeField,
    required Widget qtyField,
    required Widget rateField,
  }) {
    const pad = EdgeInsets.symmetric(horizontal: 9, vertical: 10);
    const lbl = TextStyle(fontSize: 12);
    const flt = TextStyle(fontSize: 11);
    final totalCount = 1 + _extraItems.length;

    final primaryAmountField = TextFormField(
      validator: (_) => null,
      controller: _primaryItemAmountController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      style: TextStyle(fontSize: useCompact ? 12.5 : 13, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: useCompact ? 'Amount ₹' : 'Item Amount (₹)',
        isDense: true,
        labelStyle: useCompact ? lbl : null,
        floatingLabelStyle: useCompact ? flt : null,
        contentPadding: useCompact ? pad : null,
        hintText: '0',
      ),
      onChanged: (v) {
        if (_extraItems.isEmpty) {
          if (_challanAmountController.text != v) {
            _challanAmountController.text = v;
          }
          _onChallanAmountChanged(v);
        } else {
          _recalculateMultiItemTotal();
        }
      },
    );

    Widget buildItem1Row() {
      final indexBadge = Container(
        width: 28,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '#1',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      );
      final deleteBtn = SizedBox(
        width: 34,
        child: IconButton(
          tooltip: _extraItems.isEmpty ? 'Clear Item #1' : 'Remove Item #1',
          padding: EdgeInsets.zero,
          icon: Icon(
            _extraItems.isEmpty
                ? Icons.backspace_outlined
                : Icons.delete_outline_rounded,
            size: 18,
            color: _extraItems.isEmpty
                ? AppColors.mutedBodyText(context, alpha: 0.7)
                : Theme.of(context).colorScheme.error,
          ),
          onPressed: _removePrimaryItem,
        ),
      );

      if (useCompact) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            indexBadge,
            const SizedBox(width: 8),
            Expanded(flex: 11, child: designNoField),
            const SizedBox(width: 8),
            Expanded(flex: 17, child: descriptionField),
            const SizedBox(width: 8),
            Expanded(flex: 13, child: sizeField),
            const SizedBox(width: 8),
            Expanded(flex: 7, child: qtyField),
            const SizedBox(width: 8),
            Expanded(flex: 10, child: rateField),
            const SizedBox(width: 8),
            Expanded(flex: 11, child: primaryAmountField),
            const SizedBox(width: 4),
            deleteBtn,
          ],
        );
      }

      return Column(
        children: [
          Row(
            children: [
              indexBadge,
              const SizedBox(width: 8),
              Expanded(flex: 2, child: designNoField),
              const SizedBox(width: 8),
              Expanded(flex: 3, child: descriptionField),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: sizeField),
              deleteBtn,
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: qtyField),
              const SizedBox(width: 8),
              Expanded(child: rateField),
              const SizedBox(width: 8),
              Expanded(child: primaryAmountField),
            ],
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _extraItems.isNotEmpty
              ? AppColors.primary.withValues(alpha: 0.35)
              : AppColors.dividerLine(context, alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2_outlined, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'PRODUCTS / ITEMS ($totalCount ${totalCount == 1 ? 'Item' : 'Items'} • Auto-synced to Challan ₹)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.3,
                    color: AppColors.primary,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _addExtraItem,
                icon: const Icon(Icons.add_rounded, size: 15),
                label: Text(
                  'Add Item (${AppShortcuts.primaryModifierLabel}+I)',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary.withValues(alpha: 0.45)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          buildItem1Row(),
          for (int i = 0; i < _extraItems.length; i++) ...[
            const SizedBox(height: 8),
            _buildExtraItemRow(
              index: i,
              item: _extraItems[i],
              isDark: isDark,
              casingStyle: casingStyle,
              useCompact: useCompact,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExtraItemRow({
    required int index,
    required ExtraLineItemControllers item,
    required bool isDark,
    required TextCasingStyle casingStyle,
    required bool useCompact,
  }) {
    const pad = EdgeInsets.symmetric(horizontal: 9, vertical: 10);
    const lbl = TextStyle(fontSize: 12);
    const flt = TextStyle(fontSize: 11);

    final indexBadge = Container(
      width: 28,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '#${index + 2}',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
    );

    final designField = FocusTraversalOrder(
      order: NumericFocusOrder(7.01 + index * 0.05),
      child: TextFormField(
        validator: (_) => null,
        controller: item.designNoController,
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        style: TextStyle(fontSize: useCompact ? 12.5 : 13),
        inputFormatters: const [
          DynamicCaseTextInputFormatter(TextCasingStyle.uppercase),
        ],
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: useCompact ? 'Design' : 'Design No.',
          isDense: true,
          labelStyle: useCompact ? lbl : null,
          floatingLabelStyle: useCompact ? flt : null,
          contentPadding: useCompact ? pad : null,
          hintText: 'D-101',
        ),
      ),
    );

    final descField = FocusTraversalOrder(
      order: NumericFocusOrder(7.02 + index * 0.05),
      child: TextFormField(
        validator: (_) => null,
        controller: item.descriptionController,
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        style: const TextStyle(fontSize: 12.5),
        inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
        decoration: const InputDecoration(
          labelText: 'Description',
          isDense: true,
          labelStyle: lbl,
          floatingLabelStyle: flt,
          contentPadding: pad,
          hintText: 'TOP',
        ),
      ),
    );

    final sizeField = FocusTraversalOrder(
      order: NumericFocusOrder(7.025 + index * 0.05),
      child: TextFormField(
        validator: (_) => null,
        controller: item.sizeController,
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        style: const TextStyle(fontSize: 12.5),
        inputFormatters: [DynamicCaseTextInputFormatter(casingStyle)],
        decoration: const InputDecoration(
          labelText: 'Size',
          isDense: true,
          labelStyle: lbl,
          floatingLabelStyle: flt,
          contentPadding: pad,
          hintText: '24 TO 36',
        ),
      ),
    );

    final qtyField = FocusTraversalOrder(
      order: NumericFocusOrder(7.03 + index * 0.05),
      child: TextFormField(
        validator: (_) => null,
        controller: item.qtyController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        style: const TextStyle(fontSize: 12.5),
        decoration: const InputDecoration(
          labelText: 'Qty',
          isDense: true,
          labelStyle: lbl,
          floatingLabelStyle: flt,
          contentPadding: pad,
        ),
        onChanged: (_) => _onExtraItemQtyOrRateChanged(item),
      ),
    );

    final rateField = FocusTraversalOrder(
      order: NumericFocusOrder(7.04 + index * 0.05),
      child: TextFormField(
        validator: (_) => null,
        controller: item.rateController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        style: const TextStyle(fontSize: 12.5),
        decoration: const InputDecoration(
          labelText: 'Rate ₹',
          isDense: true,
          labelStyle: lbl,
          floatingLabelStyle: flt,
          contentPadding: pad,
        ),
        onChanged: (_) => _onExtraItemQtyOrRateChanged(item),
      ),
    );

    final amtField = FocusTraversalOrder(
      order: NumericFocusOrder(7.05 + index * 0.05),
      child: TextFormField(
        validator: (_) => null,
        controller: item.amountController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        style: TextStyle(fontSize: useCompact ? 12.5 : 13, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          labelText: useCompact ? 'Amount ₹' : 'Item Amount (₹)',
          isDense: true,
          labelStyle: useCompact ? lbl : null,
          floatingLabelStyle: useCompact ? flt : null,
          contentPadding: useCompact ? pad : null,
          hintText: '0',
        ),
        onChanged: (_) => _recalculateMultiItemTotal(),
      ),
    );

    final removeBtn = SizedBox(
      width: 34,
      child: IconButton(
        tooltip: 'Remove Item #${index + 2}',
        padding: EdgeInsets.zero,
        icon: Icon(
          Icons.delete_outline_rounded,
          size: 18,
          color: Theme.of(context).colorScheme.error,
        ),
        onPressed: () => _removeExtraItem(index),
      ),
    );

    if (useCompact) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          indexBadge,
          const SizedBox(width: 8),
          Expanded(flex: 11, child: designField),
          const SizedBox(width: 8),
          Expanded(flex: 17, child: descField),
          const SizedBox(width: 8),
          Expanded(flex: 13, child: sizeField),
          const SizedBox(width: 8),
          Expanded(flex: 7, child: qtyField),
          const SizedBox(width: 8),
          Expanded(flex: 10, child: rateField),
          const SizedBox(width: 8),
          Expanded(flex: 11, child: amtField),
          const SizedBox(width: 4),
          removeBtn,
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            indexBadge,
            const SizedBox(width: 8),
            Expanded(flex: 2, child: designField),
            const SizedBox(width: 8),
            Expanded(flex: 3, child: descField),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: sizeField),
            removeBtn,
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: qtyField),
            const SizedBox(width: 8),
            Expanded(child: rateField),
            const SizedBox(width: 8),
            Expanded(child: amtField),
          ],
        ),
      ],
    );
  }
}
