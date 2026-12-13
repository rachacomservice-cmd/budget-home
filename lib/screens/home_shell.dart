import 'package:flutter/material.dart';
import '../services/expense_store.dart';
import '../theme/app_theme.dart';
import 'add_transaction_sheet.dart';
import '../widgets/fund_widgets.dart';
import 'budget_bills_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'transactions_screen.dart';

class HomeShell extends StatefulWidget {
  final ExpenseStore store;

  const HomeShell({super.key, required this.store});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  bool _fundPrompted = false;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_maybePromptFund);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybePromptFund());
  }

  @override
  void dispose() {
    widget.store.removeListener(_maybePromptFund);
    super.dispose();
  }

  void _maybePromptFund() {
    if (_fundPrompted || !mounted) return;
    final store = widget.store;
    if (!store.isInitialized || store.isFundConfigured) return;
    // When cloud-synced, wait until the first fund snapshot has arrived.
    if (store.isCloudSynced && !store.fundLoaded) return;
    _fundPrompted = true;
    showFundSetupDialog(context, store);
  }

  void _openAddSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AddTransactionSheet(store: widget.store),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final screens = [
          HomeScreen(
            store: widget.store,
            onSeeAllTransactions: () => setState(() => _index = 1),
            onOpenBudgets: () => setState(() => _index = 2),
          ),
          TransactionsScreen(store: widget.store),
          BudgetBillsScreen(store: widget.store),
          SettingsScreen(store: widget.store),
        ];

        return Scaffold(
          body: IndexedStack(
            index: _index,
            children: screens,
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _openAddSheet,
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'บันทึกรายการ',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'หน้าหลัก',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: 'รายการ',
              ),
              NavigationDestination(
                icon: Icon(Icons.pie_chart_outline_rounded),
                selectedIcon: Icon(Icons.pie_chart_rounded),
                label: 'งบ & บิล',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: 'ตั้งค่า',
              ),
            ],
          ),
        );
      },
    );
  }
}
