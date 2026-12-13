import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import 'firebase_sync_service.dart';

class MonthlySummary {
  final String monthYear;
  final double income;
  final double expense;

  const MonthlySummary({
    required this.monthYear,
    required this.income,
    required this.expense,
  });

  double get balance => income - expense;
}

class CategoryBreakdown {
  final ExpenseCategory category;
  final double amount;
  final double percentage;

  const CategoryBreakdown({
    required this.category,
    required this.amount,
    required this.percentage,
  });
}

class ExpenseStore extends ChangeNotifier {
  static const _storageKey = 'budget_home_state_v2';
  static const _uuid = Uuid();

  late Household _household;
  late List<AppUser> _users;
  late String _currentUserId;
  late List<Wallet> _wallets;
  late List<ExpenseCategory> _categories;
  late List<ExpenseTransaction> _transactions;
  late List<Budget> _budgets;
  late List<RecurringBill> _recurringBills;
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  bool _initialized = false;

  FirebaseSyncService? _sync;
  final List<StreamSubscription<dynamic>> _subs = [];

  ExpenseStore() {
    _seedData();
  }

  bool get isInitialized => _initialized;
  bool get isCloudSynced => _sync != null && _sync!.isAvailable;
  Household get household => _household;
  List<AppUser> get users => List.unmodifiable(_users);
  AppUser get currentUser => _users.firstWhere(
        (u) => u.userId == _currentUserId,
        orElse: () => _users.first,
      );
  bool get isAdmin => currentUser.isAdmin;

  List<Wallet> get wallets => List.unmodifiable(_wallets);
  List<ExpenseCategory> get categories => List.unmodifiable(_categories);
  List<RecurringBill> get recurringBills => List.unmodifiable(_recurringBills);
  DateTime get selectedMonth => _selectedMonth;

  String get selectedMonthYear => formatMonthYear(_selectedMonth);

