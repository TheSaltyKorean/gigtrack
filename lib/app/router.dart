import 'package:go_router/go_router.dart';

import '../features/dashboard/dashboard_screen.dart';
import '../features/expenses/expense_draft.dart';
import '../features/expenses/expense_form_screen.dart';
import '../features/expenses/expenses_screen.dart';
import '../features/export/export_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/trips/trip_form_screen.dart';
import '../features/trips/trips_screen.dart';
import 'shell.dart';

GoRouter createAppRouter() => GoRouter(
  initialLocation: '/trips',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/trips',
              builder: (_, _) => const TripsScreen(),
              routes: [
                GoRoute(path: 'new', builder: (_, _) => const TripFormScreen()),
                GoRoute(
                  path: ':id',
                  builder: (_, state) =>
                      TripFormScreen(tripId: state.pathParameters['id']),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/expenses',
              builder: (_, _) => const ExpensesScreen(),
              routes: [
                GoRoute(
                  path: 'new',
                  builder: (_, state) =>
                      ExpenseFormScreen(draft: state.extra as ExpenseDraft?),
                ),
                GoRoute(
                  path: ':id',
                  builder: (_, state) =>
                      ExpenseFormScreen(expenseId: state.pathParameters['id']),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/dashboard',
              builder: (_, _) => const DashboardScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (_, _) => const SettingsScreen(),
              routes: [
                GoRoute(
                  path: 'export',
                  builder: (_, _) => const ExportScreen(),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);
