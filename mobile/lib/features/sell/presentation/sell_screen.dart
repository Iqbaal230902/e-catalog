import '../../../shared/ui.dart';
import '../../../core/dummy/sample_providers.dart';
import '../../products/domain/product.dart';
import '../data/cart.dart';
import 'debt_sheet.dart';
import 'quantity_sheet.dart';

class SellScreen extends ConsumerStatefulWidget {
  const SellScreen({super.key});

  @override
  ConsumerState<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends ConsumerState<SellScreen> {
  String _query = '';

  Future<void> _openSheet(Product product) async {
    final line = await showQuantitySheet(context, product);
    if (line != null) ref.read(cartProvider.notifier).add(line);
  }

  Future<void> _scan() async {
    final code = await context.push<String>(Routes.scan);
    if (code == null || !mounted) return;
    final product = ref
        .read(sampleProductsProvider)
        .where((p) => p.hasBarcode(code))
        .firstOrNull;
    if (product == null) {
      showMessage(context, S.unknownBarcode);
    } else {
      ref.read(cartProvider.notifier).addOne(product);
    }
  }

  void _save(String message) {
    ref.read(cartProvider.notifier).clear();
    showSaved(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final query = _query.toLowerCase().trim();
    final products = ref
        .watch(sampleProductsProvider)
        .where((p) => p.name.toLowerCase().contains(query))
        .toList();
    // Android 14+ membesarkan angka besar lebih sedikit daripada teks 14 sp,
    // jadi ukuran kartu dihitung dari skala teksnya, bukan dari tinggi kartu.
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Scaffold(
      appBar: AppBar(
        title: const Text(S.recordSell),
        actions: [
          IconButton(
            tooltip: S.scanBarcode,
            onPressed: _scan,
            icon: const Icon(Icons.qr_code_scanner),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
            sliver: SliverList.list(
              children: [
                const SampleNotice(),
                SearchField(
                  hint: S.searchProduct,
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SectionTitle(S.oftenSold),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.screen,
              0,
              AppSpace.screen,
              AppSpace.lg,
            ),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 130 * textScale,
                mainAxisSpacing: AppSpace.sm,
                crossAxisSpacing: AppSpace.sm,
                mainAxisExtent: 108 * textScale,
              ),
              itemCount: products.length,
              itemBuilder: (context, i) => _SellTile(
                product: products[i],
                onTap: () => products[i].isWeighed
                    ? _openSheet(products[i])
                    : ref.read(cartProvider.notifier).addOne(products[i]),
                onLongPress: () => _openSheet(products[i]),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomPanel(
        child: _CartPanel(cart: cart, onSaved: _save),
      ),
    );
  }
}

class _SellTile extends StatelessWidget {
  const _SellTile({
    required this.product,
    required this.onTap,
    required this.onLongPress,
  });

  final Product product;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final isOut = product.status == StockStatus.out;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${formatShort(product.base.price)}/${product.base.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                isOut ? S.stockOut : stockText(product),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodySmall?.copyWith(
                  color: isOut
                      ? context.colors.error
                      : context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CartPanel extends ConsumerWidget {
  const _CartPanel({required this.cart, required this.onSaved});

  final List<CartLine> cart;
  final ValueChanged<String> onSaved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = cartTotal(cart);
    final isEmpty = cart.isEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isEmpty)
          const Muted(S.cartEmpty)
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 144),
            child: ListView.builder(
              shrinkWrap: true,
              reverse: true,
              itemCount: cart.length,
              itemBuilder: (context, i) {
                final index = cart.length - 1 - i;
                return _CartRow(
                  line: cart[index],
                  onRemove: () =>
                      ref.read(cartProvider.notifier).removeAt(index),
                );
              },
            ),
          ),
        const SizedBox(height: AppSpace.xs),
        Row(
          children: [
            Expanded(child: Text(S.total, style: context.text.titleMedium)),
            Text(formatRupiah(total), style: context.text.titleLarge),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        Row(
          spacing: AppSpace.md,
          children: [
            OutlinedButton(
              onPressed: isEmpty
                  ? null
                  : () async {
                      final message = await showDebtSheet(context, total);
                      if (message != null) onSaved(message);
                    },
              child: const Text(S.debtsTitle),
            ),
            Expanded(
              child: FilledButton(
                onPressed: isEmpty
                    ? null
                    : () => onSaved(S.savedAmount(formatRupiah(total))),
                child: const Text(S.save),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.line, required this.onRemove});

  final CartLine line;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            '${line.product.name} · ${formatQty(line.qty)} ${line.unit.name}',
            style: context.text.bodySmall,
          ),
        ),
        Text(formatNumber(line.subtotal), style: context.text.titleMedium),
        IconButton(
          tooltip: S.removeItem(line.product.name),
          onPressed: onRemove,
          icon: const Icon(Icons.close, size: 20),
        ),
      ],
    );
  }
}
