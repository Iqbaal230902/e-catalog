import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../products/data/products_provider.dart';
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
  final _search = TextEditingController();
  String _query = '';
  bool _isBusy = false;

  CartNotifier get _cart => ref.read(cartProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Draf dimuat begitu daftar barang siap, sekali saja.
    ref.listenManual(
      allProductsProvider,
      fireImmediately: true,
      (_, products) => Future.microtask(() {
        if (mounted) _cart.restore(products);
      }),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _hasRoom() {
    if (ref.read(cartProvider).length < CartNotifier.maxLines) return true;
    showMessage(context, S.tooManyLines);
    return false;
  }

  Future<void> _openSheet(Product product) async {
    if (!_hasRoom()) return;
    final line = await showQuantitySheet(context, product);
    if (line != null) _cart.add(line);
  }

  void _addOne(Product product, [ProductUnit? unit]) {
    if (_hasRoom()) _cart.addOne(product, unit);
  }

  /// Pemindai dibuka lagi setelah setiap barang, sampai pengguna kembali.
  Future<void> _scan() async {
    while (mounted) {
      final code = await context.push<String>(Routes.scan);
      if (code == null || !mounted) return;
      final product = ref
          .read(productsProvider)
          .where((p) => p.hasBarcode(code))
          .firstOrNull;
      if (product == null) {
        showMessage(context, S.unknownBarcode);
        continue;
      }
      final unit = product.unitWithBarcode(code)!;
      _addOne(product, unit);
      showMessage(context, S.addedToCart(product.name, unit.name));
    }
  }

  Future<void> _save({DebtChoice? debt}) async {
    final lines = ref.read(cartProvider);
    final total = cartTotal(lines);
    final owed = total - (debt?.paid ?? total);
    var entry = _cart.toEntry(customer: debt?.customer, paid: debt?.paid);
    if (debt?.allowOverLimit ?? false) entry = entry.allowing('allowOverLimit');
    setState(() => _isBusy = true);
    final saved = await saveRecord(
      context,
      ref,
      entry,
      before: debt?.newCustomer,
      draftKey: CartNotifier.draftKey,
      message: owed > 0
          ? S.savedDebt(formatRupiah(owed), debt!.customer.name)
          : S.savedAmount(formatRupiah(total)),
      resolve: {'PRICE_CHANGE_NOT_ALLOWED': _useListPrices},
    );
    if (saved != null) {
      ref.read(sellHabitsProvider.notifier).sold(lines);
      await _cart.clear();
      _search.clear();
      _query = '';
    }
    if (mounted) setState(() => _isBusy = false);
  }

  Future<OutboxEntry?> _useListPrices(ApiException error) async {
    await ref.read(syncProvider.notifier).run();
    if (!mounted) return null;
    _cart.useListPrices(ref.read(allProductsProvider));
    showMessage(context, errorText(error));
    return null;
  }

  Future<void> _saveDebt() async {
    final choice = await showDebtSheet(
      context,
      cartTotal(ref.read(cartProvider)),
    );
    if (choice != null && mounted) await _save(debt: choice);
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final all = ref.watch(productsProvider);
    final sync = ref.watch(syncProvider);
    final counts = ref.watch(sellHabitsProvider).counts;
    int sold(Product p) => counts[p.id] ?? 0;
    final products =
        [
          for (final product in all)
            if (product.name.toLowerCase().contains(_query)) product,
        ]..sort((a, b) {
          final order = sold(b).compareTo(sold(a));
          return order != 0
              ? order
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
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
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SearchField(
                    controller: _search,
                    hint: S.searchProduct,
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                  ),
                  if (all.isNotEmpty && _query.isEmpty)
                    const SectionTitle(S.oftenSold)
                  else
                    const SizedBox(height: AppSpace.md),
                  if (products.isEmpty)
                    switch (sync) {
                      _ when all.isNotEmpty => const EmptyState(
                        S.noProductFound,
                      ),
                      SyncState(hasData: true) => EmptyState(
                        S.noProducts,
                        action: ref.watch(isOwnerProvider)
                            ? S.addFirstProduct
                            : null,
                        onAction: () => context.push(Routes.newProduct),
                      ),
                      SyncState(:final error?) => ErrorState(
                        error: error,
                        onRetry: ref.read(syncProvider.notifier).run,
                      ),
                      _ => const ListSkeleton(),
                    },
                ],
              ),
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
                mainAxisExtent: 78 + 104 * textScale,
              ),
              itemCount: products.length,
              itemBuilder: (context, i) => _SellTile(
                product: products[i],
                onTap: () => products[i].isWeighed
                    ? _openSheet(products[i])
                    : _addOne(products[i]),
                onLongPress: () => _openSheet(products[i]),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomPanel(
        child: _CartPanel(
          cart: cart,
          isBusy: _isBusy,
          onSave: _save,
          onSaveDebt: ref.watch(accountProvider)?.canGiveCredit ?? false
              ? _saveDebt
              : null,
        ),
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
              Center(child: ProductAvatar(product, size: 72)),
              const SizedBox(height: AppSpace.xs),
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
  const _CartPanel({
    required this.cart,
    required this.isBusy,
    required this.onSave,
    required this.onSaveDebt,
  });

  final List<CartLine> cart;
  final bool isBusy;
  final VoidCallback onSave;

  /// `null` jika penjaga tidak boleh memberi kasbon.
  final VoidCallback? onSaveDebt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canSave = cart.isNotEmpty && !isBusy;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (cart.isEmpty)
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
                  onRemove: isBusy
                      ? null
                      : () => ref.read(cartProvider.notifier).removeAt(index),
                );
              },
            ),
          ),
        const SizedBox(height: AppSpace.xs),
        Row(
          children: [
            Expanded(child: Text(S.total, style: context.text.titleMedium)),
            Text(formatRupiah(cartTotal(cart)), style: context.text.titleLarge),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        Row(
          spacing: AppSpace.md,
          children: [
            if (onSaveDebt != null)
              OutlinedButton(
                onPressed: canSave && cartTotal(cart) > 0 ? onSaveDebt : null,
                child: const Text(S.debtsTitle),
              ),
            Expanded(
              child: PrimaryButton(
                label: S.save,
                isBusy: isBusy,
                onPressed: canSave ? onSave : null,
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
  final VoidCallback? onRemove;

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
