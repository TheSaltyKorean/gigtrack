import 'package:go_router/go_router.dart';

import '../features/dashboard/dashboard_screen.dart';
import '../features/expenses/expenses_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/trips/trip_form_screen.dart';
import '../features/trips/trips_screen.dart';
import 'shell.dart';

final appRouter = GoRouter(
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
            ),
          ],
        ),
      ],
    ),
  ],
);