  static String formatMonthYear(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  /// RBAC-filtered transactions:
  /// Admin sees all household transactions.
  /// Member sees shared transactions + their own personal transactions.
  List<ExpenseTransaction> get visibleTransactions {
    final uid = _currentUserId;
    final list = _transactions.where((tx) {
      if (isAdmin) return true;
      return tx.scope == TransactionScope.shared || tx.userId == uid;
    }).toList();
    list.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
    return list;
  }

  List<ExpenseTransaction> transactionsForMonth(DateTime month) {
    final target = formatMonthYear(month);
    return visibleTransactions
        .where((tx) => formatMonthYear(tx.transactionDate) == target)
        .toList();
  }

  List<ExpenseTransaction> get currentMonthTransactions =>
      transactionsForMonth(_selectedMonth);

  MonthlySummary summaryForMonth(DateTime month) {
    final list = transactionsForMonth(month);
    double income = 0;
    double expense = 0;
    for (final tx in list) {
      if (tx.type == TransactionType.income) income += tx.amount;
      if (tx.type == TransactionType.expense) expense += tx.amount;
    }
    return MonthlySummary(
      monthYear: formatMonthYear(month),
      income: income,
      expense: expense,
    );
  }

  MonthlySummary get currentMonthSummary => summaryForMonth(_selectedMonth);

  Map<String, double> memberExpenseTotalsForMonth(DateTime month) {
    final map = <String, double>{for (final u in _users) u.userId: 0};
    for (final tx in transactionsForMonth(month)) {
      if (tx.type == TransactionType.expense) {
        map[tx.userId] = (map[tx.userId] ?? 0) + tx.amount;
      }
    }
    return map;
  }

  List<MonthlySummary> get last6MonthsSummaries {
    final result = <MonthlySummary>[];
    for (int i = 5; i >= 0; i--) {
      final m = DateTime(_selectedMonth.year, _selectedMonth.month - i);
      result.add(summaryForMonth(m));
    }
    return result;
  }

  List<CategoryBreakdown> expenseBreakdownForMonth(DateTime month) {
    final txs = transactionsForMonth(month)
        .where((t) => t.type == TransactionType.expense)
        .toList();
    final Map<String, double> byCat = {};
    double total = 0;
    for (final tx in txs) {
      byCat[tx.categoryId] = (byCat[tx.categoryId] ?? 0) + tx.amount;
      total += tx.amount;
    }
    if (total <= 0) return [];
    final breakdowns = <CategoryBreakdown>[];
    byCat.forEach((catId, amt) {
      final cat = categoryById(catId);
      if (cat != null) {
        breakdowns.add(
          CategoryBreakdown(
            category: cat,
            amount: amt,
            percentage: (amt / total) * 100,
          ),
        );
      }
    });
    breakdowns.sort((a, b) => b.amount.compareTo(a.amount));
    return breakdowns;
  }

  List<BudgetProgress> budgetProgressForMonth(DateTime month) {
    final my = formatMonthYear(month);
    final monthBudgets = _budgets.where((b) => b.monthYear == my).toList();
    // Fallback: if no budgets set for this exact month, copy/match from latest budgets per category
    final effectiveBudgets = monthBudgets.isNotEmpty
        ? monthBudgets
        : _latestBudgetsTemplateFor(my);

    final monthExpenses = transactionsForMonth(month)
        .where((t) => t.type == TransactionType.expense)
        .toList();

    final list = <BudgetProgress>[];
    for (final budget in effectiveBudgets) {
      final cat = categoryById(budget.categoryId);
      if (cat == null) continue;
      final spent = monthExpenses
          .where((t) => t.categoryId == budget.categoryId)
          .fold<double>(0, (sum, t) => sum + t.amount);
      list.add(BudgetProgress(budget: budget, category: cat, spentAmount: spent));
    }
    list.sort((a, b) => b.ratio.compareTo(a.ratio));
    return list;
  }

  List<Budget> _latestBudgetsTemplateFor(String monthYear) {
    final seen = <String, Budget>{};
    for (final b in _budgets) {
      seen[b.categoryId] = Budget(
        budgetId: '${b.categoryId}_$monthYear',
        householdId: _household.householdId,
        categoryId: b.categoryId,
        monthYear: monthYear,
        limitAmount: b.limitAmount,
      );
    }
    return seen.values.toList();
  }

  List<BudgetProgress> get activeAlerts => budgetProgressForMonth(_selectedMonth)
      .where((bp) => bp.alertLevel != BudgetAlertLevel.normal)
      .toList();

  double get totalWalletBalance =>
      _wallets.fold<double>(0, (sum, w) => sum + w.balance);

  AppUser? userById(String id) {
    for (final u in _users) {
      if (u.userId == id) return u;
    }
    return null;
  }

  Wallet? walletById(String id) {
    for (final w in _wallets) {
      if (w.walletId == id) return w;
    }
    return null;
  }

  ExpenseCategory? categoryById(String id) {
    for (final c in _categories) {
      if (c.categoryId == id) return c;
    }
    return null;
  }

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _household = Household.fromJson(map['household'] as Map<String, dynamic>);
        _users = (map['users'] as List)
            .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
            .toList();
        _currentUserId = map['current_user_id'] as String;
        _wallets = (map['wallets'] as List)
            .map((e) => Wallet.fromJson(e as Map<String, dynamic>))
            .toList();
        _categories = (map['categories'] as List)
            .map((e) => ExpenseCategory.fromJson(e as Map<String, dynamic>))
            .toList();
        _transactions = (map['transactions'] as List)
            .map((e) => ExpenseTransaction.fromJson(e as Map<String, dynamic>))
            .toList();
        _budgets = (map['budgets'] as List)
            .map((e) => Budget.fromJson(e as Map<String, dynamic>))
            .toList();
        _recurringBills = (map['recurring_bills'] as List)
            .map((e) => RecurringBill.fromJson(e as Map<String, dynamic>))
            .toList();
        final f = map['fund'];
        if (f is Map) {
          _fund = f.map((k, v) => MapEntry(k as String, (v as num).toDouble()));
        }
      }
    } catch (_) {
      // Keep seeded data if storage read fails
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = {
        'household': _household.toJson(),
        'users': _users.map((e) => e.toJson()).toList(),
        'current_user_id': _currentUserId,
        'wallets': _wallets.map((e) => e.toJson()).toList(),
        'categories': _categories.map((e) => e.toJson()).toList(),
        'transactions': _transactions.map((e) => e.toJson()).toList(),
        'budgets': _budgets.map((e) => e.toJson()).toList(),
        'recurring_bills': _recurringBills.map((e) => e.toJson()).toList(),
        'fund': _fund,
      };
      await prefs.setString(_storageKey, jsonEncode(data));
    } catch (_) {
      // Ignore storage errors in headless test environments
    }
  }

  void setSelectedMonth(DateTime month) {
    _selectedMonth = DateTime(month.year, month.month);
    notifyListeners();
  }

  void shiftMonth(int delta) {
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    notifyListeners();
  }

  Future<void> switchCurrentUser(String userId) async {
    if (_users.any((u) => u.userId == userId)) {
      _currentUserId = userId;
      notifyListeners();
      await _persist();
    }
  }

  Future<void> updateHouseholdName(String name) async {
    if (!isAdmin || name.trim().isEmpty) return;
    _household = _household.copyWith(name: name.trim());
    notifyListeners();
    await _persist();
  }

  Future<void> addMember({
    required String name,
    required String email,
    UserRole role = UserRole.member,
  }) async {
    if (!isAdmin) return;
    _users.add(
      AppUser(
        userId: 'user_${_uuid.v4().substring(0, 8)}',
        householdId: _household.householdId,
        name: name.trim(),
        email: email.trim(),
        role: role,
      ),
    );
    notifyListeners();
    await _persist();
  }

  Future<void> attachFirebase({
    required FirebaseSyncService sync,
    required String householdId,
    required String householdName,
    required String uid,
    required String userName,
    required String email,
    required bool createIfMissing,
  }) async {
    await detachFirebase();
    _fund = {};
    fundLoaded = false;
    _sync = sync;
    _currentUserId = uid;
    _household = Household(
      householdId: householdId,
      name: householdName,
      currency: 'THB',
      createdAt: DateTime.now(),
    );

    await sync.ensureHouseholdMember(
      householdId: householdId,
      householdName: householdName,
      uid: uid,
      name: userName,
      email: email,
      createIfMissing: createIfMissing,
      defaultWallets: _wallets,
      defaultCategories: _categories,
    );

    _subs.addAll([
      sync.watchUsers(householdId).listen((list) {
        if (list.isNotEmpty) {
          _users = list;
          notifyListeners();
        }
      }),
      sync.watchWallets(householdId).listen((list) {
        if (list.isNotEmpty) {
          _wallets = list;
          notifyListeners();
        }
      }),
      sync.watchCategories(householdId).listen((list) {
        if (list.isNotEmpty) {
          _categories = list;
          notifyListeners();
        }
      }),
      sync.watchTransactions(householdId).listen((list) {
        _transactions = list;
        notifyListeners();
      }),
      sync.watchBudgets(householdId).listen((list) {
        _budgets = list;
        notifyListeners();
      }),
      sync.watchFund(householdId).listen((map) {
        _fund = map;
        fundLoaded = true;
        notifyListeners();
      }),
      sync.watchRecurringBills(householdId).listen((list) {
        _recurringBills = list;
        notifyListeners();
      }),
    ]);
    notifyListeners();
  }

  Future<void> detachFirebase() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    _sync = null;
    notifyListeners();
  }


  // ---------------------------------------------------------------
  // Cloud helpers: never block the UI on network / permission errors.
  // Firestore queues writes offline, so awaiting them can hang forever.
  // ---------------------------------------------------------------
  Object? lastSyncError;

  void _bg(Future<void> Function() op) {
    try {
      op().catchError((Object e) {
        lastSyncError = e;
        notifyListeners();
      });
    } catch (e) {
      lastSyncError = e;
    }
  }

  void _syncWalletBalances(ExpenseTransaction tx) {
    for (final w in _wallets) {
      if (w.walletId == tx.walletId || w.walletId == tx.toWalletId) {
        _bg(() => _sync!
            .updateWalletBalance(_household.householdId, w.walletId, w.balance));
      }
    }
  }

  // ---------------------------------------------------------------
  // Central fund (งบค่าใช้จ่ายส่วนกลาง): monthly amount per member
  // ---------------------------------------------------------------
  Map<String, double> _fund = {};
  bool fundLoaded = false;

  Map<String, double> get fundContributions => Map.unmodifiable(_fund);
  double get monthlyFundTotal => _fund.values.fold(0.0, (a, b) => a + b);
  bool get isFundConfigured => monthlyFundTotal > 0;

  double fundSpentForMonth(DateTime month) {
    double total = 0;
    for (final tx in _transactions) {
      if (tx.type == TransactionType.expense &&
          tx.scope == TransactionScope.shared &&
          tx.transactionDate.year == month.year &&
          tx.transactionDate.month == month.month) {
        total += tx.amount;
      }
    }
    return total;
  }

  Future<void> setFundContributions(Map<String, double> values) async {
    _fund = {...values};
    notifyListeners();
    await _persist();
    if (isCloudSynced) {
      for (final e in values.entries) {
        _bg(() => _sync!
            .saveFundContribution(_household.householdId, e.key, e.value));
      }
    }
  }

  // ---------------------------------------------------------------
  // Profile & deletions
  // ---------------------------------------------------------------
  Future<void> updateMyProfile({
    required String name,
    required String phone,
    required String bio,
  }) async {
    if (name.trim().isEmpty) return;
    final idx = _users.indexWhere((u) => u.userId == _currentUserId);
    if (idx < 0) return;
    _users[idx] = _users[idx]
        .copyWith(name: name.trim(), phone: phone.trim(), bio: bio.trim());
    final updated = _users[idx];
    notifyListeners();
    await _persist();
    if (isCloudSynced) {
      _bg(() => _sync!.saveUserProfile(_household.householdId, updated));
    }
  }

  Future<void> removeMember(String userId) async {
    if (!isAdmin || userId == _currentUserId) return;
    _users.removeWhere((u) => u.userId == userId);
    _fund.remove(userId);
    notifyListeners();
    await _persist();
    if (isCloudSynced) {
      _bg(() => _sync!.deleteUser(_household.householdId, userId));
    }
  }

  Future<void> deleteWallet(String walletId) async {
    if (!isAdmin || _wallets.length <= 1) return;
    _wallets.removeWhere((w) => w.walletId == walletId);
    notifyListeners();
    await _persist();
    if (isCloudSynced) {
      _bg(() => _sync!.deleteWallet(_household.householdId, walletId));
    }
  }

  Future<void> deleteRecurringBill(String billId) async {
    if (!isAdmin) return;
    _recurringBills.removeWhere((b) => b.billId == billId);
    notifyListeners();
    await _persist();
    if (isCloudSynced) {
      _bg(() => _sync!.deleteRecurringBill(_household.householdId, billId));
    }
  }

  Future<void> deleteBudgetsForMonthCategory(
      String categoryId, String monthYear) async {
    // Budgets are removed when the category is deleted; kept for API symmetry.
  }

  /// Adds a transaction and returns any newly triggered budget alert (80% or 100%).
  Future<BudgetProgress?> addTransaction({
    required double amount,
    required TransactionType type,
    required String walletId,
    String? toWalletId,
    required String categoryId,
    required TransactionScope scope,
    String note = '',
    String? receiptUrl,
    DateTime? date,
  }) async {
    if (amount <= 0) return null;
    final txDate = date ?? DateTime.now();

    final tx = ExpenseTransaction(
      transactionId: 'tx_${_uuid.v4().substring(0, 8)}',
      householdId: _household.householdId,
      userId: _currentUserId,
      walletId: walletId,
      toWalletId: toWalletId,
      categoryId: categoryId,
      amount: amount,
      type: type,
      scope: scope,
      note: note.trim(),
      receiptUrl: receiptUrl,
      transactionDate: txDate,
      createdAt: DateTime.now(),
    );

    _transactions.insert(0, tx);
    _applyWalletDelta(tx, reverse: false);
    notifyListeners();
    await _persist();

    if (isCloudSynced) {
      _bg(() => _sync!.saveTransaction(tx));
      _syncWalletBalances(tx);
    }

    if (type == TransactionType.expense) {
      final progresses = budgetProgressForMonth(txDate);
      for (final bp in progresses) {
        if (bp.category.categoryId == categoryId &&
            bp.alertLevel != BudgetAlertLevel.normal) {
          return bp;
        }
      }
    }
    return null;
  }

  Future<void> deleteTransaction(String transactionId) async {
    final idx = _transactions.indexWhere((t) => t.transactionId == transactionId);
    if (idx < 0) return;
    final tx = _transactions[idx];
    if (!isAdmin && tx.userId != _currentUserId) return;

    _transactions.removeAt(idx);
    _applyWalletDelta(tx, reverse: true);
    notifyListeners();
    await _persist();

    if (isCloudSynced) {
      _bg(() => _sync!.deleteTransaction(_household.householdId, transactionId));
      _syncWalletBalances(tx);
    }
  }

  void _applyWalletDelta(ExpenseTransaction tx, {required bool reverse}) {
    final sign = reverse ? -1.0 : 1.0;
    for (int i = 0; i < _wallets.length; i++) {
      final w = _wallets[i];
      if (tx.type == TransactionType.income && w.walletId == tx.walletId) {
        _wallets[i] = w.copyWith(balance: w.balance + sign * tx.amount);
      } else if (tx.type == TransactionType.expense && w.walletId == tx.walletId) {
        _wallets[i] = w.copyWith(balance: w.balance - sign * tx.amount);
      } else if (tx.type == TransactionType.transfer) {
        if (w.walletId == tx.walletId) {
          _wallets[i] = w.copyWith(balance: w.balance - sign * tx.amount);
        } else if (w.walletId == tx.toWalletId) {
          _wallets[i] = w.copyWith(balance: w.balance + sign * tx.amount);
        }
      }
    }
  }

  Future<void> upsertBudget({
    required String categoryId,
    required String monthYear,
    required double limitAmount,
  }) async {
    if (!isAdmin) return;
    final idx = _budgets.indexWhere(
      (b) => b.categoryId == categoryId && b.monthYear == monthYear,
    );
    late Budget saved;
    if (idx >= 0) {
      saved = _budgets[idx].copyWith(limitAmount: limitAmount);
      _budgets[idx] = saved;
    } else {
      saved = Budget(
        budgetId: 'b_${_uuid.v4().substring(0, 8)}',
        householdId: _household.householdId,
        categoryId: categoryId,
        monthYear: monthYear,
        limitAmount: limitAmount,
      );
      _budgets.add(saved);
    }
    notifyListeners();
    await _persist();
    if (isCloudSynced) _bg(() => _sync!.saveBudget(saved));
  }

  Future<void> addCategory({
    required String name,
    required CategoryType type,
    required CategoryGroup group,
    required String iconKey,
    required int colorValue,
  }) async {
    if (!isAdmin || name.trim().isEmpty) return;
    final cat = ExpenseCategory(
      categoryId: 'cat_${_uuid.v4().substring(0, 8)}',
      householdId: _household.householdId,
      name: name.trim(),
      type: type,
      group: group,
      iconKey: iconKey,
      colorValue: colorValue,
    );
    _categories.add(cat);
    notifyListeners();
    await _persist();
    if (isCloudSynced) _bg(() => _sync!.saveCategory(cat));
  }

  Future<void> deleteCategory(String categoryId) async {
    if (!isAdmin) return;
    _categories.removeWhere((c) => c.categoryId == categoryId);
    _budgets.removeWhere((b) => b.categoryId == categoryId);
    notifyListeners();
    await _persist();
    if (isCloudSynced) {
      _bg(() => _sync!.deleteCategory(_household.householdId, categoryId));
    }
  }

  Future<void> addWallet({
    required String name,
    required WalletType type,
    required double initialBalance,
  }) async {
    if (!isAdmin || name.trim().isEmpty) return;
    final wallet = Wallet(
      walletId: 'w_${_uuid.v4().substring(0, 8)}',
      householdId: _household.householdId,
      name: name.trim(),
      type: type,
      balance: initialBalance,
    );
    _wallets.add(wallet);
    notifyListeners();
    await _persist();
    if (isCloudSynced) _bg(() => _sync!.saveWallet(wallet));
  }

  Future<void> addRecurringBill({
    required String title,
    required String categoryId,
    required String walletId,
    required double amount,
    required int dueDay,
  }) async {
    if (!isAdmin || title.trim().isEmpty || amount <= 0) return;
    final bill = RecurringBill(
      billId: 'bill_${_uuid.v4().substring(0, 8)}',
      householdId: _household.householdId,
      title: title.trim(),
      categoryId: categoryId,
      walletId: walletId,
      amount: amount,
      dueDay: dueDay.clamp(1, 31),
    );
    _recurringBills.add(bill);
    notifyListeners();
    await _persist();
    if (isCloudSynced) _bg(() => _sync!.saveRecurringBill(bill));
  }

  Future<BudgetProgress?> payRecurringBill(RecurringBill bill) async {
    final monthYear = formatMonthYear(_selectedMonth);
    final idx = _recurringBills.indexWhere((b) => b.billId == bill.billId);
    if (idx >= 0) {
      _recurringBills[idx] = _recurringBills[idx].copyWith(
        lastPaidMonth: monthYear,
      );
    }
    if (isCloudSynced) {
      _bg(() => _sync!.markBillPaid(_household.householdId, bill.billId, monthYear));
    }
    return addTransaction(
      amount: bill.amount,
      type: TransactionType.expense,
      walletId: bill.walletId,
      categoryId: bill.categoryId,
      scope: TransactionScope.shared,
      note: 'จ่ายบิลประจำ: ${bill.title}',
      date: DateTime(_selectedMonth.year, _selectedMonth.month,
          bill.dueDay.clamp(1, 28)),
    );
  }

  String exportTransactionsCsv() {
    final buffer = StringBuffer();
    buffer.writeln('Date,Type,Scope,Category,Wallet,Member,Amount,Note');
    final df = DateFormat('yyyy-MM-dd');
    for (final tx in visibleTransactions) {
      final cat = categoryById(tx.categoryId)?.name ?? tx.categoryId;
      final wallet = walletById(tx.walletId)?.name ?? tx.walletId;
      final user = userById(tx.userId)?.name ?? tx.userId;
      final escapedNote = '"${tx.note.replaceAll('"', '""')}"';
      buffer.writeln(
        '${df.format(tx.transactionDate)},${tx.type.name},${tx.scope.name},$cat,$wallet,$user,${tx.amount.toStringAsFixed(2)},$escapedNote',
      );
    }
    return buffer.toString();
  }

  Future<void> resetDemoData() async {
    _seedData();
    notifyListeners();
    await _persist();
  }

  void _seedData() {
    _fund = {};
    final now = DateTime.now();
    final hid = 'house_baan_maeow_uan';

    _household = Household(
      householdId: hid,
      name: 'บ้านแมวอ้วน',
      currency: 'THB',
      createdAt: DateTime(now.year, now.month - 6, 1),
    );

    _users = [
      AppUser(
        userId: 'user_ae',
        householdId: hid,
        name: 'แอ้',
        email: 'ae@baan-maeow-uan.th',
        role: UserRole.admin,
      ),
      AppUser(
        userId: 'user_nat',
        householdId: hid,
        name: 'แน๊ท',
        email: 'nat@baan-maeow-uan.th',
        role: UserRole.member,
      ),
    ];
    _currentUserId = 'user_ae';

    _wallets = [
      Wallet(
        walletId: 'w_cash',
        householdId: hid,
        name: 'เงินสดส่วนกลาง',
        type: WalletType.cash,
        balance: 8500,
      ),
      Wallet(
        walletId: 'w_ttb',
        householdId: hid,
        name: 'บัญชี TTB บ้านแมวอ้วน',
        type: WalletType.bank,
        balance: 64200,
      ),
      Wallet(
        walletId: 'w_cc',
        householdId: hid,
        name: 'บัตรเครดิต',
        type: WalletType.creditCard,
        balance: -4850,
      ),
    ];

    _categories = [
      ExpenseCategory(
        categoryId: 'cat_home_loan',
        householdId: hid,
        name: 'ค่าผ่อนบ้าน TTB',
        type: CategoryType.expense,
        group: CategoryGroup.fixed,
        iconKey: 'home',
        colorValue: 0xFF0F766E,
      ),
      ExpenseCategory(
        categoryId: 'cat_cat_food',
        householdId: hid,
        name: 'ค่าอาหารแมว',
        type: CategoryType.expense,
        group: CategoryGroup.necessities,
        iconKey: 'pets',
        colorValue: 0xFFEA580C,
      ),
      ExpenseCategory(
        categoryId: 'cat_cat_med',
        householdId: hid,
        name: 'ค่ายาแมว',
        type: CategoryType.expense,
        group: CategoryGroup.necessities,
        iconKey: 'medical_services',
        colorValue: 0xFFDB2777,
      ),
      ExpenseCategory(
        categoryId: 'cat_cat_vet',
        householdId: hid,
        name: 'ค่าพาแมวไปหาหมอ',
        type: CategoryType.expense,
        group: CategoryGroup.necessities,
        iconKey: 'pets',
        colorValue: 0xFF7C3AED,
      ),
      ExpenseCategory(
        categoryId: 'cat_fuel',
        householdId: hid,
        name: 'ค่าน้ำมันรถ',
        type: CategoryType.expense,
        group: CategoryGroup.necessities,
        iconKey: 'directions_car',
        colorValue: 0xFF0284C7,
      ),
      ExpenseCategory(
        categoryId: 'cat_food',
        householdId: hid,
        name: 'ค่าอาหารคน',
        type: CategoryType.expense,
        group: CategoryGroup.necessities,
        iconKey: 'restaurant',
        colorValue: 0xFFD97706,
      ),
      ExpenseCategory(
        categoryId: 'cat_utilities',
        householdId: hid,
        name: 'ค่าน้ำค่าไฟ',
        type: CategoryType.expense,
        group: CategoryGroup.fixed,
        iconKey: 'bolt',
        colorValue: 0xFFCA8A04,
      ),
      ExpenseCategory(
        categoryId: 'cat_supplies',
        householdId: hid,
        name: 'ของใช้ในบ้าน',
        type: CategoryType.expense,
        group: CategoryGroup.necessities,
        iconKey: 'shopping_basket',
        colorValue: 0xFF2563EB,
      ),
      ExpenseCategory(
        categoryId: 'cat_internet',
        householdId: hid,
        name: 'ค่าอินเทอร์เน็ต',
        type: CategoryType.expense,
        group: CategoryGroup.fixed,
        iconKey: 'wifi',
        colorValue: 0xFF475569,
      ),
      ExpenseCategory(
        categoryId: 'cat_salary',
        householdId: hid,
        name: 'เงินเดือน / กองกลาง',
        type: CategoryType.income,
        group: CategoryGroup.savings,
        iconKey: 'payments',
        colorValue: 0xFF16A34A,
      ),
      ExpenseCategory(
        categoryId: 'cat_transfer',
        householdId: hid,
        name: 'โอนย้ายบัญชี',
        type: CategoryType.expense,
        group: CategoryGroup.savings,
        iconKey: 'swap_horiz',
        colorValue: 0xFF2563EB,
      ),
    ];

    final currentMY = formatMonthYear(now);
    _budgets = [
      Budget(
        budgetId: 'b_home_loan',
        householdId: hid,
        categoryId: 'cat_home_loan',
        monthYear: currentMY,
        limitAmount: 18500,
      ),
      Budget(
        budgetId: 'b_cat_food',
        householdId: hid,
        categoryId: 'cat_cat_food',
        monthYear: currentMY,
        limitAmount: 4500,
      ),
      Budget(
        budgetId: 'b_cat_vet',
        householdId: hid,
        categoryId: 'cat_cat_vet',
        monthYear: currentMY,
        limitAmount: 3000,
      ),
      Budget(
        budgetId: 'b_fuel',
        householdId: hid,
        categoryId: 'cat_fuel',
        monthYear: currentMY,
        limitAmount: 4000,
      ),
      Budget(
        budgetId: 'b_utilities',
        householdId: hid,
        categoryId: 'cat_utilities',
        monthYear: currentMY,
        limitAmount: 3500,
      ),
    ];

    _recurringBills = [
      RecurringBill(
        billId: 'bill_loan_ttb',
        householdId: hid,
        title: 'ค่าผ่อนบ้าน TTB',
        categoryId: 'cat_home_loan',
        walletId: 'w_ttb',
        amount: 18500,
        dueDay: 5,
        lastPaidMonth: currentMY,
      ),
      RecurringBill(
        billId: 'bill_elec',
        householdId: hid,
        title: 'ค่าไฟฟ้า กฟน.',
        categoryId: 'cat_utilities',
        walletId: 'w_ttb',
        amount: 2150,
        dueDay: 15,
        lastPaidMonth: currentMY,
      ),
      RecurringBill(
        billId: 'bill_water',
        householdId: hid,
        title: 'ค่าน้ำประปา',
        categoryId: 'cat_utilities',
        walletId: 'w_ttb',
        amount: 320,
        dueDay: 18,
      ),
      RecurringBill(
        billId: 'bill_net',
        householdId: hid,
        title: 'ค่าเน็ตบ้าน',
        categoryId: 'cat_internet',
        walletId: 'w_cc',
        amount: 640,
        dueDay: 25,
      ),
    ];

    _transactions = [];
    final m0 = DateTime(now.year, now.month, 1);
    _transactions.addAll([
      ExpenseTransaction(
        transactionId: 'tx_1',
        householdId: hid,
        userId: 'user_ae',
        walletId: 'w_ttb',
        categoryId: 'cat_salary',
        amount: 35000,
        type: TransactionType.income,
        scope: TransactionScope.shared,
        note: 'เติมเงินกองกลางบ้านแมวอ้วน (แอ้)',
        transactionDate: m0,
        createdAt: m0,
      ),
      ExpenseTransaction(
        transactionId: 'tx_2',
        householdId: hid,
        userId: 'user_nat',
        walletId: 'w_ttb',
        categoryId: 'cat_salary',
        amount: 35000,
        type: TransactionType.income,
        scope: TransactionScope.shared,
        note: 'เติมเงินกองกลางบ้านแมวอ้วน (แน๊ท)',
        transactionDate: m0.add(const Duration(days: 1)),
        createdAt: m0,
      ),
      ExpenseTransaction(
        transactionId: 'tx_3',
        householdId: hid,
        userId: 'user_ae',
        walletId: 'w_ttb',
        categoryId: 'cat_home_loan',
        amount: 18500,
        type: TransactionType.expense,
        scope: TransactionScope.shared,
        note: 'จ่ายค่าผ่อนบ้าน TTB ประจำเดือน',
        transactionDate: DateTime(now.year, now.month, 2),
        createdAt: m0,
      ),
      ExpenseTransaction(
        transactionId: 'tx_4',
        householdId: hid,
        userId: 'user_nat',
        walletId: 'w_cc',
        categoryId: 'cat_cat_food',
        amount: 3850,
        type: TransactionType.expense,
        scope: TransactionScope.shared,
        note: 'อาหารเม็ด + อาหารเปียก + ทรายแมว',
        transactionDate: DateTime(now.year, now.month, 2),
        createdAt: m0,
      ),
      ExpenseTransaction(
        transactionId: 'tx_5',
        householdId: hid,
        userId: 'user_ae',
        walletId: 'w_cash',
        categoryId: 'cat_cat_med',
        amount: 950,
        type: TransactionType.expense,
        scope: TransactionScope.shared,
        note: 'ยาหยอดเห็บหมัด & วิตามินแมวอ้วน',
        transactionDate: DateTime(now.year, now.month, 3),
        createdAt: m0,
      ),
      ExpenseTransaction(
        transactionId: 'tx_6',
        householdId: hid,
        userId: 'user_nat',
        walletId: 'w_ttb',
        categoryId: 'cat_cat_vet',
        amount: 2650,
        type: TransactionType.expense,
        scope: TransactionScope.shared,
        note: 'พาน้องแมวไปหาหมอ ตรวจสุขภาพประจำปี',
        transactionDate: DateTime(now.year, now.month, 3),
        createdAt: m0,
      ),
      ExpenseTransaction(
        transactionId: 'tx_7',
        householdId: hid,
        userId: 'user_ae',
        walletId: 'w_cc',
        categoryId: 'cat_fuel',
        amount: 1800,
        type: TransactionType.expense,
        scope: TransactionScope.shared,
        note: 'เติมน้ำมันรถ E20 เต็มถัง',
        transactionDate: DateTime(now.year, now.month, 4),
        createdAt: m0,
      ),
      ExpenseTransaction(
        transactionId: 'tx_8',
        householdId: hid,
        userId: 'user_ae',
        walletId: 'w_cash',
        categoryId: 'cat_food',
        amount: 1200,
        type: TransactionType.expense,
        scope: TransactionScope.personal,
        note: 'ค่ากาแฟและขนมส่วนตัว (แอ้)',
        transactionDate: DateTime(now.year, now.month, 4),
        createdAt: m0,
      ),
    ]);

    // Seed previous 5 months for 6-month trend chart
    final prevExpenses = [28500.0, 31200.0, 29400.0, 33800.0, 30100.0];
    final prevIncomes = [65000.0, 68000.0, 65000.0, 70000.0, 70000.0];
    for (int i = 1; i <= 5; i++) {
      final pm = DateTime(now.year, now.month - i, 10);
      _transactions.add(
        ExpenseTransaction(
          transactionId: 'tx_prev_inc_$i',
          householdId: hid,
          userId: 'user_ae',
          walletId: 'w_ttb',
          categoryId: 'cat_salary',
          amount: prevIncomes[5 - i],
          type: TransactionType.income,
          scope: TransactionScope.shared,
          note: 'รายรับรวมกองกลางเดือน ${pm.month}/${pm.year}',
          transactionDate: pm,
          createdAt: pm,
        ),
      );
      _transactions.add(
        ExpenseTransaction(
          transactionId: 'tx_prev_exp_$i',
          householdId: hid,
          userId: 'user_nat',
          walletId: 'w_ttb',
          categoryId: 'cat_home_loan',
          amount: prevExpenses[5 - i],
          type: TransactionType.expense,
          scope: TransactionScope.shared,
          note: 'ค่าใช้จ่ายบ้านแมวอ้วนเดือน ${pm.month}/${pm.year}',
          transactionDate: pm.add(const Duration(days: 2)),
          createdAt: pm,
        ),
      );
    }
  }
}
