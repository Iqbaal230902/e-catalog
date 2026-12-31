import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/data/session.dart';
import '../../features/auth/presentation/change_pin_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/update_screen.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/debts/presentation/customer_screen.dart';
import '../../features/debts/presentation/debt_book_import_screen.dart';
import '../../features/debts/presentation/debts_screen.dart';
import '../../features/debts/presentation/pay_debt_screen.dart';
import '../../features/expiring/presentation/expiring_screen.dart';
import '../../features/history/domain/record.dart';
import '../../features/history/presentation/history_screen.dart';
import '../../features/history/presentation/record_detail_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/notices/presentation/notices_screen.dart';
import '../../features/more/presentation/more_screen.dart';
import '../../features/opname/presentation/opname_screen.dart';
import '../../features/outbox/presentation/outbox_screen.dart';
import '../../features/prices/presentation/prices_screen.dart';
import '../../features/products/presentation/product_detail_screen.dart';
import '../../features/products/presentation/product_form_screen.dart';
import '../../features/products/presentation/products_screen.dart';
import '../../features/products/presentation/scan_screen.dart';
import '../../features/purchase/presentation/purchase_screen.dart';
import '../../features/reports/presentation/reports_screen.dart';
import '../../features/restock/presentation/restock_screen.dart';
import '../../features/sell/presentation/sell_screen.dart';
import '../../features/settings/presentation/categories_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/suppliers_screen.dart';
import '../../features/staff/presentation/staff_screen.dart';
import '../../features/waste/presentation/waste_screen.dart';
import '../network/api_client.dart';
import 'app_shell.dart';
import 'routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref
    ..onDispose(refresh.dispose)
    ..listen(sessionProvider, (_, _) => refresh.value++)
    ..listen(appOutdatedProvider, (_, _) => refresh.value++);
  final router = GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) => _redirect(ref, state.uri.path),
    routes: [
      // Urutan cabang harus sama dengan AppShell.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.products,
                builder: (context, state) => const ProductsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.history,
                builder: (context, state) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.more,
                builder: (context, state) => const MoreScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.update,
        builder: (context, state) => const UpdateScreen(),
      ),
      GoRoute(
        path: Routes.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: Routes.changePin,
        builder: (context, state) => const ChangePinScreen(),
      ),
      GoRoute(
        path: Routes.newProduct,
        builder: (context, state) =>
            ProductFormScreen(barcode: state.uri.queryParameters['barcode']),
      ),
      GoRoute(
        path: Routes.scan,
        builder: (context, state) => const ScanScreen(),
      ),
      GoRoute(
        path: Routes.prices,
        builder: (context, state) =>
            PricesScreen(args: _extra<PricesArgs>(state)),
      ),
      GoRoute(
        path: Routes.sell,
        builder: (context, state) => const SellScreen(),
      ),
      GoRoute(
        path: Routes.purchase,
        builder: (context, state) => PurchaseScreen(
          args: _extra<PurchaseArgs>(state) ?? const PurchaseArgs(),
        ),
      ),
      GoRoute(
        path: Routes.debts,
        builder: (context, state) =>
            DebtsScreen(isPaying: state.uri.queryParameters['bayar'] == 'ya'),
      ),
      GoRoute(
        path: Routes.restock,
        builder: (context, state) => const RestockScreen(),
      ),
      GoRoute(
        path: Routes.expiring,
        builder: (context, state) => const ExpiringScreen(),
      ),
      GoRoute(
        path: Routes.opname,
        builder: (context, state) => const OpnameScreen(),
      ),
      GoRoute(
        path: Routes.reports,
        builder: (context, state) => const ReportsScreen(),
      ),
      GoRoute(
        path: Routes.notices,
        builder: (context, state) => const NoticesScreen(),
      ),
      GoRoute(
        path: Routes.outbox,
        builder: (context, state) => const OutboxScreen(),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: Routes.staff,
        builder: (context, state) => const StaffScreen(),
      ),
      GoRoute(
        path: Routes.categories,
        builder: (context, state) => const CategoriesScreen(),
      ),
      GoRoute(
        path: Routes.suppliers,
        builder: (context, state) => const SuppliersScreen(),
      ),
      GoRoute(
        path: Routes.waste,
        builder: (context, state) =>
            WasteScreen(args: _extra<WasteArgs>(state) ?? const WasteArgs()),
      ),
      GoRoute(
        path: Routes.product(':id'),
        builder: (context, state) =>
            ProductDetailScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.editProduct(':id'),
        builder: (context, state) =>
            ProductFormScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.record(':id'),
        builder: (context, state) => RecordDetailScreen(
          id: state.pathParameters['id']!,
          known: _extra<Record>(state),
        ),
      ),
      GoRoute(
        path: Routes.importDebts,
        builder: (context, state) => const DebtBookImportScreen(),
      ),
      GoRoute(
        path: Routes.customer(':id'),
        builder: (context, state) =>
            CustomerScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.payDebt(':id'),
        builder: (context, state) => PayDebtScreen(
          id: state.pathParameters['id']!,
          args: _extra<PayDebtArgs>(state) ?? const PayDebtArgs(),
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Isi awal layar. Hilang kalau rutenya dibuka langsung, jadi selalu opsional.
T? _extra<T>(GoRouterState state) => switch (state.extra) {
  final T extra => extra,
  _ => null,
};

/// Menentukan layar yang boleh dibuka sesuai sesi dan peran.
String? _redirect(Ref ref, String path) {
  if (ref.read(appOutdatedProvider)) {
    return path == Routes.update ? null : Routes.update;
  }
  // Bukan accountProvider: provider turunan belum tentu sudah diperbarui saat
  // router diberi tahu bahwa sesi berubah.
  final SessionState(:account, :endedBy) = ref.read(sessionProvider);
  final isPublic = const {
    Routes.welcome,
    Routes.login,
    Routes.register,
  }.contains(path);
  if (account == null) {
    if (isPublic) return null;
    // Sesi yang diakhiri server langsung ke layar masuk, lengkap dengan alasannya.
    return endedBy == null ? Routes.welcome : Routes.login;
  }
  if (account.mustChangePin) {
    return path == Routes.changePin ? null : Routes.changePin;
  }
  if (isPublic || path == Routes.update) return Routes.home;
  if (account.role != Role.owner && Routes.isOwnerOnly(path)) {
    return Routes.home;
  }
  if (path == Routes.purchase && !account.canPurchase) return Routes.home;
  return null;
}
