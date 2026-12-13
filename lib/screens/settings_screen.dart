import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../services/expense_store.dart';
import '../theme/app_theme.dart';
import '../widgets/formatters.dart';
import '../widgets/fund_widgets.dart';

class SettingsScreen extends StatelessWidget {
  final ExpenseStore store;

  const SettingsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ตั้งค่าครอบครัว & ระบบ'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Card(
            child: ListTile(
              leading: Icon(
                store.isCloudSynced
                    ? Icons.cloud_done_rounded
                    : Icons.cloud_off_rounded,
                color: store.isCloudSynced
                    ? AppTheme.incomeGreen
                    : AppTheme.textSecondary,
              ),
              title: Text(
                store.isCloudSynced
                    ? 'ซิงค์ Firebase Cloud อัตโนมัติแล้ว'
                    : 'โหมดบันทึกในเครื่อง (Local)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                store.isCloudSynced
                    ? 'รหัสบ้าน: ${store.household.householdId}'
                    : 'รัน flutterfire configure (baan-maeow-uan) เพื่อซิงค์ข้ามเครื่อง',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('โปรไฟล์ของฉัน'),
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                child: Text(store.currentUser.initials),
              ),
              title: Text(store.currentUser.name,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([
                store.currentUser.email,
                if (store.currentUser.phone.isNotEmpty) store.currentUser.phone,
                if (store.currentUser.bio.isNotEmpty) store.currentUser.bio,
              ].join('\n')),
              isThreeLine: store.currentUser.phone.isNotEmpty ||
                  store.currentUser.bio.isNotEmpty,
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => showProfileDialog(context, store),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('งบค่าใช้จ่ายส่วนกลาง'),
          Card(
            child: ListTile(
              leading:
                  const Icon(Icons.savings_outlined, color: AppTheme.primary),
              title: Text(store.isFundConfigured
                  ? 'รวม ${formatBaht(store.monthlyFundTotal)} / เดือน'
                  : 'ยังไม่ได้ตั้งค่า'),
              subtitle: Text(store.users
                  .map((u) =>
                      '${u.name} ${formatBaht(store.fundContributions[u.userId] ?? 0)}')
                  .join(' • ')),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => showFundSetupDialog(context, store),
            ),
          ),
          const SizedBox(height: 16),
          _SectionTitle('สมาชิกในบ้าน (กดค้างเพื่อลบ - เฉพาะ Admin)'),
          Card(
            child: Column(
              children: store.users.map((u) {
                final isCurrent = u.userId == store.currentUser.userId;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isCurrent
                        ? AppTheme.primary
                        : const Color(0xFFE2E8F0),
                    foregroundColor:
                        isCurrent ? Colors.white : AppTheme.textPrimary,
                    child: Text(u.initials),
                  ),
                  title: Text(u.name,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${u.email} • ${u.roleLabel}'),
                  trailing: isCurrent
                      ? const Chip(
                          label: Text('กำลังใช้งาน',
                              style: TextStyle(fontSize: 11)),
                        )
                      : TextButton(
                          onPressed: () => store.switchCurrentUser(u.userId),
                          child: const Text('สลับผู้ใช้'),
                        ),
                  onLongPress: store.isAdmin && !isCurrent
                      ? () => _confirmDelete(context, 'ลบสมาชิก "${u.name}"?',
                          () => store.removeMember(u.userId))
                      : null,
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const _SectionTitle('สมาชิกและคำเชิญเข้าบ้าน'),
              TextButton.icon(
                onPressed: () => _showInviteDialog(context),
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                label: const Text('เชิญสมาชิก'),
              ),
            ],
          ),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.home_work_outlined,
                      color: AppTheme.primary),
                  title: Text(store.household.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      'สกุลเงิน: ${store.household.currency} • สมาชิก ${store.users.length} คน'),
                  trailing: store.isAdmin
                      ? IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _editHouseholdName(context),
                        )
                      : null,
                ),
                if (store.isAdmin)
                  ListTile(
                    leading: const Icon(Icons.person_add_alt_1_outlined),
                    title: const Text('เพิ่มสมาชิกใหม่'),
                    onTap: () => _showAddMemberDialog(context),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const _SectionTitle('กระเป๋าเงิน / ช่องทางจ่าย'),
              if (store.isAdmin)
                TextButton.icon(
                  onPressed: () => _showAddWalletDialog(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('เพิ่มกระเป๋า'),
                ),
            ],
          ),
          Card(
            child: Column(
              children: store.wallets
                  .map((w) => ListTile(
                        leading: Icon(w.typeIcon, color: AppTheme.primary),
                        title: Text(w.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(w.typeLabel),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              formatBaht(w.balance),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: w.balance < 0
                                    ? AppTheme.expenseRed
                                    : AppTheme.textPrimary,
                              ),
                            ),
                            if (store.isAdmin && store.wallets.length > 1)
                              IconButton(
                                icon: const Icon(Icons.delete_outline_rounded,
                                    color: AppTheme.expenseRed),
                                onPressed: () => _confirmDelete(
                                    context,
                                    'ลบกระเป๋า "${w.name}"?',
                                    () => store.deleteWallet(w.walletId)),
                              ),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const _SectionTitle('หมวดหมู่ค่าใช้จ่าย'),
              if (store.isAdmin)
                TextButton.icon(
                  onPressed: () => _showAddCategoryDialog(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('เพิ่มหมวดหมู่'),
                ),
            ],
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: store.categories
                    .where((c) => c.categoryId != 'cat_transfer')
                    .map((c) => Chip(
                          avatar: Icon(c.icon, size: 16, color: c.color),
                          label: Text(c.name,
                              style: const TextStyle(fontSize: 12)),
                          onDeleted: store.isAdmin
                              ? () => store.deleteCategory(c.categoryId)
                              : null,
                        ))
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('ส่งออกข้อมูลและสำรองข้อมูล'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.download_rounded,
                      color: AppTheme.primary),
                  title: const Text('ส่งออกข้อมูลเป็น CSV'),
                  subtitle:
                      const Text('คัดลอกหรือดูตารางรายการทั้งหมดในรูปแบบ CSV'),
                  onTap: () => _showCsvExportDialog(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restart_alt_rounded,
                      color: AppTheme.warningAmber),
                  title: const Text('รีเซ็ตข้อมูลตัวอย่างเริ่มต้น'),
                  onTap: () async {
                    await store.resetDemoData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('รีเซ็ตข้อมูลตัวอย่างเรียบร้อยแล้ว')),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showInviteDialog(BuildContext context) {
    final inviteUrl =
        'https://budget-home.app/join/${store.household.householdId}';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('เชิญสมาชิกเข้าบ้าน'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.border),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.qr_code_2_rounded,
                      size: 96, color: AppTheme.textPrimary),
                  Text('QR เชิญเข้าบ้าน', style: TextStyle(fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SelectableText(
              inviteUrl,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: AppTheme.primary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: inviteUrl));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('คัดลอกลิงก์เชิญเข้าบ้านแล้ว')),
              );
            },
            child: const Text('คัดลอกลิงก์'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ปิด'),
          ),
        ],
      ),
    );
  }

  Future<void> _editHouseholdName(BuildContext context) async {
    final ctrl = TextEditingController(text: store.household.name);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('แก้ไขชื่อบ้าน'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'ชื่อบ้าน / ครอบครัว'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('ยกเลิก')),
          FilledButton(
            onPressed: () async {
              await store.updateHouseholdName(ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('บันทึก'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _showAddMemberDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    UserRole role = UserRole.member;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('เพิ่มสมาชิกในบ้าน'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'ชื่อเล่น / ชื่อ'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: 'อีเมล'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<UserRole>(
              initialValue: role,
              decoration: const InputDecoration(labelText: 'สิทธิ์'),
              items: const [
                DropdownMenuItem(
                    value: UserRole.member, child: Text('Member (สมาชิก)')),
                DropdownMenuItem(
                    value: UserRole.admin, child: Text('Admin (หัวหน้าบ้าน)')),
              ],
              onChanged: (v) {
                if (v != null) role = v;
              },
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('ยกเลิก')),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isNotEmpty) {
                await store.addMember(
                  name: nameCtrl.text,
                  email: emailCtrl.text.isEmpty
                      ? 'member@baan-sukjai.th'
                      : emailCtrl.text,
                  role: role,
                );
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('เพิ่ม'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
  }

  Future<void> _showAddWalletDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final balCtrl = TextEditingController(text: '0');
    WalletType type = WalletType.bank;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('เพิ่มกระเป๋าเงิน'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'ชื่อกระเป๋า'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<WalletType>(
              initialValue: type,
              decoration: const InputDecoration(labelText: 'ประเภท'),
              items: const [
                DropdownMenuItem(value: WalletType.cash, child: Text('เงินสด')),
                DropdownMenuItem(
                    value: WalletType.bank, child: Text('บัญชีธนาคาร')),
                DropdownMenuItem(
                    value: WalletType.creditCard, child: Text('บัตรเครดิต')),
              ],
              onChanged: (v) {
                if (v != null) type = v;
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: balCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'ยอดตั้งต้น (บาท)'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('ยกเลิก')),
          FilledButton(
            onPressed: () async {
              await store.addWallet(
                name: nameCtrl.text,
                type: type,
                initialBalance: double.tryParse(balCtrl.text) ?? 0,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('เพิ่ม'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    balCtrl.dispose();
  }

  Future<void> _showAddCategoryDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    String iconKey = 'restaurant';

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('เพิ่มหมวดหมู่รายจ่าย'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'ชื่อหมวดหมู่'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: iconKey,
              decoration: const InputDecoration(labelText: 'ไอคอน'),
              items: availableCategoryIcons.entries
                  .map((e) => DropdownMenuItem(
                        value: e.key,
                        child: Row(
                          children: [
                            Icon(categoryIconFromKey(e.key), size: 18),
                            const SizedBox(width: 8),
                            Text(e.value),
                          ],
                        ),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) iconKey = v;
              },
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('ยกเลิก')),
          FilledButton(
            onPressed: () async {
              await store.addCategory(
                name: nameCtrl.text,
                type: CategoryType.expense,
                group: CategoryGroup.necessities,
                iconKey: iconKey,
                colorValue: 0xFF0F766E,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('เพิ่ม'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
  }

  void _showCsvExportDialog(BuildContext context) {
    final csv = store.exportTransactionsCsv();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ส่งออกข้อมูล CSV'),
        content: SizedBox(
          width: double.maxFinite,
          height: 260,
          child: SingleChildScrollView(
            child: SelectableText(
              csv,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: csv));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('คัดลอกข้อมูล CSV แล้ว')),
              );
            },
            child: const Text('คัดลอก CSV'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ปิด'),
          ),
        ],
      ),
    );
  }
}

Future<void> _confirmDelete(
    BuildContext context, String message, Future<void> Function() onConfirm) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('ยืนยันการลบ'),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ยกเลิก')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.expenseRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ลบ')),
      ],
    ),
  );
  if (ok == true) await onConfirm();
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }
}
