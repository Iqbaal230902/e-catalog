import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/format.dart';
import '../../core/strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/theme_context.dart';
import '../money_visibility.dart';

/// Kerangka layar: judul, isi yang bisa digulir, dan tombol utama di bawah.
class AppPage extends StatelessWidget {
  const AppPage({
    required this.title,
    required this.children,
    this.actions,
    this.bottom,
    this.fab,
    this.onRefresh,
    this.isRefreshing = false,
    this.greeting,
    super.key,
  });

  final String title;

  /// Sapaan besar di atas judul, hanya di Beranda.
  final String? greeting;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? bottom;
  final Widget? fab;

  /// Tarik ke bawah untuk memuat ulang.
  final Future<void> Function()? onRefresh;

  /// Data lama masih tampil sementara yang baru dimuat.
  final bool isRefreshing;

  @override
  Widget build(BuildContext context) {
    // Bukan ListView: baris yang disisipkan (pesan error) akan membuat ulang
    // kolom di bawahnya, sehingga isiannya hilang.
    final body = SingleChildScrollView(
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.sm,
        AppSpace.screen,
        (fab == null ? AppSpace.xl : 96) +
            (bottom == null ? MediaQuery.paddingOf(context).bottom : 0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: greeting == null ? null : 80,
        title: greeting == null ? Text(title) : _Greeting(greeting!, title),
        actions: actions,
        bottom: isRefreshing ? const RefreshBar() : null,
      ),
      floatingActionButton: fab,
      bottomNavigationBar: bottom == null ? null : BottomPanel(child: bottom!),
      body: onRefresh == null
          ? body
          : RefreshIndicator(onRefresh: onRefresh!, child: body),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting(this.greeting, this.title);

  final String greeting;
  final String title;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(greeting, overflow: TextOverflow.ellipsis),
      Text(
        title,
        overflow: TextOverflow.ellipsis,
        style: context.text.bodySmall?.copyWith(
          color: context.colors.onSurfaceVariant,
        ),
      ),
    ],
  );
}

/// Garis tipis di bawah judul selama data disegarkan.
class RefreshBar extends StatelessWidget implements PreferredSizeWidget {
  const RefreshBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(2);

  @override
  Widget build(BuildContext context) =>
      const LinearProgressIndicator(minHeight: 2);
}

/// Kerangka daftar selama data pertama kali dimuat.
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({this.rows = 6, super.key});

  final int rows;

  @override
  Widget build(BuildContext context) {
    Widget block(double width, double height) => Container(
      width: width,
      height: height,
      margin: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: context.colors.outline,
        borderRadius: BorderRadius.circular(AppSpace.xs),
      ),
    );
    return Semantics(
      label: S.loading,
      child: AppCard.rows(
        rows: [
          for (var i = 0; i < rows; i++)
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Row(
                spacing: AppSpace.md,
                children: [
                  block(AppSize.minTouch, AppSize.minTouch),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [block(140, AppSpace.lg), block(90, AppSpace.lg)],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Panel yang menempel di bawah layar, tetap di atas keyboard.
class BottomPanel extends StatelessWidget {
  const BottomPanel({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
          boxShadow: kElevationToShadow[2],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.screen,
              vertical: AppSpace.md,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    super.key,
  });

  /// Kartu berisi beberapa baris dengan garis pemisah.
  AppCard.rows({required List<Widget> rows, super.key})
    : padding = EdgeInsets.zero,
      onTap = null,
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const Divider(),
            row,
          ],
        ],
      );

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.xl, bottom: AppSpace.sm),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: context.text.titleMedium?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class Muted extends StatelessWidget {
  const Muted(this.text, {this.textAlign, super.key});

  final String text;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: textAlign,
    style: context.text.bodySmall?.copyWith(
      color: context.colors.onSurfaceVariant,
    ),
  );
}

/// `info` dan `accent` hanya aksen menu, bukan status.
enum Tone { good, warning, danger, info, accent }

extension ToneColors on Tone {
  Color foreground(BuildContext context) => switch (this) {
    Tone.good => context.colors.primary,
    Tone.warning => context.status.warning,
    Tone.danger => context.colors.error,
    Tone.info => context.status.info,
    Tone.accent => context.status.accent,
  };

  Color background(BuildContext context) => switch (this) {
    Tone.good => context.colors.primaryContainer,
    Tone.warning => context.status.warningBg,
    Tone.danger => context.colors.errorContainer,
    Tone.info => context.status.infoBg,
    Tone.accent => context.status.accentBg,
  };
}

/// Huruf pertama nama orang di dalam lingkaran.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.name, {this.tone = Tone.good, super.key});

  final String name;
  final Tone tone;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: 22,
      backgroundColor: tone.background(context),
      child: Text(
        name.isEmpty ? '' : name.characters.first.toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: context.text.titleMedium?.copyWith(
          color: tone.foreground(context),
        ),
      ),
    ),
  );
}

/// Ikon di atas bidang membulat berwarna lembut.
class ToneIcon extends StatelessWidget {
  const ToneIcon(this.icon, this.tone, {super.key});

  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: tone.background(context),
      borderRadius: BorderRadius.circular(AppRadius.button),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.sm + 2),
      child: Icon(icon, color: tone.foreground(context)),
    ),
  );
}

/// Status selalu teks dan ikon, tidak hanya warna.
class StatusLabel extends StatelessWidget {
  const StatusLabel({
    required this.icon,
    required this.text,
    required this.tone,
    super.key,
  });

