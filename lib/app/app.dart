import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'theme.dart';

class GigtrackApp extends StatelessWidget {
  const GigtrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'gigtrack',
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      routerConfig: appRouter,
    );
  }
}
