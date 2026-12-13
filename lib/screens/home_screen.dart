import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/expense_store.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/formatters.dart';
import '../widgets/fund_widgets.dart';
import '../widgets/summary_card.dart';
import '../widgets/transaction_tile.dart';

class HomeScreen extends StatefulWidget {
  final ExpenseStore store;
  final VoidCallback onSeeAllTransactions;
  final VoidCallback onOpenBudgets;

  const HomeScreen({
    super.key,
    required this.store,
    required this.onSeeAllTransactions,
    required this.onOpenBudgets,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _chartTab = 0; // 0: Donut, 1: 6 Months, 2: Budget vs Actual

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final summary = store.currentMonthSummary;
    final budgets = store.budgetProgressForMonth(store.selectedMonth);
    final alerts = store.activeAlerts;
    final breakdown = store.expenseBreakdownForMonth(store.selectedMonth);
    final recentTxs = store.currentMonthTransactions.take(5).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              store.household.name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Text(
              '${store.currentUser.name} • ${store.isAdmin ? "Admin" : "Member"}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          _MonthStepper(
            month: store.selectedMonth,
            onPrev: () => store.shiftMonth(-1),
            onNext: () => store.shiftMonth(1),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (alerts.isNotEmpty) ...[
            _SmartAlertBanner(
              alerts: alerts,
              onTap: widget.onOpenBudgets,
            ),
            const SizedBox(height: 14),
          ],
          FundCard(store: store),
          const SizedBox(height: 14),
          SummaryCard(
            summary: summary,
            totalWalletBalance: store.totalWalletBalance,
          ),
          const SizedBox(height: 14),
          _MemberBreakdownCard(
            users: store.users,
            memberTotals: store.memberExpenseTotalsForMonth(store.selectedMonth),
          ),
          const SizedBox(height: 18),
          _SectionHeader(
            title: 'งบประมาณหมวดสำคัญ',
            actionLabel: 'จัดการงบ',
            onAction: widget.onOpenBudgets,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: budgets.isEmpty
                  ? const Center(
                      child: Text(
                        'ยังไม่มีงบประมาณในเดือนนี้',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    )
                  : Column(
                      children: budgets.take(3).map((bp) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _BudgetProgressRow(progress: bp),
                        );
                      }).toList(),
                    ),
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(
            title: 'วิเคราะห์ค่าใช้จ่าย',
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 0, label: Text('สัดส่วน')),
                      ButtonSegment(value: 1, label: Text('6 เดือน')),
                      ButtonSegment(value: 2, label: Text('งบ vs จริง')),
                    ],
                    selected: {_chartTab},
                    onSelectionChanged: (v) =>
                        setState(() => _chartTab = v.first),
                  ),
                  const SizedBox(height: 16),
                  if (_chartTab == 0)
                    ExpenseDonutChart(
                      breakdowns: breakdown,
                      totalExpense: summary.expense,
                    )
                  else if (_chartTab == 1)
                    SixMonthBarChart(summaries: store.last6MonthsSummaries)
                  else
                    BudgetVsActualChart(progresses: budgets),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(
            title: 'รายการล่าสุด',
            actionLabel: 'ดูทั้งหมด',
            onAction: widget.onSeeAllTransactions,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: recentTxs.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          'ยังไม่มีรายการในเดือนนี้ กดปุ่ม + เพื่อบันทึก',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        for (int i = 0; i < recentTxs.length; i++) ...[
                          TransactionTile(
                            transaction: recentTxs[i],
                            store: store,
                            onDelete: () => store.deleteTransaction(
                              recentTxs[i].transactionId,
                            ),
                          ),
                          if (i < recentTxs.length - 1)
                            const Divider(height: 1, color: AppTheme.border),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthStepper extends StatelessWidget {
  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _MonthStepper({
    required this.month,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onPrev,
            icon: const Icon(Icons.chevron_left_rounded, size: 20),
            visualDensity: VisualDensity.compact,
            tooltip: 'เดือนก่อนหน้า',
          ),
          Text(
            formatThaiMonthYear(month),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          IconButton(
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded, size: 20),
            visualDensity: VisualDensity.compact,
            tooltip: 'เดือนถัดไป',
          ),
        ],
      ),
    );
  }
}

class _SmartAlertBanner extends StatelessWidget {
  final List<BudgetProgress> alerts;
  final VoidCallback onTap;

  const _SmartAlertBanner({required this.alerts, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasExceeded =
        alerts.any((a) => a.alertLevel == BudgetAlertLevel.exceeded100);
    final first = alerts.first;
    final pct = (first.ratio * 100).toStringAsFixed(0);
    final color = hasExceeded ? AppTheme.expenseRed : AppTheme.warningAmber;
    final bg = hasExceeded ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.notifications_active_rounded, color: color, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                alerts.length == 1
                    ? 'แจ้งเตือนงบ: "${first.category.name}" ใช้ไปแล้ว $pct% ของงบเดือนนี้'
                    : 'แจ้งเตือนงบ: มี ${alerts.length} หมวดที่ใช้ถึงเกณฑ์ 80%/100% แล้ว (เช่น ${first.category.name} $pct%)',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

class _BudgetProgressRow extends StatelessWidget {
  final BudgetProgress progress;
  const _BudgetProgressRow({required this.progress});

  @override
  Widget build(BuildContext context) {
    final pct = (progress.ratio * 100).clamp(0, 999).toStringAsFixed(0);
    final barColor = progress.alertLevel == BudgetAlertLevel.exceeded100
        ? AppTheme.expenseRed
        : (progress.alertLevel == BudgetAlertLevel.warning80
            ? AppTheme.warningAmber
            : progress.category.color);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(progress.category.icon,
                size: 18, color: progress.category.color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                progress.category.name,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ),
            Text(
              '${formatBaht(progress.spentAmount)} / ${formatBaht(progress.budget.limitAmount)} ($pct%)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: progress.alertLevel == BudgetAlertLevel.normal
                    ? AppTheme.textSecondary
                    : barColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: progress.ratio.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: const Color(0xFFE2E8F0),
            color: barColor,
          ),
        ),
      ],
    );
  }
}

class _MemberBreakdownCard extends StatelessWidget {
  final List<AppUser> users;
  final Map<String, double> memberTotals;

  const _MemberBreakdownCard({
    required this.users,
    required this.memberTotals,
  });

  @override
  Widget build(BuildContext context) {
    final total = memberTotals.values.fold<double>(0, (s, v) => s + v);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'สรุปยอดจ่ายแยกตามรายบุคคล',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Row(
              children: users.map((u) {
                final amt = memberTotals[u.userId] ?? 0;
                final pct = total > 0 ? (amt / total * 100).round() : 0;
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: AppTheme.primarySoft,
                              child: Text(
                                u.initials,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                u.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Text(
                              '$pct%',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          formatBaht(amt),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
