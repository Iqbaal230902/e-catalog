import '../../../core/sync/notice_log.dart';
import '../../../shared/ui.dart';
import '../../auth/data/session.dart';

/// Lonceng di Beranda, dengan jumlah yang belum dilihat.
class NoticesButton extends ConsumerWidget {
  const NoticesButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNoticesProvider);
    return IconButton(
      tooltip: unread == 0 ? S.notifications : S.unreadNotices(unread),
      onPressed: () => context.push(Routes.notices),
      icon: Badge.count(
        count: unread,
        maxCount: 9,
        isLabelVisible: unread > 0,
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

class NoticesScreen extends ConsumerStatefulWidget {
  const NoticesScreen({super.key});

  @override
  ConsumerState<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends ConsumerState<NoticesScreen> {
  /// Dibaca sebelum ditandai, supaya yang baru masih bisa dibedakan.
  late final int _unread = ref.read(unreadNoticesProvider);

  @override
  void initState() {
    super.initState();
    _unread;
    // Yang dijadwalkan bisa baru saja lewat waktunya.
    Future.microtask(() {
      if (!mounted) return;
      ref.invalidate(noticesProvider);
      ref.read(noticeLogProvider).markRead().ignore();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: S.notifications,
      actions: [
        if (ref.watch(isOwnerProvider))
          IconButton(
            tooltip: S.settingsTitle,
            onPressed: () => context.push(Routes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
      ],
      children: [
        AsyncView(
          value: ref.watch(noticesProvider),
          onRetry: () => ref.invalidate(noticesProvider),
          builder: (items) => items.isEmpty
              ? const EmptyState(S.noNotices)
              : _Groups(items, unread: _unread),
        ),
      ],
    );
  }
}

class _Groups extends StatelessWidget {
  const _Groups(this.items, {required this.unread});

  final List<LoggedNotice> items;
  final int unread;

  @override
  Widget build(BuildContext context) {
    final days = <String, List<Widget>>{};
    for (final (i, item) in items.indexed) {
      days
          .putIfAbsent(formatDay(item.at), () => [])
          .add(_NoticeRow(item, isNew: i < unread));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: day, value: rows) in days.entries) ...[
          SectionTitle(day),
          AppCard.rows(rows: rows),
        ],
      ],
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow(this.notice, {required this.isNew});

  final LoggedNotice notice;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final (icon, tone) = switch (notice.kind) {
      NoticeKind.perhatian => (Icons.inventory_2_outlined, Tone.warning),
      NoticeKind.tutup => (Icons.point_of_sale, Tone.good),
      NoticeKind.belanja => (Icons.checklist, Tone.accent),
    };
    final time = formatClock(notice.at);
    return ListTile(
      leading: ToneIcon(icon, tone),
      title: Text(notice.title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Muted(notice.body),
          const SizedBox(height: AppSpace.xs),
          if (isNew)
            Text(
              S.newNotice(time),
              style: context.text.bodySmall?.copyWith(
                color: context.colors.primary,
                fontWeight: FontWeight.w600,
              ),
            )
          else
            Muted(time),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(notice.route),
    );
  }
}
