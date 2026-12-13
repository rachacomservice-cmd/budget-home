import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/models.dart';

class FirebaseSyncService {
  bool get isAvailable => Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseStorage get _storage => FirebaseStorage.instance;

  User? get currentAuthUser => isAvailable ? _auth.currentUser : null;

  Stream<User?> authStateChanges() {
    if (!isAvailable) return const Stream.empty();
    return _auth.authStateChanges();
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> signUp({
    required String email,
    required String password,
  }) {
    return _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() async {
    if (!isAvailable) return;
    await _auth.signOut();
  }

  String _walletTypeToDb(WalletType type) =>
      type == WalletType.creditCard ? 'credit_card' : type.name;

  Wallet _walletFromDoc(String householdId, String id, Map<String, dynamic> raw) {
    final data = Map<String, dynamic>.from(raw);
    if (data['type'] == 'credit_card') {
      data['type'] = WalletType.creditCard.name;
    }
    return Wallet.fromJson({
      ...data,
      'wallet_id': id,
      'household_id': householdId,
    });
  }

  /// Creates a new household (with caller as Admin + default บ้านแมวอ้วน categories/wallets)
  /// or joins an existing household as Member.
  Future<void> ensureHouseholdMember({
    required String householdId,
    required String householdName,
    required String uid,
    required String name,
    required String email,
    required bool createIfMissing,
    required List<Wallet> defaultWallets,
    required List<ExpenseCategory> defaultCategories,
  }) async {
    final hRef = _db.collection('households').doc(householdId);
    final hSnap = await hRef.get();

    if (!hSnap.exists) {
      if (!createIfMissing) {
        throw Exception('ไม่พบรหัสบ้าน "$householdId" กรุณาตรวจสอบอีกครั้ง');
      }
      // Step 1: Atomically create household + creator as admin
      final initBatch = _db.batch();
      initBatch.set(hRef, {
        'name': householdName,
        'currency': 'THB',
        'created_at': FieldValue.serverTimestamp(),
      });
      initBatch.set(hRef.collection('users').doc(uid), {
        'name': name,
        'email': email,
        'role': 'admin',
      });
      await initBatch.commit();

      // Step 2: Seed default wallets & categories now that caller is admin
      final seedBatch = _db.batch();
      for (final w in defaultWallets) {
        seedBatch.set(hRef.collection('wallets').doc(w.walletId), {
          'name': w.name,
          'type': _walletTypeToDb(w.type),
          'balance': w.balance,
        });
      }
      for (final c in defaultCategories) {
        seedBatch.set(hRef.collection('categories').doc(c.categoryId), {
          'name': c.name,
          'type': c.type.name,
          'group': c.group.name,
          'icon': c.iconKey,
          'color': c.colorValue,
        });
      }
      await seedBatch.commit();
    } else {
      final uRef = hRef.collection('users').doc(uid);
      final uSnap = await uRef.get();
      if (!uSnap.exists) {
        await uRef.set({
          'name': name,
          'email': email,
          'role': 'member',
        });
      }
    }
  }

  Stream<List<AppUser>> watchUsers(String householdId) {
    return _db
        .collection('households')
        .doc(householdId)
        .collection('users')
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => AppUser.fromJson({
                  ...d.data(),
                  'user_id': d.id,
                  'household_id': householdId,
                }))
            .toList());
  }

