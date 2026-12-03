import 'package:flutter/material.dart';
import 'screens/home_shell.dart';
import 'services/expense_store.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final store = ExpenseStore();
  store.init();
  runApp(BudgetHomeApp(store: store));
}

class BudgetHomeApp extends StatelessWidget {
  final ExpenseStore store;

  const BudgetHomeApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ค่าใช้จ่ายบ้าน (Budget Home)',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: HomeShell(store: store),
    );
  }
}
