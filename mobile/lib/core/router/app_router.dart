import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/debts/presentation/debts_screen.dart';
import '../../features/history/presentation/history_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/more/presentation/more_screen.dart';
import '../../features/products/presentation/products_screen.dart';
import '../../features/purchase/presentation/purchase_screen.dart';
import '../../features/sell/presentation/sell_screen.dart';
import '../../features/waste/presentation/waste_screen.dart';
import 'app_shell.dart';
import 'routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    // Sementara langsung ke Beranda. Pengalihan ke /welcome ditambahkan bersama F01.
    initialLocation: Routes.home,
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
        path: Routes.sell,
        builder: (context, state) => const SellScreen(),
      ),
      GoRoute(
        path: Routes.purchase,
        builder: (context, state) => const PurchaseScreen(),
      ),
      GoRoute(
        path: Routes.waste,
        builder: (context, state) => const WasteScreen(),
      ),
      GoRoute(
        path: Routes.debts,
        builder: (context, state) => const DebtsScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
