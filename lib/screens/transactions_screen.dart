import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/expense_store.dart';
import '../theme/app_theme.dart';
import '../widgets/formatters.dart';
import '../widgets/transaction_tile.dart';

class TransactionsScreen extends StatefulWidget {
  final ExpenseStore store;

  const TransactionsScreen({super.key, required this.store});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  bool _calendarMode = false;
  String _searchQuery = '';
  String? _filterUserId;
  String? _filterWalletId;
  TransactionScope? _filterScope;
  TransactionType? _filterType;
  int? _selectedDay;

  List<ExpenseTransaction> get _filtered {
    return widget.store.currentMonthTransactions.where((tx) {
      if (_filterUserId != null && tx.userId != _filterUserId) return false;
      if (_filterWalletId != null && tx.walletId != _filterWalletId) {
        return false;
      }
      if (_filterScope != null && tx.scope != _filterScope) return false;
      if (_filterType != null && tx.type != _filterType) return false;
      if (_calendarMode &&
          _selectedDay != null &&
          tx.transactionDate.day != _selectedDay) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final catName =
            widget.store.categoryById(tx.categoryId)?.name.toLowerCase() ?? '';
        final note = tx.note.toLowerCase();
        if (!catName.contains(q) && !note.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final txs = _filtered;

    return Scaffold(
      appBar: AppBar(
        title: Text('ประวัติรายการ (${formatThaiMonthYear(store.selectedMonth)})'),
        actions: [
          IconButton(
            tooltip: _calendarMode ? 'สลับเป็นรายการ' : 'สลับเป็นปฏิทิน',
            icon: Icon(
              _calendarMode
                  ? Icons.view_list_rounded
                  : Icons.calendar_month_rounded,
            ),
            onPressed: () {
              setState(() {
                _calendarMode = !_calendarMode;
                if (!_calendarMode) _selectedDay = null;
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'ค้นหาตามหมวดหมู่หรือหมายเหตุ...',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterChipItem(
                  label: _filterUserId == null
                      ? 'สมาชิก: ทั้งหมด'
                      : 'สมาชิก: ${store.userById(_filterUserId!)?.name ?? ''}',
                  selected: _filterUserId != null,
                  onTap: () => _pickMember(store),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: _filterWalletId == null
                      ? 'กระเป๋า: ทั้งหมด'
                      : 'กระเป๋า: ${store.walletById(_filterWalletId!)?.name ?? ''}',
                  selected: _filterWalletId != null,
                  onTap: () => _pickWallet(store),
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: _filterScope == null
                      ? 'ขอบเขต: ทั้งหมด'
                      : (_filterScope == TransactionScope.shared
                          ? 'ส่วนกลาง'
                          : 'ส่วนตัว'),
                  selected: _filterScope != null,
                  onTap: () {
                    setState(() {
                      if (_filterScope == null) {
                        _filterScope = TransactionScope.shared;
                      } else if (_filterScope == TransactionScope.shared) {
                        _filterScope = TransactionScope.personal;
                      } else {
                        _filterScope = null;
                      }
                    });
                  },
                ),
                const SizedBox(width: 8),
                _FilterChipItem(
                  label: _filterType == null
                      ? 'ประเภท: ทั้งหมด'
                      : (_filterType == TransactionType.expense
                          ? 'รายจ่าย'
                          : (_filterType == TransactionType.income
                              ? 'รายรับ'
                              : 'โอนย้าย')),
                  selected: _filterType != null,
                  onTap: () {
                    setState(() {
                      if (_filterType == null) {
                        _filterType = TransactionType.expense;
                      } else if (_filterType == TransactionType.expense) {
                        _filterType = TransactionType.income;
                      } else if (_filterType == TransactionType.income) {
                        _filterType = TransactionType.transfer;
                      } else {
                        _filterType = null;
                      }
                    });
                  },
                ),
                if (_filterUserId != null ||
                    _filterWalletId != null ||
                    _filterScope != null ||
                    _filterType != null) ...[
                  const SizedBox(width: 8),
                  ActionChip(
                    label: const Text('ล้างตัวกรอง'),
                    onPressed: () {
                      setState(() {
                        _filterUserId = null;
                        _filterWalletId = null;
                        _filterScope = null;
                        _filterType = null;
                      });
                    },
                  ),
                ],
              ],
            ),
          ),
          if (_calendarMode) _buildCalendarGrid(store),
          Expanded(
            child: txs.isEmpty
                ? const Center(
                    child: Text(
                      'ไม่พบรายการที่ตรงกับเงื่อนไข',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: txs.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: AppTheme.border),
                    itemBuilder: (ctx, i) {
                      final tx = txs[i];
                      return TransactionTile(
                        transaction: tx,
                        store: store,
                        onDelete: () => store.deleteTransaction(tx.transactionId),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarGrid(ExpenseStore store) {
    final month = store.selectedMonth;
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final firstWeekday = DateTime(month.year, month.month, 1).weekday; // 1=Mon
    final leadingEmpty = firstWeekday % 7; // Sunday = 0

    final Map<int, double> dailyExpense = {};
    for (final tx in store.currentMonthTransactions) {
      if (tx.type == TransactionType.expense) {
        final d = tx.transactionDate.day;
        dailyExpense[d] = (dailyExpense[d] ?? 0) + tx.amount;
      }
    }

    const dayHeaders = ['อา', 'จ', 'อ', 'พ', 'พฤ', 'ศ', 'ส'];

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: dayHeaders
                  .map((h) => Expanded(
                        child: Center(
                          child: Text(
                            h,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 6),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: leadingEmpty + daysInMonth,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 1.05,
              ),
              itemBuilder: (ctx, index) {
                if (index < leadingEmpty) return const SizedBox.shrink();
                final day = index - leadingEmpty + 1;
                final spent = dailyExpense[day] ?? 0;
                final isSelected = _selectedDay == day;

                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    setState(() {
                      _selectedDay = isSelected ? null : day;
                    });
                  },
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppTheme.primary
                          : (spent > 0
                              ? const Color(0xFFFFF7ED)
                              : Colors.transparent),
                      borderRadius: BorderRadius.circular(10),
                      border: isSelected
                          ? null
                          : Border.all(color: Colors.transparent),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : AppTheme.textPrimary,
                          ),
                        ),
                        if (spent > 0)
                          Text(
                            spent >= 1000
                                ? '${(spent / 1000).toStringAsFixed(1)}k'
                                : spent.toStringAsFixed(0),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? Colors.white70
                                  : AppTheme.expenseRed,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickMember(ExpenseStore store) async {
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: const Text('สมาชิกทั้งหมด'),
            onTap: () => Navigator.pop(ctx, '__all__'),
          ),
          ...store.users.map(
            (u) => ListTile(
              title: Text(u.name),
              subtitle: Text(u.roleLabel),
              onTap: () => Navigator.pop(ctx, u.userId),
            ),
          ),
        ],
      ),
    );
    if (chosen != null) {
      setState(() => _filterUserId = chosen == '__all__' ? null : chosen);
    }
  }

  Future<void> _pickWallet(ExpenseStore store) async {
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: const Text('กระเป๋าเงินทั้งหมด'),
            onTap: () => Navigator.pop(ctx, '__all__'),
          ),
          ...store.wallets.map(
            (w) => ListTile(
              leading: Icon(w.typeIcon),
              title: Text(w.name),
              onTap: () => Navigator.pop(ctx, w.walletId),
            ),
          ),
        ],
      ),
    );
    if (chosen != null) {
      setState(() => _filterWalletId = chosen == '__all__' ? null : chosen);
    }
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
    );
  }
}
