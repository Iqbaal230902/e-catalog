import '../../../shared/ui.dart';
import '../../debts/presentation/pay_debt_screen.dart';
import '../../history/domain/record.dart';
import '../../history/presentation/record_widgets.dart';
import '../../products/data/products_provider.dart';
import '../../purchase/presentation/purchase_screen.dart';
import '../../sell/data/cart.dart';
import '../../waste/presentation/waste_screen.dart';

class OutboxScreen extends ConsumerWidget {
  const OutboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(outboxProvider).value ?? const <OutboxEntry>[];
    final failed = ref.watch(failedProvider);
    final waiting = [
      for (final entry in entries)
        if (entry.status != OutboxStatus.failed) entry,
    ];
    final sync = ref.watch(syncProvider);
    return AppPage(
      title: S.outboxTitle,
      isRefreshing: sync.isRunning,
      bottom: waiting.isEmpty
          ? null
          : PrimaryButton(
              label: S.sendNow,
              isBusy: sync.isRunning,
              onPressed: ref.read(syncProvider.notifier).run,
            ),
      children: [
        if (sync.error?.isOffline ?? false)
          const Notice(text: S.offlineBar, icon: Icons.cloud_off_outlined),
        if (entries.isEmpty) const EmptyState(S.outboxEmpty),
        if (failed.isNotEmpty) ...[
          const SectionTitle(S.needsCheck),
          for (final entry in failed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.md),
              child: _FailedCard(entry),
            ),
        ],
        if (waiting.isNotEmpty) ...[
          const SectionTitle(S.waitingSignal),
          AppCard.rows(rows: [for (final entry in waiting) _WaitingRow(entry)]),
        ],
      ],
    );
  }
}

/// Isi catatan dalam satu baris, misalnya "Telur · 2 pcs".
String _describe(OutboxEntry entry) => switch (entry.kind) {
  OutboxKind.customer => S.newCustomerNamed(entry.customerName ?? ''),
  OutboxKind.payment => '${S.recordDebtPayment} · ${entry.customerName}',
  _ => [
    for (final item in entry.items)
      '${item.name} · ${formatQty(item.qty)} ${item.unit}',
  ].join('\n'),
};

Future<void> _discard(
  BuildContext context,
  WidgetRef ref,
  OutboxEntry entry,
) async {
  final sure = await confirm(
    context,
    title: S.discardRecordTitle,
    message: S.discardRecordMessage,
    action: S.delete,
  );
  if (!sure) return;
  await ref.read(recordServiceProvider).discard(entry.id);
  if (context.mounted) showMessage(context, S.deleted);
}

class _WaitingRow extends ConsumerWidget {
  const _WaitingRow(this.entry);

  final OutboxEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (entry.status == OutboxStatus.cancelling ||
        entry.kind == OutboxKind.customer) {
      return ListTile(
        leading: Icon(Icons.schedule, color: context.colors.primary),
        title: Text(_describe(entry)),
        subtitle: entry.status == OutboxStatus.cancelling
            ? const Muted(S.cancelling)
            : null,
      );
    }
    return Row(
      children: [
        Expanded(child: RecordTile(record: Record.fromEntry(entry))),
        IconButton(
          tooltip: S.delete,
          onPressed: () => _discard(context, ref, entry),
          icon: const Icon(Icons.delete_outline),
        ),
      ],
    );
  }
}

class _FailedCard extends ConsumerWidget {
  const _FailedCard(this.entry);

  final OutboxEntry entry;

  Future<void> _fix(BuildContext context, WidgetRef ref) async {
    switch (entry.kind) {
      case OutboxKind.sale:
        if (ref.read(cartProvider).isNotEmpty) {
          showMessage(context, S.cartInUse);
          return;
        }
        // Keranjang disimpan sebagai draf, jadi antreannya bisa langsung dilepas.
        await ref
            .read(cartProvider.notifier)
            .reopen(entry, ref.read(allProductsProvider));
        await ref.read(recordServiceProvider).discard(entry.id);
        if (context.mounted) await context.push(Routes.sell);
      case OutboxKind.purchase:
        await context.push(Routes.purchase, extra: PurchaseArgs(fixing: entry));
      case OutboxKind.waste:
        await context.push(Routes.waste, extra: WasteArgs(fixing: entry));
      case OutboxKind.payment:
        await context.push(
          Routes.payDebt(entry.customerId!),
          extra: PayDebtArgs(fixing: entry),
        );
      case OutboxKind.customer:
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final error = ApiException(
      entry.errorCode ?? 'INTERNAL_ERROR',
      details: entry.errorDetails,
    );
    final reason = switch (error.code) {
      // Bukan pesan umum "segarkan daftar": pengguna tidak sedang di daftar.
      'NOT_FOUND' => S.recordTargetGone,
      'VALIDATION_ERROR' => error.fields.values.firstOrNull ?? S.checkInput,
      _ => errorText(error),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueRow(
            label: _describe(entry),
            value: entry.amount > 0 ? formatRupiah(entry.amount) : '',
            isStrong: true,
          ),
          Muted(formatWhen(entry.at)),
          const SizedBox(height: AppSpace.sm),
          StatusLabel(
            icon: Icons.error_outline,
            text: reason,
            tone: Tone.danger,
          ),
          const SizedBox(height: AppSpace.md),
          Wrap(
            spacing: AppSpace.sm,
            children: [
              if (entry.kind != OutboxKind.customer)
                FilledButton(
                  onPressed: () => _fix(context, ref),
                  child: const Text(S.fix),
                ),
              OutlinedButton(
                onPressed: () => _discard(context, ref, entry),
                child: const Text(S.delete),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
