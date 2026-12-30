import 'package:url_launcher/url_launcher.dart';

import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../history/domain/record.dart';
import '../data/customers_provider.dart';
import '../domain/customer.dart';
import 'customer_forms.dart';

class CustomerScreen extends ConsumerWidget {
  const CustomerScreen({required this.id, super.key});

  final String id;

  Future<void> _archive(
    BuildContext context,
    WidgetRef ref,
    Customer customer,
  ) async {
    if (!customer.isArchived) {
      final sure = await confirm(
        context,
        title: '${S.archive} ${customer.name}?',
        message: S.archiveCustomerMessage,
        action: S.archive,
      );
      if (!sure) return;
    }
    try {
      await ref.read(customersRepositoryProvider).update(id, {
        'archived': !customer.isArchived,
      });
      if (context.mounted) showMessage(context, S.saved);
    } on ApiException catch (error) {
      if (context.mounted) showMessage(context, errorText(error));
    }
  }

  Future<void> _remind(
    BuildContext context,
    WidgetRef ref,
    Customer customer,
  ) async {
    final phone = customer.phone;
    if (phone == null) {
      if (!ref.read(isOwnerProvider)) {
        showMessage(context, S.needsPhone);
        return;
      }
      await showCustomerForm(context, customer: customer);
      return;
    }
    final text = await showFormSheet<String>(
      context,
      title: S.remindWhatsapp,
      child: _ReminderForm(
        S.reminder(
          customer.name,
          ref.read(accountProvider)?.warungName ?? S.appName,
          formatRupiah(customer.balance),
        ),
      ),
    );
    if (text == null) return;
    final isOpened = await launchUrl(
      Uri.https('wa.me', '/${waNumber(phone)}', {'text': text}),
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);
    if (!isOpened && context.mounted) showMessage(context, S.whatsappFailed);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customer = ref.watch(customerProvider(id));
    if (customer == null) {
      return const AppPage(
        title: '',
        children: [EmptyState(S.noCustomerFound)],
      );
    }
    final book = ref.watch(debtBookProvider(id));
    final pending = [
      for (final entry in ref.watch(pendingProvider))
        if (entry.customerId == id && entry.debt != 0) entry,
    ];
    final about = [?customer.note, ?customer.phone].join(' · ');
    return AppPage(
      title: customer.name,
      isRefreshing: book.value?.isRefreshing ?? false,
      actions: [
        if (ref.watch(isOwnerProvider))
          PopupMenuButton<void>(
            itemBuilder: (_) => [
              for (final (label, action) in [
                (
                  S.editDataAndLimit,
                  () => showCustomerForm(context, customer: customer),
                ),
                (
                  S.addOldDebt,
                  () => showAdjustForm(context, customer, isWriteOff: false),
                ),
                if (customer.balance > 0)
                  (
                    S.writeOff,
                    () => showAdjustForm(context, customer, isWriteOff: true),
                  ),
                (
                  customer.isArchived ? S.restore : S.archive,
                  () => _archive(context, ref, customer),
                ),
              ])
                PopupMenuItem(onTap: action, child: Text(label)),
            ],
          ),
      ],
      children: [
        if (about.isNotEmpty) Muted(about),
        const SizedBox(height: AppSpace.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(customer.balance < 0 ? S.depositLabel : S.debtLeft),
              Text(
                formatRupiah(customer.balance.abs()),
                style: context.text.displaySmall,
              ),
              if (customer.overLimit)
                StatusLabel(
                  icon: Icons.priority_high,
                  text: S.pastLimit(formatRupiah(customer.limit!)),
                  tone: Tone.danger,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        PrimaryButton(
          label: S.pay,
          icon: Icons.payments_outlined,
          onPressed: () => context.push(Routes.payDebt(id)),
        ),
        if (customer.balance > 0) ...[
          const SizedBox(height: AppSpace.sm),
          OutlinedButton.icon(
            onPressed: () => _remind(context, ref, customer),
            icon: const Icon(Icons.chat_outlined),
            label: const Text(S.remindWhatsapp),
          ),
        ],
        const SectionTitle(S.debtBook),
        if (pending.isNotEmpty) ...[
          AppCard.rows(
            rows: [
              for (final entry in pending.reversed)
                _BookRow(
                  title: entry.kind == OutboxKind.payment ? S.pay : S.typeSale,
                  amount: entry.debt,
                  detail: '${formatWhen(entry.at)} · ${S.waitingSignal}',
                  onTap: () => context.push(Routes.outbox),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
        ],
        LoadedView(
          value: book,
          onRetry: () => ref.invalidate(debtBookProvider(id)),
          builder: (lines) => lines.isEmpty
              ? const EmptyState(S.noDebtLines)
              : AppCard.rows(
                  rows: [
                    for (final line in lines)
                      _BookRow(
                        title: S.debtLineTitle(
                          line.kind,
                          isReversal: line.isReversal,
                        ),
                        amount: line.amount,
                        detail: [
                          S.lineInfo(
                            formatWhen(line.at),
                            formatNumber(line.balanceAfter),
                          ),
                          line.by,
                          ?line.note,
                        ].join(' · '),
                        onTap: () => _open(context, customer, line),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  void _open(BuildContext context, Customer customer, DebtLine line) {
    if (line.kind == 'SALE') {
      context.push(Routes.record(line.sourceId));
      return;
    }
    context.push(
      Routes.record(line.sourceId),
      extra: Record(
        id: line.sourceId,
        type: RecordType.of(line.kind, isDebtRecord: true),
        at: line.at,
        by: line.by,
        byId: '',
        amount: line.amount.abs(),
        customer: customer.name,
        note: line.note,
        isVoided: line.isReversal,
        canVoid: line.canVoid,
      ),
    );
  }
}

class _BookRow extends StatelessWidget {
  const _BookRow({
    required this.title,
    required this.amount,
    required this.detail,
    required this.onTap,
  });

  final String title;
  final int amount;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueRow(
            label: title,
            value: '${amount > 0 ? '+' : ''}${formatNumber(amount)}',
            isStrong: true,
            color: amount < 0 ? context.colors.primary : null,
          ),
          Muted(detail),
        ],
      ),
    ),
  );
}

class _ReminderForm extends StatefulWidget {
  const _ReminderForm(this.initial);

  final String initial;

  @override
  State<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends State<_ReminderForm> {
  late String _text = widget.initial;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(
        initialValue: _text,
        minLines: 3,
        maxLines: 6,
        onChanged: (value) => _text = value,
      ),
      const SizedBox(height: AppSpace.lg),
      PrimaryButton(
        label: S.openWhatsapp,
        icon: Icons.chat_outlined,
        onPressed: () => Navigator.pop(context, _text),
      ),
    ],
  );
}