  Stream<List<Wallet>> watchWallets(String householdId) {
    return _db
        .collection('households')
        .doc(householdId)
        .collection('wallets')
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => _walletFromDoc(householdId, d.id, d.data()))
            .toList());
  }

  Stream<List<ExpenseCategory>> watchCategories(String householdId) {
    return _db
        .collection('households')
        .doc(householdId)
        .collection('categories')
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ExpenseCategory.fromJson({
                  ...d.data(),
                  'category_id': d.id,
                  'household_id': householdId,
                }))
            .toList());
  }

  Stream<List<ExpenseTransaction>> watchTransactions(String householdId) {
    return _db
        .collection('households')
        .doc(householdId)
        .collection('transactions')
        .orderBy('transaction_date', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) {
              final data = Map<String, dynamic>.from(d.data());
              if (data['transaction_date'] is Timestamp) {
                data['transaction_date'] =
                    (data['transaction_date'] as Timestamp)
                        .toDate()
                        .toIso8601String();
              }
              if (data['created_at'] is Timestamp) {
                data['created_at'] =
                    (data['created_at'] as Timestamp).toDate().toIso8601String();
              }
              return ExpenseTransaction.fromJson({
                ...data,
                'transaction_id': d.id,
                'household_id': householdId,
              });
            }).toList());
  }

  Stream<List<Budget>> watchBudgets(String householdId) {
    return _db
        .collection('households')
        .doc(householdId)
        .collection('budgets')
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => Budget.fromJson({
                  ...d.data(),
                  'budget_id': d.id,
                  'household_id': householdId,
                }))
            .toList());
  }

  Stream<List<RecurringBill>> watchRecurringBills(String householdId) {
    return _db
        .collection('households')
        .doc(householdId)
        .collection('recurring_bills')
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => RecurringBill.fromJson({
                  ...d.data(),
                  'bill_id': d.id,
                  'household_id': householdId,
                }))
            .toList());
  }

  Future<void> saveTransaction(ExpenseTransaction tx) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(tx.householdId)
        .collection('transactions')
        .doc(tx.transactionId)
        .set({
      'user_id': tx.userId,
      'wallet_id': tx.walletId,
      if (tx.toWalletId != null) 'to_wallet_id': tx.toWalletId,
      'category_id': tx.categoryId,
      'amount': tx.amount,
      'type': tx.type.name,
      'scope': tx.scope.name,
      'note': tx.note,
      if (tx.receiptUrl != null && tx.receiptUrl!.startsWith('http'))
        'receipt_url': tx.receiptUrl,
      'transaction_date': Timestamp.fromDate(tx.transactionDate),
      'created_at': Timestamp.fromDate(tx.createdAt),
    });
  }

  Future<void> deleteTransaction(
      String householdId, String transactionId) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(householdId)
        .collection('transactions')
        .doc(transactionId)
        .delete();
  }

  Future<void> updateWalletBalance(
      String householdId, String walletId, double balance) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(householdId)
        .collection('wallets')
        .doc(walletId)
        .update({'balance': balance});
  }

  Future<void> saveBudget(Budget budget) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(budget.householdId)
        .collection('budgets')
        .doc(budget.budgetId)
        .set({
      'category_id': budget.categoryId,
      'month_year': budget.monthYear,
      'limit_amount': budget.limitAmount,
    });
  }

  Future<void> saveCategory(ExpenseCategory cat) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(cat.householdId)
        .collection('categories')
        .doc(cat.categoryId)
        .set({
      'name': cat.name,
      'type': cat.type.name,
      'group': cat.group.name,
      'icon': cat.iconKey,
      'color': cat.colorValue,
    });
  }

  Future<void> deleteCategory(String householdId, String categoryId) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(householdId)
        .collection('categories')
        .doc(categoryId)
        .delete();
  }

  Future<void> saveWallet(Wallet wallet) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(wallet.householdId)
        .collection('wallets')
        .doc(wallet.walletId)
        .set({
      'name': wallet.name,
      'type': _walletTypeToDb(wallet.type),
      'balance': wallet.balance,
    });
  }

  Future<void> saveRecurringBill(RecurringBill bill) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(bill.householdId)
        .collection('recurring_bills')
        .doc(bill.billId)
        .set({
      'title': bill.title,
      'category_id': bill.categoryId,
      'wallet_id': bill.walletId,
      'amount': bill.amount,
      'due_day': bill.dueDay,
      'is_active': bill.isActive,
      if (bill.lastPaidMonth != null) 'last_paid_month': bill.lastPaidMonth,
    });
  }

  Future<void> markBillPaid(
      String householdId, String billId, String monthYear) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(householdId)
        .collection('recurring_bills')
        .doc(billId)
        .update({'last_paid_month': monthYear});
  }

  Future<void> saveUserProfile(
      String householdId, AppUser user) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(householdId)
        .collection('users')
        .doc(user.userId)
        .set({
      'name': user.name,
      'email': user.email,
      'role': user.role.name,
      'phone': user.phone,
      'bio': user.bio,
    });
  }

  Future<void> deleteUser(String householdId, String userId) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(householdId)
        .collection('users')
        .doc(userId)
        .delete();
  }

  Future<void> deleteWallet(String householdId, String walletId) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(householdId)
        .collection('wallets')
        .doc(walletId)
        .delete();
  }

  Future<void> deleteRecurringBill(String householdId, String billId) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(householdId)
        .collection('recurring_bills')
        .doc(billId)
        .delete();
  }

  Future<void> saveFundContribution(
      String householdId, String userId, double amount) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(householdId)
        .collection('fund_contributions')
        .doc(userId)
        .set({'amount': amount});
  }

  Stream<Map<String, double>> watchFund(String householdId) {
    return _db
        .collection('households')
        .doc(householdId)
        .collection('fund_contributions')
        .snapshots()
        .map((snap) => {
              for (final d in snap.docs)
                d.id: ((d.data()['amount'] as num?) ?? 0).toDouble(),
            });
  }

  Reference receiptStorageRef(
      String householdId, String userId, String fileName) {
    return _storage
        .ref()
        .child('households/$householdId/receipts/$userId/$fileName');
  }
}
