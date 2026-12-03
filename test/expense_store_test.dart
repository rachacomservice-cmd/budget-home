import 'package:budget_home/models/models.dart';
import 'package:budget_home/services/expense_store.dart';
import 'package:budget_home/services/slip_ocr_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Seeded store has บ้านแมวอ้วน, แอ้ & แน๊ท, wallets, categories, and alerts', () {
    final store = ExpenseStore();
    expect(store.household.name, 'บ้านแมวอ้วน');
    expect(store.household.currency, 'THB');
    expect(store.users.length, 2);
    expect(store.users.map((u) => u.name), containsAll(['แอ้', 'แน๊ท']));
    expect(store.isAdmin, isTrue);
    expect(store.wallets.length, 3);
    expect(store.activeAlerts, isNotEmpty);
  });

  test('RBAC: Member (แน๊ท) only sees shared and own personal transactions', () async {
    final store = ExpenseStore();
    // Admin (user_ae) has a personal transaction tx_8
    final aeTxs = store.visibleTransactions;
    expect(
      aeTxs.any((t) =>
          t.scope == TransactionScope.personal && t.userId == 'user_ae'),
      isTrue,
    );

    // Switch to Member (user_nat) -> should NOT see user_ae's personal tx
    await store.switchCurrentUser('user_nat');
    expect(store.isAdmin, isFalse);
    final natTxs = store.visibleTransactions;
    expect(
      natTxs.any((t) =>
          t.scope == TransactionScope.personal && t.userId == 'user_ae'),
      isFalse,
    );
  });

  test('Adding expense updates wallet balance and triggers 100% alert', () async {
    final store = ExpenseStore();
    final initialCash = store.walletById('w_cash')!.balance;

    // Cat food budget is 4,500, spent 3,850 -> adding 1,000 crosses 100%
    final alert = await store.addTransaction(
      amount: 1000,
      type: TransactionType.expense,
      walletId: 'w_cash',
      categoryId: 'cat_cat_food',
      scope: TransactionScope.shared,
      note: 'ซื้อทรายแมวเพิ่ม',
    );

    expect(store.walletById('w_cash')!.balance, initialCash - 1000);
    expect(alert, isNotNull);
    expect(alert!.alertLevel, BudgetAlertLevel.exceeded100);
  });

  test('Transfer updates source and destination wallet balances', () async {
    final store = ExpenseStore();
    final ttbBefore = store.walletById('w_ttb')!.balance;
    final cashBefore = store.walletById('w_cash')!.balance;

    await store.addTransaction(
      amount: 2000,
      type: TransactionType.transfer,
      walletId: 'w_ttb',
      toWalletId: 'w_cash',
      categoryId: 'cat_transfer',
      scope: TransactionScope.shared,
      note: 'กดเงินสดเข้ากองกลาง',
    );

    expect(store.walletById('w_ttb')!.balance, ttbBefore - 2000);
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

  test('CSV export includes header and บ้านแมวอ้วน categories', () {
    final store = ExpenseStore();
    final csv = store.exportTransactionsCsv();
    expect(csv, contains('Date,Type,Scope,Category,Wallet,Member,Amount,Note'));
    expect(csv, contains('ค่าผ่อนบ้าน TTB'));
    expect(csv, contains('ค่าอาหารแมว'));
  });
}
