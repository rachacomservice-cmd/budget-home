import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/expense_store.dart';
import '../services/slip_ocr_service.dart';
import '../theme/app_theme.dart';
import '../widgets/calculator_keypad.dart';
import '../widgets/formatters.dart';
import '../widgets/fund_widgets.dart';

class AddTransactionSheet extends StatefulWidget {
  final ExpenseStore store;

  const AddTransactionSheet({super.key, required this.store});

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  TransactionType _type = TransactionType.expense;
  TransactionScope _scope = TransactionScope.shared;
  double _amount = 0;
  String? _selectedCategoryId;
  String? _selectedWalletId;
  String? _toWalletId;
  DateTime _selectedDate = DateTime.now();
  final TextEditingController _noteController = TextEditingController();
  String? _receiptLabel;

  @override
  void initState() {
    super.initState();
    final store = widget.store;
    _selectedWalletId =
        store.wallets.isNotEmpty ? store.wallets.first.walletId : null;
    if (store.wallets.length > 1) {
      _toWalletId = store.wallets[1].walletId;
    }
    _pickDefaultCategory();
  }

  void _pickDefaultCategory() {
    final cats = _filteredCategories;
    if (cats.isNotEmpty) {
      _selectedCategoryId = cats.first.categoryId;
    }
  }

