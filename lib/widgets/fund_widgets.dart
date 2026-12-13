import 'package:flutter/material.dart';

import '../services/expense_store.dart';
import '../theme/app_theme.dart';
import 'formatters.dart';

/// Dialog to set how much each member puts into the monthly central fund.
/// Returns true if saved.
Future<bool> showFundSetupDialog(
    BuildContext context, ExpenseStore store) async {
  final controllers = {
    for (final u in store.users)
      u.userId: TextEditingController(
        text: (store.fundContributions[u.userId] ?? 0) > 0
            ? store.fundContributions[u.userId]!.toStringAsFixed(0)
            : '',
      ),
  };
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('ตั้งงบค่าใช้จ่ายส่วนกลาง'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'แต่ละคนใส่เงินเข้ากองกลางเดือนละเท่าไหร่',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            for (final u in store.users)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: controllers[u.userId],
                  enabled: store.isAdmin || u.userId == store.currentUser.userId,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: u.name,
                    suffixText: 'บาท/เดือน',
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ยกเลิก')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('บันทึก'),
        ),
      ],
    ),
  );
  if (result == true) {
    final values = <String, double>{};
    controllers.forEach((id, c) {
      values[id] = double.tryParse(c.text.replaceAll(',', '').trim()) ?? 0;
    });
    // Members can only change their own value; keep others as they were.
    final merged = {...store.fundContributions};
    for (final e in values.entries) {
      if (store.isAdmin || e.key == store.currentUser.userId) {
        merged[e.key] = e.value;
      }
    }
    await store.setFundContributions(merged);
  }
  return result == true && store.isFundConfigured;
}

/// Dialog for editing the signed-in user's own profile.
Future<void> showProfileDialog(
    BuildContext context, ExpenseStore store) async {
  final me = store.currentUser;
  final name = TextEditingController(text: me.name);
  final phone = TextEditingController(text: me.phone);
  final bio = TextEditingController(text: me.bio);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('โปรไฟล์ของฉัน'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(
                  labelText: 'ชื่อที่แสดง', prefixIcon: Icon(Icons.badge_outlined)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              maxLength: 30,
              decoration: const InputDecoration(
                  labelText: 'เบอร์โทร', prefixIcon: Icon(Icons.phone_outlined)),
            ),
            TextField(
              controller: bio,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                  labelText: 'รายละเอียดเกี่ยวกับฉัน',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes_rounded)),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('อีเมล: ${me.email}',
                  style: const TextStyle(
                      fontSize: 12, color: AppTheme.textSecondary)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ยกเลิก')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('บันทึก')),
      ],
    ),
  );
  if (ok == true) {
    await store.updateMyProfile(
        name: name.text, phone: phone.text, bio: bio.text);
  }
}

/// Home-screen card summarising the monthly central fund.
class FundCard extends StatelessWidget {
  final ExpenseStore store;
  const FundCard({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    if (!store.isFundConfigured) {
      return Card(
        color: const Color(0xFFFFF7E6),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [
                Icon(Icons.savings_outlined, color: AppTheme.warningAmber),
                SizedBox(width: 8),
                Text('ยังไม่ได้ตั้งงบค่าใช้จ่ายส่วนกลาง',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 6),
              const Text(
                  'กรุณาตั้งก่อนว่าแต่ละคนใส่เงินกองกลางเดือนละเท่าไหร่',
                  style:
                      TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => showFundSetupDialog(context, store),
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('ตั้งงบส่วนกลาง'),
              ),
            ],
          ),
        ),
      );
    }
    final total = store.monthlyFundTotal;
    final spent = store.fundSpentForMonth(store.selectedMonth);
    final left = total - spent;
    final ratio = total <= 0 ? 0.0 : (spent / total).clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.savings_outlined, color: AppTheme.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('งบค่าใช้จ่ายส่วนกลางเดือนนี้',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () => showFundSetupDialog(context, store),
              ),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 10,
                color: left < 0 ? AppTheme.expenseRed : AppTheme.primary,
                backgroundColor: const Color(0xFFE2E8F0),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('ใช้ไป ${formatBaht(spent)}',
                    style: const TextStyle(fontSize: 13)),
                Text(
                  left >= 0
                      ? 'เหลือ ${formatBaht(left)}'
                      : 'เกิน ${formatBaht(-left)}',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: left < 0
                          ? AppTheme.expenseRed
                          : AppTheme.incomeGreen),
                ),
              ],
            ),
            const Divider(height: 20),
            Text('งบรวม ${formatBaht(total)} มาจาก',
                style: const TextStyle(
                    fontSize: 12, color: AppTheme.textSecondary)),
            const SizedBox(height: 4),
            for (final u in store.users)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(u.name),
                    Text(formatBaht(store.fundContributions[u.userId] ?? 0),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
