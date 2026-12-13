import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/expense_store.dart';
import '../theme/app_theme.dart';
import '../widgets/formatters.dart';

class BudgetBillsScreen extends StatelessWidget {
  final ExpenseStore store;

  const BudgetBillsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final budgets = store.budgetProgressForMonth(store.selectedMonth);
    final bills = store.recurringBills;
    final currentMY = store.selectedMonthYear;

    return Scaffold(
      appBar: AppBar(
        title: Text('งบประมาณ & บิล (${formatThaiMonthYear(store.selectedMonth)})'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'งบประมาณรายหมวดหมู่',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
              if (store.isAdmin)
                TextButton.icon(
                  onPressed: () => _showEditBudgetDialog(context, null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('ตั้งงบเพิ่ม'),
                )
              else
                const Chip(
                  avatar: Icon(Icons.lock_outline_rounded, size: 15),
                  label: Text('เฉพาะ Admin ตั้งงบ', style: TextStyle(fontSize: 11)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ...budgets.map((bp) {
            final pct = (bp.ratio * 100).toStringAsFixed(0);
            final statusColor = bp.alertLevel == BudgetAlertLevel.exceeded100
                ? AppTheme.expenseRed
                : (bp.alertLevel == BudgetAlertLevel.warning80
                    ? AppTheme.warningAmber
                    : AppTheme.primary);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: store.isAdmin
                      ? () => _showEditBudgetDialog(context, bp)
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor:
                                  bp.category.color.withValues(alpha: 0.14),
                              child: Icon(
                                bp.category.icon,
                                color: bp.category.color,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    bp.category.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  Text(
                                    'คงเหลือ ${formatBaht(bp.remaining)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: bp.remaining < 0
                                          ? AppTheme.expenseRed
                                          : AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                bp.alertLevel == BudgetAlertLevel.exceeded100
                                    ? 'เกินงบ ($pct%)'
                                    : (bp.alertLevel ==
                                            BudgetAlertLevel.warning80
                                        ? 'ใกล้เต็ม ($pct%)'
                                        : '$pct%'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: bp.ratio.clamp(0.0, 1.0),
                            minHeight: 8,
                            backgroundColor: const Color(0xFFE2E8F0),
                            color: statusColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'ใช้ไป ${formatBaht(bp.spentAmount)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            Text(
                              'เพดาน ${formatBaht(bp.budget.limitAmount)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'บิลประจำรายเดือน (Recurring Bills)',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
              if (store.isAdmin)
                TextButton.icon(
                  onPressed: () => _showAddBillDialog(context),
                  icon: const Icon(Icons.add_alarm_rounded, size: 18),
                  label: const Text('เพิ่มบิล'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ...bills.map((bill) {
            final isPaid = bill.lastPaidMonth == currentMY;
            final cat = store.categoryById(bill.categoryId);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        constraints: const BoxConstraints(minWidth: 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isPaid
                              ? const Color(0xFFDCFCE7)
                              : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${bill.dueDay}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: isPaid
                                    ? AppTheme.incomeGreen
                                    : AppTheme.warningAmber,
                              ),
                            ),
                            Text(
                              'ทุกเดือน',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: isPaid
                                    ? AppTheme.incomeGreen
                                    : AppTheme.warningAmber,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bill.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                            Text(
                              '${cat?.name ?? ''} • ${formatBaht(bill.amount)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (store.isAdmin)
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: AppTheme.expenseRed),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('ลบบิลประจำ'),
                                content: Text('ลบ "${bill.title}" ?'),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(ctx, false),
                                      child: const Text('ยกเลิก')),
                                  FilledButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text('ลบ')),
                                ],
                              ),
                            );
                            if (ok == true) {
                              await store.deleteRecurringBill(bill.billId);
                            }
                          },
                        ),
                      if (isPaid)
                        const Chip(
                          avatar: Icon(Icons.check_circle_rounded,
                              size: 16, color: AppTheme.incomeGreen),
                          label: Text('จ่ายแล้ว',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.incomeGreen)),
                        )
                      else
                        FilledButton.tonal(
                          onPressed: () async {
                            await store.payRecurringBill(bill);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'บันทึกการจ่าย "${bill.title}" เรียบร้อยแล้ว',
                                  ),
                                ),
                              );
                            }
                          },
                          child: const Text('จ่ายเลย'),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _showEditBudgetDialog(
      BuildContext context, BudgetProgress? existing) async {
    final expenseCats = store.categories
        .where((c) =>
            c.type == CategoryType.expense && c.categoryId != 'cat_transfer')
        .toList();
    String selectedCatId =
        existing?.category.categoryId ?? expenseCats.first.categoryId;
    final limitController = TextEditingController(
      text: existing != null
          ? existing.budget.limitAmount.toStringAsFixed(0)
          : '5000',
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing != null ? 'แก้ไขงบประมาณ' : 'ตั้งงบประมาณใหม่'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: selectedCatId,
              decoration: const InputDecoration(labelText: 'หมวดหมู่'),
              items: expenseCats
                  .map((c) => DropdownMenuItem(
                        value: c.categoryId,
                        child: Text(c.name),
                      ))
                  .toList(),
              onChanged: existing != null
                  ? null
                  : (v) {
                      if (v != null) selectedCatId = v;
                    },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: limitController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'วงเงินรายเดือน (บาท)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(limitController.text) ?? 0;
              await store.upsertBudget(
                categoryId: selectedCatId,
                monthYear: store.selectedMonthYear,
                limitAmount: amt,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('บันทึก'),
          ),
        ],
      ),
    );
    limitController.dispose();
  }

  Future<void> _showAddBillDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController(text: '1000');
    final dayCtrl = TextEditingController(text: '25');
    final expenseCats = store.categories
        .where((c) =>
            c.type == CategoryType.expense && c.categoryId != 'cat_transfer')
        .toList();
    String catId = expenseCats.first.categoryId;
    String walletId = store.wallets.first.walletId;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('เพิ่มบิลประจำรายเดือน'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'ชื่อบิล'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'ยอดเงิน (บาท)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: dayCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'ครบกำหนดวันที่ (1-31)'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: catId,
                decoration: const InputDecoration(labelText: 'หมวดหมู่'),
                items: expenseCats
                    .map((c) => DropdownMenuItem(
                        value: c.categoryId, child: Text(c.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) catId = v;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: walletId,
                decoration: const InputDecoration(labelText: 'จ่ายจากกระเป๋า'),
                items: store.wallets
                    .map((w) =>
                        DropdownMenuItem(value: w.walletId, child: Text(w.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) walletId = v;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(amountCtrl.text) ?? 0;
              final day = int.tryParse(dayCtrl.text) ?? 1;
              await store.addRecurringBill(
                title: titleCtrl.text,
                categoryId: catId,
                walletId: walletId,
                amount: amt,
                dueDay: day,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('เพิ่มบิล'),
          ),
        ],
      ),
    );
    titleCtrl.dispose();
    amountCtrl.dispose();
    dayCtrl.dispose();
  }
}
