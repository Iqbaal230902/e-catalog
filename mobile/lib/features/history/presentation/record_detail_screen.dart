import '../../../shared/ui.dart';
import '../data/records_provider.dart';
import '../domain/record.dart';
import 'record_widgets.dart';

class RecordDetailScreen extends ConsumerWidget {
  const RecordDetailScreen({required this.id, this.known, super.key});

  final String id;

  /// Yang sudah tampil di daftar. Catatan kasbon tidak punya halaman API sendiri.
  final Record? known;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (known case final record? when record.type.isDebtRecord) {
      return _RecordPage(record: record, isComplete: true);
    }
    final value = ref.watch(transactionProvider(id));
    final record = value.value?.data;
    if (record != null) {
      return _RecordPage(record: record, isComplete: true);
    }
    if (known case final record? when !value.hasError) {
      return _RecordPage(record: record, isComplete: false);
    }
    return AppPage(
      title: known?.type.label ?? '',
      children: [
        LoadedView(
          value: value,
          onRetry: () => ref.invalidate(transactionProvider(id)),
          builder: (_) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _RecordPage extends ConsumerStatefulWidget {
  const _RecordPage({required this.record, required this.isComplete});

  final Record record;

  /// `false` selama baru ringkasannya yang ada.
  final bool isComplete;

  @override
  ConsumerState<_RecordPage> createState() => _RecordPageState();
}

class _RecordPageState extends ConsumerState<_RecordPage> {
  bool _isBusy = false;

  Record get record => widget.record;

  int get _paid => record.amount - record.debt;

  Future<void> _void() async {
    final reason = await showFormSheet<String>(
      context,
      title: S.voidWhy,
      child: _ReasonForm(
        // Uang di laci harus ikut dikembalikan.
        warning: switch (record.type) {
          RecordType.sale when _paid > 0 => S.returnMoney(formatRupiah(_paid)),
          RecordType.payment => S.returnMoney(formatRupiah(record.amount)),
          _ => null,
        },
      ),
    );
    if (reason == null || !mounted) return;
    setState(() => _isBusy = true);
    try {
      await ref
          .read(recordServiceProvider)
          .voidRecord(record.type.kind, record.id, reason: reason);
      if (!mounted) return;
      showMessage(context, S.voided);
      // Catatan kasbon hanya ada di daftar, jadi halamannya ditutup.
      if (record.type.isDebtRecord) context.pop();
    } on ApiException catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: record.type.label,
      isRefreshing: !widget.isComplete,
      bottom: record.canVoid && !record.isVoided
          ? OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: context.colors.error,
              ),
              onPressed: _isBusy ? null : _void,
              child: const Text(S.voidRecord),
            )
          : null,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                record.type.hasAmount
                    ? formatRupiah(record.amount)
                    : record.type.label,
                style: context.text.displaySmall,
              ),
              Muted(S.recordedBy(formatWhen(record.at), record.by)),
              if (record.supplier case final name?) Muted(S.boughtFrom(name)),
              if (record.note case final note?) Muted(note),
              if (record.isVoided) ...[
                const SizedBox(height: AppSpace.sm),
                const StatusLabel(
                  icon: Icons.block,
                  text: S.voided,
                  tone: Tone.danger,
                ),
                if (record.voidReason != null)
                  Muted([?record.voidedBy, ?record.voidReason].join(' · ')),
              ],
            ],
          ),
        ),
        if (record.items.isNotEmpty) ...[
          const SectionTitle(S.items),
          AppCard(
            child: Column(
              children: [
                for (final item in record.items)
                  ValueRow(
                    label: '${item.name}\n${formatQty(item.qty)} ${item.unit}',
                    value: record.type.hasAmount
                        ? formatRupiah(item.subtotal)
                        : item.wasteReason == null
                        ? ''
                        : S.wasteReason(item.wasteReason!),
                  ),
              ],
            ),
          ),
        ],
        if (record.customer != null) ...[
          const SectionTitle(S.debtsTitle),
          AppCard(
            child: Column(
              children: [
                ValueRow(label: S.customer, value: record.customer!),
                if (record.type == RecordType.sale)
                  ValueRow(label: S.paid, value: formatRupiah(_paid)),
                if (record.debt > 0)
                  ValueRow(
                    label: S.owed,
                    value: formatRupiah(record.debt),
                    isStrong: true,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ReasonForm extends StatefulWidget {
  const _ReasonForm({required this.warning});

  final String? warning;

  @override
  State<_ReasonForm> createState() => _ReasonFormState();
}

class _ReasonFormState extends State<_ReasonForm> {
  String? _reason;
  String _other = '';

  @override
  Widget build(BuildContext context) {
    final isOther = _reason == S.voidReasons.last;
    final reason = isOther ? _other.trim() : _reason;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceChips(
          wrap: true,
          options: S.voidReasons,
          selected: _reason,
          onSelected: (value) => setState(() => _reason = value),
        ),
        const SizedBox(height: AppSpace.md),
        if (isOther)
          LabeledField(
            label: S.noteRequired,
            maxLength: 255,
            onChanged: (value) => setState(() => _other = value),
          ),
        if (widget.warning case final warning?) ...[
          Notice(text: warning, icon: Icons.payments_outlined),
          const SizedBox(height: AppSpace.md),
        ],
        PrimaryButton(
          label: S.voidRecord,
          onPressed: reason == null || reason.length < 3
              ? null
              : () => Navigator.pop(context, reason),
        ),
      ],
    );
  }
}
