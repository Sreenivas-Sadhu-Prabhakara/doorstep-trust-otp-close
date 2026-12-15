import 'package:flutter/material.dart';

import 'data/doorstep_store.dart';
import 'data/photo_capture.dart';
import 'data/visit_file.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/role_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the device will not give the app its own folder the app still opens and
  // the flow still works - the screens say plainly that nothing is being kept,
  // rather than the app refusing to start or, worse, pretending to save.
  final store = DoorstepStore(await VisitFile.open());
  await store.load();

  runApp(DoorstepApp(store: store));
}

class DoorstepApp extends StatefulWidget {
  const DoorstepApp({required this.store, super.key});

  final DoorstepStore store;

  @override
  State<DoorstepApp> createState() => _DoorstepAppState();
}

class _DoorstepAppState extends State<DoorstepApp> {
  final PhotoCapture _camera = PhotoCapture();

  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      notifier: widget.store,
      child: CameraScope(
        camera: _camera,
        child: MaterialApp(
          title: 'Doorstep',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: const _RoleGate(),
        ),
      ),
    );
  }
}

/// A device is one side of the job or the other, and must say which before
/// anything is recorded. See [RoleScreen] for why that is not cosmetic.
class _RoleGate extends StatelessWidget {
  const _RoleGate();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    if (store.role == DeviceRole.unchosen) return const RoleScreen();
    return const HomeScreen();
  }
}
