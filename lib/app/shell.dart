import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Width at which the unfolded Fold 6 inner screen switches to a side rail.
const double kWideBreakpoint = 600;

const _destinations = [
  (
    icon: Icons.directions_car_outlined,
    selected: Icons.directions_car,
    label: 'Trips',
  ),
  (
    icon: Icons.receipt_long_outlined,
    selected: Icons.receipt_long,
    label: 'Expenses',
  ),
  (
    icon: Icons.dashboard_outlined,
    selected: Icons.dashboard,
    label: 'Dashboard',
  ),
  (icon: Icons.settings_outlined, selected: Icons.settings, label: 'Settings'),
];

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  void _go(int i) =>
      shell.goBranch(i, initialLocation: i == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= kWideBreakpoint;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _go,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selected),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: shell),
          ],
        ),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _go,
        destinations: [
          for (final d in _destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selected),
              label: d.label,
            ),
        ],
      ),
    );
  }
}
