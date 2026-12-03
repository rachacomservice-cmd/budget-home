import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/expense_store.dart';
import '../theme/app_theme.dart';
import 'formatters.dart';

class TransactionTile extends StatelessWidget {
  final ExpenseTransaction transaction;
  final ExpenseStore store;
  final VoidCallback? onDelete;

  const TransactionTile({
    super.key,
    required this.transaction,
    required this.store,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cat = store.categoryById(transaction.categoryId);
    final wallet = store.walletById(transaction.walletId);
    final toWallet = transaction.toWalletId != null
        ? store.walletById(transaction.toWalletId!)
        : null;
    final member = store.userById(transaction.userId);

    final isIncome = transaction.type == TransactionType.income;
    final isTransfer = transaction.type == TransactionType.transfer;

    final amountColor = isIncome
        ? AppTheme.incomeGreen
        : (isTransfer ? AppTheme.transferBlue : AppTheme.expenseRed);
    final sign = isIncome ? '+' : (isTransfer ? '' : '-');

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _showDetail(context, cat, wallet, toWallet, member),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: (cat?.color ?? AppTheme.primary).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                cat?.icon ?? Icons.receipt_long_rounded,
                color: cat?.color ?? AppTheme.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          transaction.note.isNotEmpty
                              ? transaction.note
                              : (cat?.name ?? 'รายการ'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ScopeBadge(scope: transaction.scope),
                      if (transaction.receiptUrl != null) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.receipt_outlined,
                          size: 14,
                          color: AppTheme.textSecondary,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isTransfer && toWallet != null
                        ? '${wallet?.name ?? ''} → ${toWallet.name} • ${member?.name ?? ''} • ${formatShortDate(transaction.transactionDate)}'
                        : '${cat?.name ?? ''} • ${wallet?.name ?? ''} • ${member?.name ?? ''} • ${formatShortDate(transaction.transactionDate)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$sign${formatBaht(transaction.amount)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: amountColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetail(
    BuildContext context,
    ExpenseCategory? cat,
    Wallet? wallet,
    Wallet? toWallet,
    AppUser? member,
  ) {
    final canDelete =
        store.isAdmin || transaction.userId == store.currentUser.userId;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      (cat?.color ?? AppTheme.primary).withValues(alpha: 0.14),
                  child: Icon(
                    cat?.icon ?? Icons.receipt_long_rounded,
                    color: cat?.color ?? AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cat?.name ?? 'รายการ',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        formatShortDate(transaction.transactionDate),
                        style: const TextStyle(color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatBaht(transaction.amount, showDecimal: true),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            _DetailRow('ผู้บันทึก', member?.name ?? '-'),
            _DetailRow(
              'ขอบเขต',
              transaction.scope == TransactionScope.shared
                  ? 'ค่าใช้จ่ายส่วนกลางบ้าน'
                  : 'ค่าใช้จ่ายส่วนตัว',
            ),
            _DetailRow(
              'กระเป๋าเงิน',
              toWallet != null
                  ? '${wallet?.name ?? ''} → ${toWallet.name}'
                  : (wallet?.name ?? '-'),
            ),
            if (transaction.note.isNotEmpty)
              _DetailRow('หมายเหตุ', transaction.note),
            if (transaction.receiptUrl != null)
              _DetailRow('หลักฐานสลิป', transaction.receiptUrl!),
            if (canDelete && onDelete != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.expenseRed,
                    side: const BorderSide(color: AppTheme.expenseRed),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    onDelete!();
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('ลบรายการนี้'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScopeBadge extends StatelessWidget {
  final TransactionScope scope;
  const _ScopeBadge({required this.scope});

  @override
  Widget build(BuildContext context) {
    final isShared = scope == TransactionScope.shared;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isShared ? AppTheme.primarySoft : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        isShared ? 'ส่วนกลาง' : 'ส่วนตัว',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: isShared ? AppTheme.primary : AppTheme.textSecondary,
        ),
      ),
    );
  }
}