  final IconData icon;
  final String text;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final color = tone.foreground(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: tone.background(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.xs / 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: AppSpace.xs),
            Flexible(
              child: Text(
                text,
                style: context.text.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pesan pendek berlatar warna, misalnya peringatan yang tidak memblokir.
class Notice extends StatelessWidget {
  const Notice({
    required this.text,
    this.tone = Tone.warning,
    this.icon = Icons.info_outline,
    super.key,
  });

  final String text;
  final Tone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final color = tone.foreground(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.background(context),
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(
                text,
                style: context.text.bodySmall?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Label di kiri, nilai di kanan. Nilai turun ke bawah kalau tidak muat.
class ValueRow extends StatelessWidget {
  const ValueRow({
    required this.label,
    required this.value,
    this.isStrong = false,
    this.color,
    super.key,
  });

  final String label;
  final String value;
  final bool isStrong;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = isStrong ? context.text.titleMedium : context.text.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: AppSpace.md),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width / 2,
            ),
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: style?.copyWith(fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Uang yang ikut tersembunyi oleh ikon mata.
class PrivateMoney extends ConsumerWidget {
  const PrivateMoney(this.value, {this.style, super.key});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(
      ref.watch(moneyVisibleProvider) ? formatRupiah(value) : S.hiddenMoney,
      style: style,
    ),
  );
}

class MoneyEye extends ConsumerWidget {
  const MoneyEye({this.color, super.key});

  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(moneyVisibleProvider);
    return IconButton(
      color: color,
      tooltip: visible ? S.hideMoney : S.showMoney,
      onPressed: ref.read(moneyVisibleProvider.notifier).toggle,
      icon: Icon(
        visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
    );
  }
}

/// Kartu hijau untuk satu angka terpenting di sebuah layar.
class HeroCard extends StatelessWidget {
  const HeroCard({
    required this.title,
    required this.amount,
    this.isPrivate = false,
    this.caption,
    this.captionAmount,
    this.rows = const [],
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final int amount;

  /// Angkanya ikut tersembunyi oleh ikon mata.
  final bool isPrivate;
  final String? caption;
  final int? captionAmount;
  final List<(String, int)> rows;
  final String? actionLabel;
  final VoidCallback? onAction;

  Widget _money(int value, TextStyle? style) => isPrivate
      ? PrivateMoney(value, style: style)
      : FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(formatRupiah(value), style: style),
        );

  @override
  Widget build(BuildContext context) {
    final color = context.colors.onPrimary;
    final small = context.text.bodySmall?.copyWith(color: color);
    final strong = context.text.titleMedium?.copyWith(color: color);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: context.status.hero,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: strong)),
                if (isPrivate) MoneyEye(color: color),
              ],
            ),
            _money(amount, context.text.displaySmall?.copyWith(color: color)),
            if (caption case final caption?) ...[
              const SizedBox(height: AppSpace.xs),
              Wrap(
                spacing: AppSpace.xs,
                children: [
                  Text(caption, style: small),
                  if (captionAmount case final value?) _money(value, small),
                ],
              ),
            ],
            if (rows.isNotEmpty) ...[
              const SizedBox(height: AppSpace.md),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: context.colors.shadow.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md,
                    vertical: AppSpace.sm,
                  ),
                  child: Column(
                    spacing: AppSpace.xs,
                    children: [
                      for (final (label, value) in rows)
                        Row(
                          spacing: AppSpace.sm,
                          children: [
                            Expanded(child: Text(label, style: small)),
                            _money(value, strong),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (actionLabel case final label?)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: color),
                  onPressed: onAction,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right),
                  label: Text(label),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.isBusy = false,
    super.key,
  });

  /// Proses tampil di dalam tombol, dan tombol tidak bisa ditekan lagi.
  final bool isBusy;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton.icon(
      onPressed: isBusy ? null : onPressed,
      icon: isBusy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : icon == null
          ? null
          : Icon(icon),
      label: Text(label, textAlign: TextAlign.center),
    ),
  );
}

/// Satu kalimat dan, jika ada, satu tombol tindakan.
class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {this.action, this.onAction, super.key});

  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.xl * 2),
    child: Column(
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: context.text.bodyMedium?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
        if (action != null) ...[
          const SizedBox(height: AppSpace.lg),
          FilledButton(onPressed: onAction, child: Text(action!)),
        ],
      ],
    ),
  );
}

void showMessage(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

/// Lembar bawah berisi formulir, tetap di atas keyboard.
Future<T?> showFormSheet<T>(
  BuildContext context, {
  required String title,
  required Widget child,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheet) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      AppSpace.screen,
      0,
      AppSpace.screen,
      AppSpace.lg + MediaQuery.viewInsetsOf(sheet).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: sheet.text.titleLarge),
        const SizedBox(height: AppSpace.lg),
        child,
      ],
    ),
  ),
);

/// `true` untuk pilihan utama, `false` untuk kembali mengubah.
Future<bool> askChoice(
  BuildContext context, {
  required String title,
  required String message,
  required String primary,
  required String secondary,
}) async =>
    await showFormSheet<bool>(
      context,
      title: title,
      child: Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(message),
            const SizedBox(height: AppSpace.xl),
            PrimaryButton(
              label: primary,
              onPressed: () => Navigator.pop(sheet, true),
            ),
            const SizedBox(height: AppSpace.sm),
            OutlinedButton(
              onPressed: () => Navigator.pop(sheet, false),
              child: Text(secondary),
            ),
          ],
        ),
      ),
    ) ??
    false;

/// `true` hanya jika pengguna menekan tombol tindakan.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text(S.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
