import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/models.dart';

/// Optional Firebase Cloud Sync adapter.
/// Activates automatically once `Firebase.initializeApp(...)` has been configured
/// via `flutterfire configure`.
class FirebaseSyncService {
  bool get isAvailable => Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseStorage get _storage => FirebaseStorage.instance;

  User? get currentAuthUser => isAvailable ? _auth.currentUser : null;

  Stream<List<ExpenseTransaction>> watchTransactions(String householdId) {
    return _db
        .collection('households')
        .doc(householdId)
        .collection('transactions')
        .orderBy('transaction_date', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => ExpenseTransaction.fromJson({
                    ...doc.data(),
                    'transaction_id': doc.id,
                    'household_id': householdId,
                  }))
              .toList(),
        );
  }

  Future<void> saveTransaction(ExpenseTransaction tx) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(tx.householdId)
        .collection('transactions')
        .doc(tx.transactionId)
        .set(tx.toJson());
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

  Future<void> saveBudget(Budget budget) async {
    if (!isAvailable) return;
    await _db
        .collection('households')
        .doc(budget.householdId)
        .collection('budgets')
        .doc(budget.budgetId)
        .set(budget.toJson());
  }

  Reference receiptStorageRef(
      String householdId, String userId, String fileName) {
    return _storage
        .ref()
        .child('households/$householdId/receipts/$userId/$fileName');
  }
}
