import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/trips/trip_recorder.dart';
import 'router.dart';
import 'theme.dart';

class GigtrackApp extends ConsumerStatefulWidget {
  const GigtrackApp({super.key});

  @override
  ConsumerState<GigtrackApp> createState() => _GigtrackAppState();
}

class _GigtrackAppState extends ConsumerState<GigtrackApp> {
  // One router per app instance; a global would keep its location across tests.
  late final _router = createAppRouter();

  @override
  void initState() {
    super.initState();
    // Pick up a trip that was recording when the process was killed.
    Future.microtask(
      () => ref.read(tripRecorderProvider.notifier).resumeUnfinished(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'gigtrack',
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      routerConfig: _router,
    );
  }
}
