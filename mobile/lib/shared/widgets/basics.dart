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
    this.isSample = false,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? bottom;
  final Widget? fab;

  /// Layar ini belum tersambung ke server dan memakai data contoh.
  final bool isSample;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      floatingActionButton: fab,
      bottomNavigationBar: bottom == null ? null : BottomPanel(child: bottom!),
      // Bukan ListView: baris yang disisipkan (pesan error) akan membuat ulang
      // kolom di bawahnya, sehingga isiannya hilang.
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.screen,
          AppSpace.sm,
          AppSpace.screen,
          fab == null ? AppSpace.xl : 96,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [if (isSample) const SampleNotice(), ...children],
        ),
      ),
    );
  }
}

class SampleNotice extends StatelessWidget {
  const SampleNotice({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(bottom: AppSpace.md),
    child: Notice(text: S.sampleNotice, icon: Icons.science_outlined),
  );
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
          border: Border(top: BorderSide(color: context.colors.outline)),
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
      child: Text(text, style: context.text.titleMedium),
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

enum Tone { good, warning, danger }

extension ToneColors on Tone {
  Color foreground(BuildContext context) => switch (this) {
    Tone.good => context.colors.primary,
    Tone.warning => context.status.warning,
    Tone.danger => context.colors.error,
  };

  Color background(BuildContext context) => switch (this) {
    Tone.good => context.colors.primaryContainer,
    Tone.warning => context.status.warningBg,
    Tone.danger => context.colors.errorContainer,
  };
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
  const MoneyEye({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(moneyVisibleProvider);
    return IconButton(
      tooltip: visible ? S.hideMoney : S.showMoney,
      onPressed: ref.read(moneyVisibleProvider.notifier).toggle,
      icon: Icon(
        visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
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

/// Tampilan contoh: belum ada yang benar-benar disimpan.
void showSaved(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 6),
        persist: false,
        action: SnackBarAction(label: S.undo, onPressed: () {}),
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
