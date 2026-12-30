import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format/format.dart';
import '../core/network/api_exception.dart';
import '../core/strings.dart';
import '../core/sync/cached_api.dart';
import '../core/theme/app_dimens.dart';
import 'widgets/basics.dart';

export '../core/network/api_exception.dart';
export '../core/sync/cached_api.dart' show Loaded;

/// Pesan untuk pengguna dari kode error (api-contract.md bagian 10).
String errorText(ApiException error) => switch (error.code) {
  'OFFLINE' || 'SERVICE_UNAVAILABLE' => S.needsSignal,
  'VALIDATION_ERROR' => error.fields['body'] ?? S.checkInput,
  'WEAK_PIN' => S.errPinWeak,
  'INVALID_CREDENTIALS' => S.wrongCredentials,
  'SESSION_EXPIRED' => S.sessionExpired,
  'ACCOUNT_INACTIVE' => S.accountInactive,
  'ACCOUNT_LOCKED' => S.lockedFor(
    ((error.retryAfterSeconds ?? 60) / 60).ceil(),
  ),
  'FORBIDDEN' => S.ownerOnly,
  'NOT_FOUND' => S.notFound,
  'PHONE_TAKEN' => S.phoneTaken,
  'DUPLICATE_NAME' => S.nameTaken,
  'DUPLICATE_PRODUCT' => S.productTaken,
  'DUPLICATE_BARCODE' => S.barcodeTaken('${error.details['productName']}'),
  'PRODUCT_HAS_STOCK' => S.productHasStock,
  'PRODUCT_IN_OPNAME' => S.productInOpname,
  'UNIT_IN_USE' || 'BASE_UNIT_LOCKED' => S.unitInUse,
  'FILE_TOO_LARGE' => S.fileTooLarge,
  'UNSUPPORTED_FILE' => S.fileUnsupported,
  'RATE_LIMITED' => S.tooManyRequests(error.retryAfterSeconds ?? 60),
  'PRODUCT_ARCHIVED' => S.productArchived(
    '${error.details['productName'] ?? S.items}',
  ),
  'CUSTOMER_ARCHIVED' => S.customerArchived,
  'CUSTOMER_HAS_BALANCE' => S.customerHasBalance,
  'CREDIT_NOT_ALLOWED' => S.creditNotAllowed,
  'PRICE_CHANGE_NOT_ALLOWED' => S.priceChanged,
  'UNIT_MISMATCH' => S.unitMismatch,
  'OCCURRED_AT_TOO_OLD' => S.tooOldRecord,
  'IDEMPOTENCY_CONFLICT' => S.conflictRecord,
  'AMOUNT_EXCEEDS_DEBT' => S.amountExceedsDebt(
    formatRupiah(error.details['debtBalance'] as int? ?? 0),
  ),
  'NOT_VOIDABLE' => switch (error.details['reason']) {
    'STOCK_MOVED' => S.voidStockMoved,
    'TOO_OLD' => S.voidTooOld,
    _ => S.voidWrongType,
  },
  'OPNAME_ACTIVE' => S.opnameActive,
  'OPNAME_NOT_DRAFT' => S.opnameNotDraft,
  'OPNAME_EMPTY' => S.opnameEmpty,
  'LAST_OWNER' => S.lastOwner,
  _ => S.serverTrouble,
};

/// Error tanpa data lama: pesan, tombol, dan kode laporan.
class ErrorState extends StatelessWidget {
  const ErrorState({required this.error, required this.onRetry, super.key});

  final ApiException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      EmptyState(errorText(error), action: S.retry, onAction: onRetry),
      if (error.requestId case final id?) Muted(S.reportCode(id)),
    ],
  );
}

/// Error saat data lama masih tampil: bilah tipis di atas isi.
class StaleNotice extends StatelessWidget {
  const StaleNotice({
    required this.error,
    required this.onRetry,
    this.at,
    super.key,
  });

  final ApiException error;

  /// Waktu data yang sedang tampil.
  final DateTime? at;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Notice(
          text: [
            if (error.isOffline) S.offlineBar else S.refreshFailed,
            if (at case final at?) S.dataFrom(formatWhen(at)),
          ].join(' '),
          icon: error.isOffline ? Icons.cloud_off_outlined : Icons.sync_problem,
        ),
        if (!error.isOffline)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: onRetry, child: const Text(S.retry)),
          ),
      ],
    ),
  );
}

/// Memuat, error, atau berisi. Riverpod menyimpan nilai lama saat dimuat ulang.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    required this.value,
    required this.onRetry,
    required this.builder,
    super.key,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => switch (value) {
    AsyncValue(hasValue: true, :final T value) => builder(value),
    AsyncValue(:final ApiException error) => ErrorState(
      error: error,
      onRetry: onRetry,
    ),
    AsyncValue(hasError: true) => ErrorState(
      error: const ApiException('INTERNAL_ERROR'),
      onRetry: onRetry,
    ),
    _ => const ListSkeleton(),
  };
}

/// Seperti [AsyncView], untuk data yang punya salinan di HP.
class LoadedView<T> extends StatelessWidget {
  const LoadedView({
    required this.value,
    required this.onRetry,
    required this.builder,
    super.key,
  });

  final AsyncValue<Loaded<T>> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => AsyncView(
    value: value,
    onRetry: onRetry,
    builder: (loaded) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (loaded.error case final error?)
          StaleNotice(error: error, at: loaded.at, onRetry: onRetry),
        builder(loaded.data),
      ],
    ),
  );
}
