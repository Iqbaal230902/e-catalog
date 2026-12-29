import 'package:decimal/decimal.dart';

import '../../../shared/ui.dart';
import '../data/products_repository.dart';
import '../domain/product_input.dart';

/// Lembar satu satuan lain. `onSubmit` melempar [ApiException] jika ditolak server.
Future<void> showUnitSheet(
  BuildContext context, {
  required String baseUnit,
  required Future<void> Function(UnitDraft unit) onSubmit,
  UnitDraft? initial,
  Set<String> takenNames = const {},
  Future<void> Function()? onRemove,
}) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _UnitSheet(
    baseUnit: baseUnit,
    onSubmit: onSubmit,
    initial: initial,
    takenNames: takenNames,
    onRemove: onRemove,
  ),
);

class _UnitSheet extends StatefulWidget {
  const _UnitSheet({
    required this.baseUnit,
    required this.onSubmit,
    required this.initial,
    required this.takenNames,
    required this.onRemove,
  });

  final String baseUnit;
  final Future<void> Function(UnitDraft unit) onSubmit;
  final UnitDraft? initial;

  /// Huruf kecil semua.
  final Set<String> takenNames;
  final Future<void> Function()? onRemove;

  @override
  State<_UnitSheet> createState() => _UnitSheetState();
}

class _UnitSheetState extends State<_UnitSheet> {
  static const _quickForKg = {'ons': '0,1', '¼ kg': '0,25', '½ kg': '0,5'};

  late final _name = TextEditingController(text: widget.initial?.name);
  late final _factor = TextEditingController(
    text: widget.initial == null ? null : editableQty(widget.initial!.factor),
  );
  late int? _price = widget.initial?.price;
  late String _barcode = widget.initial?.barcode ?? '';
  bool _isBusy = false;
  Map<String, String> _errors = const {};
  ApiException? _failure;

  @override
  void dispose() {
    _name.dispose();
    _factor.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final factor = parseQty(_factor.text);
    final barcode = _barcode.trim();
    final errors = {
      if (name.isEmpty)
        'name': S.errUnitName
      else if (widget.takenNames.contains(name.toLowerCase()))
        'name': S.errUnitTaken,
      if (factor == null || factor <= Decimal.zero) 'factor': S.errFactor,
      if (_price == null) 'sellPrice': S.errPrice,
      if (!isBarcodeOrEmpty(barcode)) 'barcode': S.errBarcode,
    };
    setState(() {
      _errors = errors;
      _failure = null;
    });
    if (errors.isNotEmpty) return;
    await _run(
      () => widget.onSubmit(
        UnitDraft(
          name: name,
          factor: factor!,
          price: _price!,
          barcode: barcode.isEmpty ? null : barcode,
        ),
      ),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _isBusy = true);
    try {
      await action();
      if (mounted) Navigator.pop(context);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errors = switch (error.code) {
          'DUPLICATE_NAME' => {'name': S.errUnitTaken},
          'DUPLICATE_BARCODE' => {'barcode': errorText(error)},
          _ => error.fields,
        };
        _failure = _errors.isEmpty ? error : null;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    final onRemove = widget.onRemove;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        AppSpace.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.initial == null ? S.addUnit : S.editUnit,
            style: context.text.titleLarge,
          ),
          const SizedBox(height: AppSpace.lg),
          if (failure != null) ...[
            Notice(text: errorText(failure), tone: Tone.danger),
            const SizedBox(height: AppSpace.lg),
          ],
          if (widget.initial == null &&
              widget.baseUnit.toLowerCase() == 'kg') ...[
            Wrap(
              spacing: AppSpace.sm,
              children: [
                for (final MapEntry(key: name, value: factor)
                    in _quickForKg.entries)
                  if (!widget.takenNames.contains(name))
                    ActionChip(
                      label: Text(name),
                      onPressed: () {
                        _name.text = name;
                        _factor.text = factor;
                      },
                    ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
          ],
          LabeledField(
            label: S.unitName,
            controller: _name,
            maxLength: 20,
            errorText: _errors['name'],
          ),
          LabeledField(
            label: S.unitContains(widget.baseUnit),
            controller: _factor,
            isQty: true,
            decimals: 4,
            suffix: widget.baseUnit,
            errorText: _errors['factor'],
          ),
          LabeledField(
            label: S.sellPrice,
            isMoney: true,
            initialValue: _price == null ? null : formatNumber(_price!),
            errorText: _errors['sellPrice'],
            onChanged: (value) => _price = parseRupiah(value),
          ),
          LabeledField(
            label: S.barcodeOptional,
            maxLength: 32,
            initialValue: _barcode,
            errorText: _errors['barcode'],
            onChanged: (value) => _barcode = value,
          ),
          PrimaryButton(label: S.save, isBusy: _isBusy, onPressed: _submit),
          if (onRemove != null)
            TextButton(
              onPressed: _isBusy ? null : () => _run(onRemove),
              child: const Text(S.archiveUnit),
            ),
        ],
      ),
    );
  }
}