  List<ExpenseCategory> get _filteredCategories {
    if (_type == TransactionType.income) {
      return widget.store.categories
          .where((c) => c.type == CategoryType.income)
          .toList();
    }
    if (_type == TransactionType.transfer) {
      return widget.store.categories
          .where((c) => c.categoryId == 'cat_transfer')
          .toList();
    }
    return widget.store.categories
        .where(
          (c) =>
              c.type == CategoryType.expense && c.categoryId != 'cat_transfer',
        )
        .toList();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _openSlipOcrDialog() async {
    final ocrTextController = TextEditingController();
    final result = await showDialog<SlipOcrResult>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('อ่านสลิปโอนเงิน (OCR)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'เลือกตัวอย่างสลิปธนาคารไทย หรือวางข้อความจากสลิปเพื่อดึงยอดเงินและวันที่อัตโนมัติ:',
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: SlipOcrService.sampleThaiSlips.map((sample) {
                  return ActionChip(
                    label: Text(sample['title']!,
                        style: const TextStyle(fontSize: 11.5)),
                    onPressed: () {
                      ocrTextController.text = sample['text']!;
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ocrTextController,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: 'วางข้อความสลิปที่นี่...',
                ),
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
            onPressed: () {
              final parsed =
                  SlipOcrService.parseSlipText(ocrTextController.text);
              Navigator.pop(ctx, parsed);
            },
            child: const Text('ดึงข้อมูลสลิป'),
          ),
        ],
      ),
    );
    ocrTextController.dispose();

    if (result != null && mounted) {
      setState(() {
        if (result.amount != null && result.amount! > 0) {
          _amount = result.amount!;
        }
        if (result.date != null) {
          _selectedDate = result.date!;
        }
        if (result.note != null && result.note!.isNotEmpty) {
          _noteController.text = result.note!;
        }
        _receiptLabel = 'แนบสลิป OCR (${formatShortDate(_selectedDate)})';
      });
    }
  }

  Future<void> _save() async {
    if (_amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณาระบุจำนวนเงินมากกว่า 0 บาท')),
      );
      return;
    }
    if (_selectedWalletId == null) return;
    final categoryId = _selectedCategoryId ??
        (_filteredCategories.isNotEmpty
            ? _filteredCategories.first.categoryId
            : 'cat_food');

    // Shared expenses need the central fund to be set up first.
    if (_type == TransactionType.expense &&
        _scope == TransactionScope.shared &&
        !widget.store.isFundConfigured) {
      final ok = await showFundSetupDialog(context, widget.store);
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('กรุณาตั้งงบค่าใช้จ่ายส่วนกลางก่อนบันทึกรายการส่วนกลาง')),
        );
        return;
      }
      if (!mounted) return;
    }

    // Close the sheet right away; saving continues in the background.
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final savedAmount = _amount;
    final pending = widget.store.addTransaction(
      amount: _amount,
      type: _type,
      walletId: _selectedWalletId!,
      toWalletId: _type == TransactionType.transfer ? _toWalletId : null,
      categoryId: categoryId,
      scope: _scope,
      note: _noteController.text,
      receiptUrl: _receiptLabel,
      date: _selectedDate,
    );
    navigator.pop();
    final alert = await pending;

    if (alert != null) {
      final pct = (alert.ratio * 100).toStringAsFixed(0);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: alert.alertLevel == BudgetAlertLevel.exceeded100
              ? AppTheme.expenseRed
              : AppTheme.warningAmber,
          content: Text(
            'แจ้งเตือนงบ "${alert.category.name}" ใช้ไปแล้ว $pct% (${formatBaht(alert.spentAmount)} / ${formatBaht(alert.budget.limitAmount)})',
          ),
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text('บันทึกรายการ ${formatBaht(savedAmount)} เรียบร้อยแล้ว'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = _filteredCategories;
    final wallets = widget.store.wallets;

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.65,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppTheme.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'บันทึกรายการด่วน',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _openSlipOcrDialog,
                      icon: const Icon(Icons.document_scanner_outlined,
                          size: 18),
                      label: Text(
                        _receiptLabel != null ? 'แนบสลิปแล้ว' : 'สแกนสลิป OCR',
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  children: [
                    SegmentedButton<TransactionType>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: TransactionType.expense,
                          label: Text('รายจ่าย'),
                        ),
                        ButtonSegment(
                          value: TransactionType.income,
                          label: Text('รายรับ'),
                        ),
                        ButtonSegment(
                          value: TransactionType.transfer,
                          label: Text('โอนย้าย'),
                        ),
                      ],
                      selected: {_type},
                      onSelectionChanged: (val) {
                        setState(() {
                          _type = val.first;
                          _pickDefaultCategory();
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    CalculatorKeypad(
                      initialAmount: _amount,
                      onChanged: (val) => _amount = val,
                    ),
                    const SizedBox(height: 10),
                    // Scope + Date row
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text('ส่วนกลาง'),
                          selected: _scope == TransactionScope.shared,
                          onSelected: (_) =>
                              setState(() => _scope = TransactionScope.shared),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('ส่วนตัว'),
                          selected: _scope == TransactionScope.personal,
                          onSelected: (_) => setState(
                              () => _scope = TransactionScope.personal),
                        ),
                        const Spacer(),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              setState(() => _selectedDate = picked);
                            }
                          },
                          icon: const Icon(Icons.calendar_today_rounded,
                              size: 15),
                          label: Text(formatShortDate(_selectedDate)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_type != TransactionType.transfer) ...[
                      const Text(
                        'เลือกหมวดหมู่',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: cats.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1.0,
                        ),
                        itemBuilder: (ctx, i) {
                          final cat = cats[i];
                          final selected = cat.categoryId == _selectedCategoryId;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(
                                () => _selectedCategoryId = cat.categoryId),
                            child: Container(
                              decoration: BoxDecoration(
                                color: selected
                                    ? cat.color.withValues(alpha: 0.14)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color:
                                      selected ? cat.color : AppTheme.border,
                                  width: selected ? 1.8 : 1,
                                ),
                              ),
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(cat.icon, color: cat.color, size: 22),
                                  const SizedBox(height: 4),
                                  Text(
                                    cat.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                    ],
                    DropdownButtonFormField<String>(
                      initialValue: _selectedWalletId,
                      decoration: InputDecoration(
                        labelText: _type == TransactionType.transfer
                            ? 'จากกระเป๋าเงิน'
                            : 'กระเป๋าเงิน / ช่องทางจ่าย',
                      ),
                      items: wallets
                          .map((w) => DropdownMenuItem(
                                value: w.walletId,
                                child: Text('${w.name} (${w.typeLabel})'),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedWalletId = v),
                    ),
                    if (_type == TransactionType.transfer) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: _toWalletId,
                        decoration: const InputDecoration(
                          labelText: 'ไปยังกระเป๋าเงิน',
                        ),
                        items: wallets
                            .map((w) => DropdownMenuItem(
                                  value: w.walletId,
                                  child: Text('${w.name} (${w.typeLabel})'),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _toWalletId = v),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: _noteController,
                      decoration: const InputDecoration(
                        labelText: 'หมายเหตุ (ไม่บังคับ)',
                        hintText: 'เช่น ซื้อกับข้าวตลาดเย็น, ค่าไฟเดือนนี้',
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('save_transaction_button'),
                      onPressed: _save,
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: const Text('บันทึกรายการ'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
