import 'package:budget_home/models/models.dart';
import 'package:budget_home/services/expense_store.dart';
import 'package:budget_home/services/slip_ocr_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Seeded store has household, members, wallets, categories, and alerts', () {
    final store = ExpenseStore();
    expect(store.household.currency, 'THB');
    expect(store.users.length, 3);
    expect(store.isAdmin, isTrue);
    expect(store.wallets.length, 3);
    expect(store.activeAlerts, isNotEmpty);
  });

  test('RBAC: Member only sees shared and own personal transactions', () async {
    final store = ExpenseStore();
    // Admin (user_dad) has a personal transaction tx_8
    final adminTxs = store.visibleTransactions;
    expect(
      adminTxs.any((t) =>
          t.scope == TransactionScope.personal && t.userId == 'user_dad'),
      isTrue,
    );

    // Switch to Member (user_mom) -> should NOT see user_dad's personal tx
    await store.switchCurrentUser('user_mom');
    expect(store.isAdmin, isFalse);
    final momTxs = store.visibleTransactions;
    expect(
      momTxs.any((t) =>
          t.scope == TransactionScope.personal && t.userId == 'user_dad'),
      isFalse,
    );
  });

  test('Adding expense updates wallet balance and triggers 100% alert', () async {
    final store = ExpenseStore();
    final initialCash =
        store.walletById('w_cash')!.balance;

    // Supplies budget is 5,000, spent 4,250 -> adding 1,000 crosses 100%
    final alert = await store.addTransaction(
      amount: 1000,
      type: TransactionType.expense,
      walletId: 'w_cash',
      categoryId: 'cat_supplies',
      scope: TransactionScope.shared,
      note: 'ซื้อของใช้เพิ่ม',
    );

    expect(store.walletById('w_cash')!.balance, initialCash - 1000);
    expect(alert, isNotNull);
    expect(alert!.alertLevel, BudgetAlertLevel.exceeded100);
  });

  test('Transfer updates source and destination wallet balances', () async {
    final store = ExpenseStore();
    final bankBefore = store.walletById('w_kbank')!.balance;
    final cashBefore = store.walletById('w_cash')!.balance;

    await store.addTransaction(
      amount: 2000,
      type: TransactionType.transfer,
      walletId: 'w_kbank',
      toWalletId: 'w_cash',
      categoryId: 'cat_transfer',
      scope: TransactionScope.shared,
      note: 'กดเงินสดเข้ากองกลาง',
    );

    expect(store.walletById('w_kbank')!.balance, bankBefore - 2000);
    expect(store.walletById('w_cash')!.balance, cashBefore + 2000);
  });

  test('Thai Slip OCR parses amount, Buddhist Era date, and merchant', () {
    final res = SlipOcrService.parseSlipText(
      SlipOcrService.sampleThaiSlips.first['text']!,
    );
    expect(res.amount, 1485.50);
    expect(res.date, DateTime(2026, 12, 2));
    expect(res.note, contains('บิ๊กซี'));
  });

  test('CSV export includes header and transactions', () {
    final store = ExpenseStore();
    final csv = store.exportTransactionsCsv();
    expect(csv, contains('Date,Type,Scope,Category,Wallet,Member,Amount,Note'));
    expect(csv, contains('ค่าอาหาร'));
  });
}
