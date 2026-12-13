import 'package:flutter/material.dart';

enum UserRole { admin, member }

enum WalletType { cash, bank, creditCard }

enum CategoryType { income, expense }

enum CategoryGroup { fixed, necessities, lifestyle, savings }

enum TransactionType { income, expense, transfer }

enum TransactionScope { shared, personal }

class Household {
  final String householdId;
  final String name;
  final String currency;
  final DateTime createdAt;

  const Household({
    required this.householdId,
    required this.name,
    this.currency = 'THB',
    required this.createdAt,
  });

  Household copyWith({String? name, String? currency}) => Household(
        householdId: householdId,
        name: name ?? this.name,
        currency: currency ?? this.currency,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'household_id': householdId,
        'name': name,
        'currency': currency,
        'created_at': createdAt.toIso8601String(),
      };

  factory Household.fromJson(Map<String, dynamic> json) => Household(
        householdId: json['household_id'] as String,
        name: json['name'] as String,
        currency: (json['currency'] as String?) ?? 'THB',
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class AppUser {
  final String userId;
  final String householdId;
  final String name;
  final String email;
  final UserRole role;
  final String phone;
  final String bio;

  const AppUser({
    required this.userId,
    required this.householdId,
    required this.name,
    required this.email,
    required this.role,
    this.phone = '',
    this.bio = '',
  });

  AppUser copyWith({String? name, String? phone, String? bio}) => AppUser(
        userId: userId,
        householdId: householdId,
        name: name ?? this.name,
        email: email,
        role: role,
        phone: phone ?? this.phone,
        bio: bio ?? this.bio,
      );

  bool get isAdmin => role == UserRole.admin;

  String get roleLabel => role == UserRole.admin ? 'Admin (หัวหน้าครอบครัว)' : 'Member (สมาชิก)';

  String get initials {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.characters.first.toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'household_id': householdId,
        'name': name,
        'email': email,
        'role': role.name,
        'phone': phone,
        'bio': bio,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        userId: json['user_id'] as String,
        householdId: json['household_id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        role: UserRole.values.firstWhere(
          (r) => r.name == json['role'],
          orElse: () => UserRole.member,
        ),
        phone: (json['phone'] as String?) ?? '',
        bio: (json['bio'] as String?) ?? '',
      );
}

class Wallet {
  final String walletId;
  final String householdId;
  final String name;
  final WalletType type;
  final double balance;

  const Wallet({
    required this.walletId,
    required this.householdId,
    required this.name,
    required this.type,
    required this.balance,
  });

  Wallet copyWith({String? name, WalletType? type, double? balance}) => Wallet(
        walletId: walletId,
        householdId: householdId,
        name: name ?? this.name,
        type: type ?? this.type,
        balance: balance ?? this.balance,
      );

  String get typeLabel {
    switch (type) {
      case WalletType.cash:
        return 'เงินสด';
      case WalletType.bank:
        return 'บัญชีธนาคาร';
      case WalletType.creditCard:
        return 'บัตรเครดิต';
    }
  }

  IconData get typeIcon {
    switch (type) {
      case WalletType.cash:
        return Icons.payments_outlined;
      case WalletType.bank:
        return Icons.account_balance_outlined;
      case WalletType.creditCard:
        return Icons.credit_card_outlined;
    }
  }

  Map<String, dynamic> toJson() => {
        'wallet_id': walletId,
        'household_id': householdId,
        'name': name,
        'type': type.name,
        'balance': balance,
      };

  factory Wallet.fromJson(Map<String, dynamic> json) => Wallet(
        walletId: json['wallet_id'] as String,
        householdId: json['household_id'] as String,
        name: json['name'] as String,
        type: WalletType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => WalletType.cash,
        ),
        balance: (json['balance'] as num).toDouble(),
      );
}

class ExpenseCategory {
  final String categoryId;
  final String householdId;
  final String name;
  final CategoryType type;
  final CategoryGroup group;
  final String iconKey;
  final int colorValue;

  const ExpenseCategory({
    required this.categoryId,
    required this.householdId,
    required this.name,
    required this.type,
    required this.group,
    required this.iconKey,
    required this.colorValue,
  });

  Color get color => Color(colorValue);

  IconData get icon => categoryIconFromKey(iconKey);

