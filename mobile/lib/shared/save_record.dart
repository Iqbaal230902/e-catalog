import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format/format.dart';
import '../core/strings.dart';
import '../core/sync/outbox_entry.dart';
import '../core/sync/sync_provider.dart';
import 'error_text.dart';
import 'widgets/basics.dart';

export '../core/sync/cached_api.dart' show serverVersionProvider;
export '../core/sync/outbox_entry.dart';
export '../core/sync/sync_provider.dart';

/// Menyimpan catatan beserta semua pertanyaan yang mungkin muncul dari server.
/// `null` jika pengguna memilih mengubah isinya atau server menolak.
///
/// [resolve] menangani penolakan khusus sebuah layar: mengembalikan catatan
/// pengganti untuk dicoba lagi, atau `null` untuk berhenti tanpa pesan.
Future<SavedRecord?> saveRecord(
  BuildContext context,
  WidgetRef ref,
  OutboxEntry entry, {
  required String message,
  OutboxEntry? before,
  String? draftKey,
  bool canUndo = true,
  Map<String, Future<OutboxEntry?> Function(ApiException error)> resolve =
      const {},
}) async {
  final service = ref.read(recordServiceProvider);
  final sync = ref.read(syncProvider.notifier);
  var current = entry;
  while (true) {
    try {
      final saved = await service.submit(
        current,
        before: before,
        draftKey: draftKey,
      );
      if (context.mounted) {
        _showSaved(context, service, saved, message, canUndo: canUndo);
      }
      return saved;
    } on ApiException catch (error) {
      if (!context.mounted) return null;
      final handler = resolve[error.code];
      final next = await (handler != null
          ? handler(error)
          : switch (error.code) {
              'INSUFFICIENT_STOCK' => _askStock(context, current, error),
              'DEBT_LIMIT_EXCEEDED' => _askLimit(context, current, error),
              _ => Future<OutboxEntry?>.value(),
            });
      if (next != null && context.mounted) {
        current = next;
        continue;
      }
      final isAsked =
          handler != null ||
          const {
            'INSUFFICIENT_STOCK',
            'DEBT_LIMIT_EXCEEDED',
          }.contains(error.code);
      if (!isAsked) {
        // Data di HP ketinggalan: barang diarsipkan, satuan atau harga berubah.
        if (!error.isOffline && !error.endsSession) sync.run().ignore();
        if (context.mounted) showMessage(context, errorText(error));
      }
      return null;
    }
  }
}

Future<OutboxEntry?> _askStock(
  BuildContext context,
  OutboxEntry entry,
  ApiException error,
) async {
  final items = (error.details['items'] as List? ?? const [])
      .cast<Map<String, dynamic>>();
  String qty(Object? value) =>
      formatQty(Decimal.tryParse('$value') ?? Decimal.zero);
  final agreed = await askChoice(
    context,
    title: S.stockShort,
    message: [
      for (final item in items)
        S.stockShortLine(
          '${item['productName']}',
          '${qty(item['available'])} ${item['baseUnit']}',
          '${qty(item['requested'])} ${item['baseUnit']}',
        ),
    ].join('\n'),
    primary: S.recordAnyway,
    secondary: S.changeQty,
  );
  return agreed ? entry.allowing('allowNegative') : null;
}

Future<OutboxEntry?> _askLimit(
  BuildContext context,
  OutboxEntry entry,
  ApiException error,
) async {
  final after =
      (error.details['debtBalance'] as int) +
      (error.details['requested'] as int);
  final keep = await askChoice(
    context,
    title: S.overLimitTitle,
    message: S.overLimit(
      entry.customerName ?? '',
      formatRupiah(after),
      formatRupiah(error.details['debtLimit'] as int),
    ),
    primary: S.owesAnyway,
    secondary: S.changePaid,
  );
  return keep ? entry.allowing('allowOverLimit') : null;
}

void _showSaved(
  BuildContext context,
  RecordService service,
  SavedRecord saved,
  String message, {
  required bool canUndo,
}) {
  // Tetap berlaku walaupun layarnya sudah ditutup.
  final messenger = ScaffoldMessenger.of(context);
  void say(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          saved.serverId == null ? S.savedOnPhone(message) : message,
        ),
        duration: const Duration(seconds: 6),
        persist: false,
        action: !canUndo
            ? null
            : SnackBarAction(
                label: S.undo,
                onPressed: () async {
                  try {
                    await service.undo(saved);
                    say(S.voided);
                  } on ApiException catch (error) {
                    say(errorText(error));
                  }
                },
              ),
      ),
    );
}
