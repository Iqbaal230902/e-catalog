import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/input_formatters.dart';
import '../../core/strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/theme_context.dart';

/// Kolom isian dengan label tetap di atasnya.
class LabeledField extends StatelessWidget {
  const LabeledField({
    required this.label,
    this.controller,
    this.initialValue,
    this.hint,
    this.suffix,
    this.isMoney = false,
    this.isQty = false,
    this.decimals = 3,
    this.isPin = false,
    this.keyboardType,
    this.onChanged,
    this.errorText,
    this.maxLength,
    this.trailing,
    super.key,
  }) : assert(controller == null || initialValue == null);

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hint;
  final String? suffix;
  final bool isMoney;
  final bool isQty;
  final int decimals;
  final bool isPin;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final int? maxLength;

  /// Tombol di dalam kolom, misalnya pemindai.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.text.bodySmall),
          const SizedBox(height: AppSpace.xs),
          Semantics(
            label: label,
            child: TextFormField(
              controller: controller,
              initialValue: initialValue,
              onChanged: onChanged,
              obscureText: isPin,
              maxLength: isPin ? 6 : maxLength,
              keyboardType:
                  keyboardType ??
                  (isMoney || isPin
                      ? TextInputType.number
                      : isQty
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : TextInputType.text),
              inputFormatters: [
                if (isMoney) const RupiahInputFormatter(),
                if (isQty) decimalInputFormatter(decimals),
                if (isPin) FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: InputDecoration(
                hintText: hint,
                errorText: errorText,
                errorMaxLines: 3,
                counterText: '',
                prefixText: isMoney ? S.moneyPrefix : null,
                suffixText: suffix,
                suffixIcon: trailing,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  const SearchField({
    required this.hint,
    required this.onChanged,
    this.onScan,
    super.key,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
        ),
        if (onScan != null) ...[
          const SizedBox(width: AppSpace.sm),
          IconButton.outlined(
            tooltip: S.scanBarcode,
            onPressed: onScan,
            style: IconButton.styleFrom(
              minimumSize: const Size.square(AppSize.minTouch),
            ),
            icon: const Icon(Icons.qr_code_scanner),
          ),
        ],
      ],
    );
  }
}

/// Baris chip yang bisa digeser, satu terpilih.
class ChoiceChips extends StatelessWidget {
  const ChoiceChips({
    required this.options,
    required this.selected,
    required this.onSelected,
    this.wrap = false,
    super.key,
  });

  final List<String> options;
  final String? selected;
  final ValueChanged<String> onSelected;

  /// `true` untuk form, supaya semua pilihan langsung terlihat.
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final option in options)
        ChoiceChip(
          label: Text(option),
          selected: option == selected,
          onSelected: (_) => onSelected(option),
        ),
    ];
    if (wrap) {
      return Wrap(
        spacing: AppSpace.sm,
        runSpacing: AppSpace.xs,
        children: chips,
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(spacing: AppSpace.sm, children: chips),
    );
  }
}

/// Tombol − dan + dengan nilai di tengah.
class QtyStepper extends StatelessWidget {
  const QtyStepper({
    required this.value,
    required this.onMinus,
    required this.onPlus,
    super.key,
  });

  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: S.decrease,
          onPressed: onMinus,
          icon: const Icon(Icons.remove),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 64),
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: context.text.titleMedium,
          ),
        ),
        IconButton.outlined(
          tooltip: S.increase,
          onPressed: onPlus,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
