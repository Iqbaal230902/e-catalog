import 'package:material_ui/material_ui.dart';

import '../core/network/api_exception.dart';
import '../core/strings.dart';
import '../core/theme/app_dimens.dart';
import 'widgets/basics.dart';

export '../core/network/api_exception.dart';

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
  const StaleNotice({required this.error, required this.onRetry, super.key});

  final ApiException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Notice(
          text: error.isOffline ? S.offlineBar : S.refreshFailed,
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
