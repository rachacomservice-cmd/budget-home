import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/expense_store.dart';
import 'services/firebase_sync_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // Uses native google-services.json / GoogleService-Info.plist when configured,
    // or firebase_options.dart after running `flutterfire configure`.
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {
    // Runs seamlessly in offline/local mode until `flutterfire configure` is run.
  }

  final store = ExpenseStore();
  await store.init();
  runApp(BudgetHomeApp(store: store));
}

class BudgetHomeApp extends StatefulWidget {
  final ExpenseStore store;

  const BudgetHomeApp({super.key, required this.store});

  @override
  State<BudgetHomeApp> createState() => _BudgetHomeAppState();
}

class _BudgetHomeAppState extends State<BudgetHomeApp> {
  final FirebaseSyncService _sync = FirebaseSyncService();
  bool _bypassAuth = false;

  @override
  Widget build(BuildContext context) {
    final showAuthGate =
        _sync.isAvailable && !_bypassAuth && !widget.store.isCloudSynced;

    return MaterialApp(
      title: 'บ้านแมวอ้วน (Budget Home)',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: showAuthGate
          ? AuthScreen(
              store: widget.store,
              sync: _sync,
              onAuthenticated: () => setState(() {}),
              onContinueOffline: () => setState(() => _bypassAuth = true),
            )
          : HomeShell(store: widget.store),
    );
  }
}
