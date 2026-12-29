import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../home/data/home_provider.dart';
import '../data/customers_provider.dart';
import '../domain/customer.dart';

class CustomerScreen extends ConsumerWidget {
  const CustomerScreen({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customer = ref.watch(customerProvider(id));
    if (customer == null) {
      return const AppPage(
        title: '',
        children: [EmptyState(S.noCustomerFound)],
      );
    }
    final warung = ref.watch(warungNameProvider);
    final about = [?customer.note, ?customer.phone].join(' · ');
    return AppPage(
      isSample: true,
      title: customer.name,
      actions: [
        if (ref.watch(isOwnerProvider))
          PopupMenuButton<void>(
            itemBuilder: (_) => [
              for (final action in S.customerActions)
                PopupMenuItem(
                  onTap: () => showSaved(context, action),
                  child: Text(action),
                ),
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
            onPressed: () => _remind(context, customer, warung),
            icon: const Icon(Icons.chat_outlined),
            label: const Text(S.remindWhatsapp),
          ),
        ],
        const SectionTitle(S.debtBook),
        AppCard.rows(
          rows: [
            for (final line in customer.lines)
              Padding(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ValueRow(
                      label: line.title,
                      value:
                          '${line.amount > 0 ? '+' : ''}${formatNumber(line.amount)}',
                      isStrong: true,
                      color: line.amount < 0 ? context.colors.primary : null,
                    ),
                    Muted(
                      S.lineInfo(
                        formatWhen(line.at),
                        formatNumber(line.balanceAfter),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  void _remind(BuildContext context, Customer customer, String warung) =>
      showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text(S.remindWhatsapp),
          content: Text(
            S.reminder(customer.name, warung, formatRupiah(customer.balance)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text(S.close),
            ),
          ],
        ),
      );
}