  String get groupLabel {
    switch (group) {
      case CategoryGroup.fixed:
        return 'ค่าใช้จ่ายคงที่';
      case CategoryGroup.necessities:
        return 'ของจำเป็น';
      case CategoryGroup.lifestyle:
        return 'ไลฟ์สไตล์';
      case CategoryGroup.savings:
        return 'ออมเงิน / ลงทุน';
    }
  }

  Map<String, dynamic> toJson() => {
        'category_id': categoryId,
        'household_id': householdId,
        'name': name,
        'type': type.name,
        'group': group.name,
        'icon': iconKey,
        'color': colorValue,
      };

  factory ExpenseCategory.fromJson(Map<String, dynamic> json) => ExpenseCategory(
        categoryId: json['category_id'] as String,
        householdId: json['household_id'] as String,
        name: json['name'] as String,
        type: CategoryType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => CategoryType.expense,
        ),
        group: CategoryGroup.values.firstWhere(
          (g) => g.name == json['group'],
          orElse: () => CategoryGroup.necessities,
        ),
        iconKey: (json['icon'] as String?) ?? 'category',
        colorValue: (json['color'] as num).toInt(),
      );
}

class ExpenseTransaction {
  final String transactionId;
  final String householdId;
  final String userId;
  final String walletId;
  final String? toWalletId;
  final String categoryId;
  final double amount;
  final TransactionType type;
  final TransactionScope scope;
  final String note;
  final String? receiptUrl;
  final DateTime transactionDate;
  final DateTime createdAt;

