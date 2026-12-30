import 'dart:async';

import 'package:decimal/decimal.dart';

import '../../../shared/ui.dart';
import '../../products/data/products_provider.dart';
import '../../products/domain/product.dart';
import '../data/opname_provider.dart';

class OpnameScreen extends ConsumerWidget {
  const OpnameScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opname = ref.watch(opnameProvider);
    if (opname.value case final draft?) return _CountPage(draft);
    return AppPage(
      title: S.opnameTitle,
      children: [
        AsyncView(
          value: opname,
          onRetry: () => ref
            ..invalidate(opnameHistoryProvider)
            ..invalidate(opnameProvider),
          builder: (_) => const _StartView(),
        ),
      ],
    );
  }
}

class _StartView extends ConsumerStatefulWidget {
  const _StartView();

  @override
  ConsumerState<_StartView> createState() => _StartViewState();
}

class _StartViewState extends ConsumerState<_StartView> {
  bool _isBusy = false;

  Future<void> _start() async {
    setState(() => _isBusy = true);
    try {
      await ref.read(opnameProvider.notifier).start();
    } on ApiException catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        error.code == 'OUTBOX_NOT_EMPTY'
            ? S.outboxBeforeOpname
            : errorText(error),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(opnameHistoryProvider).value ?? const <Opname>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(S.opnameIntro),
        const SizedBox(height: AppSpace.md),
        const Notice(text: S.opnameReminder),
        const SizedBox(height: AppSpace.lg),
        PrimaryButton(label: S.startOpname, isBusy: _isBusy, onPressed: _start),
        if (history.isNotEmpty) ...[
          const SectionTitle(S.opnameHistory),
          AppCard.rows(
            rows: [
              for (final opname in history)
                Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: ValueRow(
                    label:
                        '${formatWhen(opname.createdAt)}\n'
                        '${opname.status == 'CANCELLED' ? S.voided : S.itemsDiffer(opname.diffCount)}',
                    value: opname.status == 'CANCELLED'
                        ? ''
                        : formatRupiah(opname.diffValue),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _CountPage extends ConsumerStatefulWidget {
  const _CountPage(this.opname);

  final Opname opname;

  @override
  ConsumerState<_CountPage> createState() => _CountPageState();
}

class _CountPageState extends ConsumerState<_CountPage> {
  /// Kategori terpilih. `''` untuk barang tanpa kategori.
  String? _category;
  bool _isReviewing = false;
  bool _isBusy = false;

  /// Yang diketik tetapi belum sampai ke server, beserta waktu menghitungnya.
  final Map<String, (Decimal?, DateTime)> _unsent = {};
  Timer? _timer;
  bool _isSending = false;

  OpnameNotifier get _notifier => ref.read(opnameProvider.notifier);

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _type(Product product, String text) {
    setState(() => _unsent[product.id] = (parseQty(text), DateTime.now()));
    _sendAfter(const Duration(milliseconds: 700));
  }

  /// Menunggu pengguna selesai mengetik, atau jeda sebelum mencoba lagi.
  void _sendAfter(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, _send);
  }

  Future<void> _send() async {
    if (_isSending) return _sendAfter(const Duration(seconds: 1));
    _isSending = true;
    var failed = false;
    for (final MapEntry(key: id, :value) in [..._unsent.entries]) {
      final (qty, at) = value;
      try {
        await (qty == null
            ? _notifier.forget(id)
            : _notifier.count(id, qty, at));
        if (!mounted) return;
        // Bisa saja angkanya diketik ulang selama yang lama dikirim.
        if (_unsent[id] == value) setState(() => _unsent.remove(id));
      } on ApiException catch (error) {
        if (!mounted) return;
        failed = true;
        if (error.isOffline || error.code == 'RATE_LIMITED') break;
        if (_unsent[id] == value) setState(() => _unsent.remove(id));
        showMessage(context, errorText(error));
      }
    }
    _isSending = false;
    if (failed && _unsent.isNotEmpty) _sendAfter(const Duration(seconds: 5));
  }

  Future<void> _run(Future<void> Function() action, String message) async {
    setState(() => _isBusy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } on ApiException catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _complete(int count) async {
    final sure = await confirm(
      context,
      title: S.finishOpname,
      message: S.opnameConfirm(count),
      action: S.finish,
    );
    if (sure) await _run(_notifier.complete, S.opnameDone);
  }

  Future<void> _cancel() async {
    final sure = await confirm(
      context,
      title: S.cancelOpname,
      message: S.cancelOpnameMessage,
      action: S.cancelOpname,
    );
    if (sure) await _run(_notifier.cancel, S.voided);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.opname.items;
    final products = ref.watch(productsProvider);
    final differing = [
      for (final item in items.values)
        if (item.diff != Decimal.zero) item,
    ];
    int valueOf(OpnameItem item) {
      final cost = ref.read(productProvider(item.productId))?.avgCost;
      return (item.diff * (cost ?? Decimal.zero)).round().toBigInt().toInt();
    }

    final total = differing.fold(0, (sum, item) => sum + valueOf(item));
    final canFinish = items.isNotEmpty && _unsent.isEmpty;
    return PopScope(
      canPop: !_isReviewing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _isReviewing = false);
      },
      child: AppPage(
        title: _isReviewing ? S.reviewOpname : S.opnameTitle,
        actions: [
          PopupMenuButton<void>(
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: !_isBusy,
                onTap: _cancel,
                child: const Text(S.cancelOpname),
              ),
            ],
          ),
        ],
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_unsent.isNotEmpty) const Muted(S.sendingCounts),
            ValueRow(
              label: S.itemsDiffer(differing.length),
              value: formatRupiah(total),
              color: total < 0 ? context.colors.error : null,
            ),
            const SizedBox(height: AppSpace.sm),
            PrimaryButton(
              label: _isReviewing ? S.finish : S.review,
              isBusy: _isBusy,
              onPressed: !canFinish
                  ? null
                  : _isReviewing
                  ? () => _complete(differing.length)
                  : () => setState(() => _isReviewing = true),
            ),
          ],
        ),
        children: _isReviewing
            ? [
                if (differing.isEmpty) const EmptyState(S.nothingDiffers),
                for (final item in differing) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ValueRow(
                          label: item.name,
                          value: formatRupiah(valueOf(item)),
                          isStrong: true,
                        ),
                        _DiffLabel(item),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                ],
              ]
            : _countFields(products, items),
      ),
    );
  }

  List<Widget> _countFields(
    List<Product> products,
    Map<String, OpnameItem> items,
  ) {
    final categories = {
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        if (products.any((p) => p.categoryId == c.id)) c.id: c.name,
      if (products.any((p) => p.categoryId == null)) '': S.noCategory,
    };
    final chosen = categories.containsKey(_category)
        ? _category
        : categories.keys.firstOrNull;
    return [
      ChoiceChips(
        options: categories.values.toList(),
        selected: categories[chosen],
        onSelected: (name) => setState(
          () => _category = categories.entries
              .firstWhere((entry) => entry.value == name)
              .key,
        ),
      ),
      const SizedBox(height: AppSpace.md),
      for (final product in products)
        if ((product.categoryId ?? '') == chosen)
          Padding(
            key: ValueKey(product.id),
            padding: const EdgeInsets.only(bottom: AppSpace.md),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name, style: context.text.titleMedium),
                  const SizedBox(height: AppSpace.sm),
                  LabeledField(
                    label: S.countedQty,
                    isQty: true,
                    suffix: product.base.name,
                    initialValue: switch (items[product.id]) {
                      final item? => editableQty(item.counted),
                      null => null,
                    },
                    onChanged: (value) => _type(product, value),
                  ),
                  // Stok tercatat disembunyikan sampai diisi, supaya
                  // hitungannya jujur.
                  if (_unsent.containsKey(product.id))
                    const Muted(S.sendingCounts)
                  else if (items[product.id] case final item?)
                    _DiffLabel(item)
                  else
                    const Muted(S.countFirst),
                ],
              ),
            ),
          ),
    ];
  }
}

class _DiffLabel extends StatelessWidget {
  const _DiffLabel(this.item);

  final OpnameItem item;

  @override
  Widget build(BuildContext context) {
    final diff = item.diff;
    if (diff == Decimal.zero) {
      return StatusLabel(
        icon: Icons.check,
        text: S.countMatches(formatQty(item.system)),
        tone: Tone.good,
      );
    }
    return StatusLabel(
      icon: diff < Decimal.zero ? Icons.remove : Icons.add,
      text: S.countDiffers(
        formatQty(item.system),
        diff < Decimal.zero,
        '${formatQty(diff.abs())} ${item.unit}',
      ),
      tone: Tone.warning,
    );
  }
}
