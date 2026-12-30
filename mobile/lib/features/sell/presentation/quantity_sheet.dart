import 'package:decimal/decimal.dart';

import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../products/domain/product.dart';
import '../data/cart.dart';

Future<CartLine?> showQuantitySheet(BuildContext context, Product product) =>
    showModalBottomSheet<CartLine>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _QuantitySheet(product),
    );

class _QuantitySheet extends ConsumerStatefulWidget {
  const _QuantitySheet(this.product);

  final Product product;

  @override
  ConsumerState<_QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends ConsumerState<_QuantitySheet> {
  late ProductUnit _unit = widget.product.base;

  /// Cara mengisi terakhir diingat per barang.
  late bool _byMoney =
      ref.read(sellHabitsProvider).byMoney[widget.product.id] ??
      widget.product.isWeighed;
  late int _price = _unit.price;
  String _input = '';

  int get _nominal => int.tryParse(_input) ?? 0;

  Decimal get _qty => _byMoney
      ? qtyFromNominal(_nominal, _price)
      : parseQty(_input) ?? Decimal.zero;

  Future<void> _changePrice() async {
    final price = await showFormSheet<int>(
      context,
      title: S.priceThisTime,
      child: PriceForm(initial: _price),
    );
    if (price != null) setState(() => _price = price);
  }

  void _press(String key) => setState(() {
    if (key == S.keyDelete) {
      if (_input.isNotEmpty) _input = _input.substring(0, _input.length - 1);
      return;
    }
    if (key == ',' && _input.contains(',')) return;
    final decimals = _input.contains(',') ? _input.split(',').last.length : 0;
    if (_input.length >= 9 || decimals >= 3) return;
    if (_input.isEmpty && key.startsWith('0')) {
      if (!_byMoney) _input = '0';
      return;
    }
    _input = _input.isEmpty && key == ',' ? '0,' : _input + key;
  });

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final line = CartLine(
      product: product,
      unit: _unit,
      qty: _qty,
      nominal: _byMoney ? _nominal : null,
      price: _price,
    );
    final quick = _byMoney
        ? {
            for (final value in [2000, 5000, 10000, 20000])
              formatNumber(value): '$value',
          }
        : product.isWeighed && _unit == product.base
        ? const {'1 ons': '0,1', '¼': '0,25', '½': '0,5', '1 kg': '1'}
        : const {'1': '1', '2': '2', '5': '5', '10': '10'};
    final tooSmall = _byMoney && _nominal > 0 && _qty == Decimal.zero;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        AppSpace.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(product.name, style: context.text.titleLarge),
          Muted(S.stockIs(stockText(product))),
          const SizedBox(height: AppSpace.md),
          if (product.activeUnits.length > 1) ...[
            ChoiceChips(
              options: [for (final unit in product.activeUnits) unit.name],
              selected: _unit.name,
              onSelected: (name) => setState(() {
                _unit = product.activeUnits.firstWhere((u) => u.name == name);
                _price = _unit.price;
              }),
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              const ButtonSegment(
                value: true,
                label: Text(S.byMoney, textAlign: TextAlign.center),
              ),
              ButtonSegment(
                value: false,
                label: Text(product.isWeighed ? S.byWeight : S.byCount),
              ),
            ],
            selected: {_byMoney},
            onSelectionChanged: (value) => setState(() {
              _byMoney = value.first;
              _input = '';
            }),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            _byMoney
                ? formatRupiah(_nominal)
                : '${_input.isEmpty ? '0' : _input} ${_unit.name}',
            textAlign: TextAlign.center,
            style: context.text.displaySmall,
          ),
          Muted(
            tooSmall
                ? S.nominalTooSmall
                : _byMoney
                ? '= ${formatQty(_qty)} ${_unit.name}'
                : '= ${formatRupiah(line.subtotal)}',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpace.sm,
            children: [
              for (final MapEntry(:key, :value) in quick.entries)
                ActionChip(
                  label: Text(key),
                  onPressed: () => setState(() => _input = value),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          _Keypad(extraKey: _byMoney ? '000' : ',', onPressed: _press),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Muted(S.priceIs('${formatRupiah(_price)}/${_unit.name}')),
              if (ref.watch(accountProvider)?.canChangePrice ?? false)
                TextButton(onPressed: _changePrice, child: const Text(S.edit)),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          PrimaryButton(
            label: S.add,
            onPressed: _qty > Decimal.zero
                ? () {
                    ref
                        .read(sellHabitsProvider.notifier)
                        .usedMoney(product.id, _byMoney);
                    Navigator.pop(context, line);
                  }
                : null,
          ),
        ],
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.extraKey, required this.onPressed});

  final String extraKey;
  final ValueChanged<String> onPressed;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      [extraKey, '0', S.keyDelete],
    ];
    return Column(
      children: [
        for (final row in rows)
          Row(
            children: [
              for (final key in row)
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(AppSize.minTouch),
                      foregroundColor: context.colors.onSurface,
                    ),
                    onPressed: () => onPressed(key),
                    child: key == S.keyDelete
                        ? const Icon(
                            Icons.backspace_outlined,
                            semanticLabel: S.keyDelete,
                          )
                        : Text(key, style: context.text.titleLarge),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