  const ExpenseTransaction({
    required this.transactionId,
    required this.householdId,
    required this.userId,
    required this.walletId,
    this.toWalletId,
    required this.categoryId,
    required this.amount,
    required this.type,
    required this.scope,
    this.note = '',
    this.receiptUrl,
    required this.transactionDate,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'transaction_id': transactionId,
        'household_id': householdId,
        'user_id': userId,
        'wallet_id': walletId,
        'to_wallet_id': toWalletId,
        'category_id': categoryId,
        'amount': amount,
        'type': type.name,
        'scope': scope.name,
        'note': note,
        'receipt_url': receiptUrl,
        'transaction_date': transactionDate.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
      };

  factory ExpenseTransaction.fromJson(Map<String, dynamic> json) =>
      ExpenseTransaction(
        transactionId: json['transaction_id'] as String,
        householdId: json['household_id'] as String,
        userId: json['user_id'] as String,
        walletId: json['wallet_id'] as String,
        toWalletId: json['to_wallet_id'] as String?,
        categoryId: json['category_id'] as String,
        amount: (json['amount'] as num).toDouble(),
        type: TransactionType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => TransactionType.expense,
        ),
        scope: TransactionScope.values.firstWhere(
          (s) => s.name == json['scope'],
          orElse: () => TransactionScope.shared,
        ),
        note: (json['note'] as String?) ?? '',
        receiptUrl: json['receipt_url'] as String?,
        transactionDate: DateTime.parse(json['transaction_date'] as String),
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class Budget {
  final String budgetId;
  final String householdId;
  final String categoryId;
  final String monthYear; // e.g. '2026-12'
  final double limitAmount;

  const Budget({
    required this.budgetId,
    required this.householdId,
    required this.categoryId,
    required this.monthYear,
    required this.limitAmount,
  });

  Budget copyWith({double? limitAmount}) => Budget(
        budgetId: budgetId,
        householdId: householdId,
        categoryId: categoryId,
        monthYear: monthYear,
        limitAmount: limitAmount ?? this.limitAmount,
      );

  Map<String, dynamic> toJson() => {
        'budget_id': budgetId,
        'household_id': householdId,
        'category_id': categoryId,
        'month_year': monthYear,
        'limit_amount': limitAmount,
      };

  factory Budget.fromJson(Map<String, dynamic> json) => Budget(
        budgetId: json['budget_id'] as String,
        householdId: json['household_id'] as String,
        categoryId: json['category_id'] as String,
        monthYear: json['month_year'] as String,
        limitAmount: (json['limit_amount'] as num).toDouble(),
      );
}

class RecurringBill {
  final String billId;
  final String householdId;
  final String title;
  final String categoryId;
  final String walletId;
  final double amount;
  final int dueDay;
  final bool isActive;
  final String? lastPaidMonth; // 'YYYY-MM'

  const RecurringBill({
    required this.billId,
    required this.householdId,
    required this.title,
    required this.categoryId,
    required this.walletId,
    required this.amount,
    required this.dueDay,
    this.isActive = true,
    this.lastPaidMonth,
  });

  RecurringBill copyWith({
    String? title,
    double? amount,
    int? dueDay,
    bool? isActive,
    String? lastPaidMonth,
  }) =>
      RecurringBill(
        billId: billId,
        householdId: householdId,
        title: title ?? this.title,
        categoryId: categoryId,
        walletId: walletId,
        amount: amount ?? this.amount,
        dueDay: dueDay ?? this.dueDay,
        isActive: isActive ?? this.isActive,
        lastPaidMonth: lastPaidMonth ?? this.lastPaidMonth,
      );

  Map<String, dynamic> toJson() => {
        'bill_id': billId,
        'household_id': householdId,
        'title': title,
        'category_id': categoryId,
        'wallet_id': walletId,
        'amount': amount,
        'due_day': dueDay,
        'is_active': isActive,
        'last_paid_month': lastPaidMonth,
      };

  factory RecurringBill.fromJson(Map<String, dynamic> json) => RecurringBill(
        billId: json['bill_id'] as String,
        householdId: json['household_id'] as String,
        title: json['title'] as String,
        categoryId: json['category_id'] as String,
        walletId: json['wallet_id'] as String,
        amount: (json['amount'] as num).toDouble(),
        dueDay: (json['due_day'] as num).toInt(),
        isActive: (json['is_active'] as bool?) ?? true,
        lastPaidMonth: json['last_paid_month'] as String?,
      );
}

enum BudgetAlertLevel { normal, warning80, exceeded100 }

class BudgetProgress {
  final Budget budget;
  final ExpenseCategory category;
  final double spentAmount;

  const BudgetProgress({
    required this.budget,
    required this.category,
    required this.spentAmount,
  });

  double get ratio =>
      budget.limitAmount <= 0 ? 0 : spentAmount / budget.limitAmount;

  double get remaining => budget.limitAmount - spentAmount;

  BudgetAlertLevel get alertLevel {
    if (ratio >= 1.0) return BudgetAlertLevel.exceeded100;
    if (ratio >= 0.8) return BudgetAlertLevel.warning80;
    return BudgetAlertLevel.normal;
  }
}

IconData categoryIconFromKey(String key) {
  switch (key) {
    case 'restaurant':
      return Icons.restaurant_rounded;
    case 'home':
      return Icons.home_rounded;
    case 'bolt':
      return Icons.bolt_rounded;
    case 'shopping_basket':
      return Icons.shopping_basket_rounded;
    case 'build':
      return Icons.build_rounded;
    case 'directions_car':
      return Icons.directions_car_rounded;
    case 'wifi':
      return Icons.wifi_rounded;
    case 'medical_services':
      return Icons.medical_services_rounded;
    case 'movie':
      return Icons.movie_rounded;
    case 'savings':
      return Icons.savings_rounded;
    case 'payments':
      return Icons.payments_rounded;
    case 'card_giftcard':
      return Icons.card_giftcard_rounded;
    case 'swap_horiz':
      return Icons.swap_horiz_rounded;
    case 'pets':
      return Icons.pets_rounded;
    default:
      return Icons.category_rounded;
  }
}

const Map<String, String> availableCategoryIcons = {
  'restaurant': 'อาหาร',
  'home': 'บ้าน / ผ่อนบ้าน',
  'pets': 'น้องแมว',
  'bolt': 'ค่าน้ำค่าไฟ',
  'shopping_basket': 'ของใช้ในบ้าน',
  'build': 'ซ่อมบำรุง',
  'directions_car': 'เดินทาง / น้ำมัน',
  'wifi': 'อินเทอร์เน็ต',
  'medical_services': 'สุขภาพ / หาหมอ',
  'movie': 'บันเทิง',
  'savings': 'ออมเงิน',
  'payments': 'เงินเดือน / รายรับ',
  'card_giftcard': 'โบนัส / ของขวัญ',
};
