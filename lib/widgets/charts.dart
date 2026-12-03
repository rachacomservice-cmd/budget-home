import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/expense_store.dart';
import '../theme/app_theme.dart';
import 'formatters.dart';

class ExpenseDonutChart extends StatelessWidget {
  final List<CategoryBreakdown> breakdowns;
  final double totalExpense;

  const ExpenseDonutChart({
    super.key,
    required this.breakdowns,
    required this.totalExpense,
  });

  @override
  Widget build(BuildContext context) {
    if (breakdowns.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: Text(
            'ยังไม่มีรายจ่ายในเดือนนี้',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      );
    }

    return Row(
      children: [
        SizedBox(
          width: 140,
          height: 140,
          child: CustomPaint(
            painter: _DonutPainter(breakdowns),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'รวมจ่าย',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  Text(
                    formatBaht(totalExpense),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: breakdowns.take(5).map((item) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: item.category.color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      '${item.percentage.toStringAsFixed(0)}%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<CategoryBreakdown> breakdowns;
  _DonutPainter(this.breakdowns);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;
    const strokeWidth = 22.0;

    var startAngle = -math.pi / 2;
    for (final item in breakdowns) {
      final sweepAngle = (item.percentage / 100) * 2 * math.pi;
      final paint = Paint()
        ..color = item.category.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        math.max(0.03, sweepAngle - 0.03),
        false,
        paint,
      );
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.breakdowns != breakdowns;
}

class SixMonthBarChart extends StatelessWidget {
  final List<MonthlySummary> summaries;

  const SixMonthBarChart({super.key, required this.summaries});

  @override
  Widget build(BuildContext context) {
    if (summaries.isEmpty) return const SizedBox.shrink();
    double maxVal = 1;
    for (final s in summaries) {
      if (s.income > maxVal) maxVal = s.income;
      if (s.expense > maxVal) maxVal = s.expense;
    }

    const shortMonths = [
      'ม.ค.',
      'ก.พ.',
      'มี.ค.',
      'เม.ย.',
      'พ.ค.',
      'มิ.ย.',
      'ก.ค.',
      'ส.ค.',
      'ก.ย.',
      'ต.ค.',
      'พ.ย.',
      'ธ.ค.',
    ];

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _LegendDot(color: AppTheme.primaryLight, label: 'รายรับ'),
            const SizedBox(width: 12),
            _LegendDot(color: const Color(0xFFF97316), label: 'รายจ่าย'),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 145,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: summaries.map((s) {
              final parts = s.monthYear.split('-');
              final monthNum = int.tryParse(parts.last) ?? 1;
              final label = shortMonths[(monthNum - 1).clamp(0, 11)];
              final incH = (s.income / maxVal) * 100;
              final expH = (s.expense / maxVal) * 100;

              return Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${(s.expense / 1000).toStringAsFixed(0)}k',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          width: 10,
                          height: math.max(4, incH),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryLight,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 10,
                          height: math.max(4, expH),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF97316),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class BudgetVsActualChart extends StatelessWidget {
  final List<BudgetProgress> progresses;

  const BudgetVsActualChart({super.key, required this.progresses});

  @override
  Widget build(BuildContext context) {
    if (progresses.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Text(
            'ยังไม่ได้ตั้งงบประมาณเดือนนี้',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      );
    }

    double maxVal = 1;
    for (final p in progresses) {
      if (p.budget.limitAmount > maxVal) maxVal = p.budget.limitAmount;
      if (p.spentAmount > maxVal) maxVal = p.spentAmount;
    }

    return Column(
      children: progresses.take(4).map((p) {
        final limitRatio = (p.budget.limitAmount / maxVal).clamp(0.0, 1.0);
        final spentRatio = (p.spentAmount / maxVal).clamp(0.0, 1.0);
        final spentColor = p.alertLevel == BudgetAlertLevel.exceeded100
            ? AppTheme.expenseRed
            : (p.alertLevel == BudgetAlertLevel.warning80
                ? AppTheme.warningAmber
                : AppTheme.primary);

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    p.category.name,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${formatBaht(p.spentAmount)} / ${formatBaht(p.budget.limitAmount)}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              LayoutBuilder(
                builder: (context, constraints) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 7,
                        width: constraints.maxWidth * limitRatio,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        height: 7,
                        width: constraints.maxWidth * spentRatio,
                        decoration: BoxDecoration(
                          color: spentColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}
