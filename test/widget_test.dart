import 'package:budget_home/main.dart';
import 'package:budget_home/services/expense_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App renders dashboard, navigates tabs, and logs transaction',
      (WidgetTester tester) async {
    final store = ExpenseStore();
    await store.init();
    await tester.pumpWidget(BudgetHomeApp(store: store));
    await tester.pumpAndSettle();

    // First launch asks to set the central fund before anything else
    expect(find.text('ตั้งงบค่าใช้จ่ายส่วนกลาง'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '10000');
    await tester.enterText(fields.at(1), '5000');
    await tester.tap(find.text('บันทึก'));
    await tester.pumpAndSettle();
    expect(store.monthlyFundTotal, 15000);

    // Home screen shows household name and summary
    expect(find.text('บ้านแมวอ้วน'), findsOneWidget);
    expect(find.text('ยอดคงเหลือสุทธิเดือนนี้'), findsOneWidget);

    // Navigate to Transactions tab
    await tester.tap(find.text('รายการ'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.calendar_month_rounded), findsOneWidget);

    // Navigate to Budget & Bills tab
    await tester.tap(find.text('งบ & บิล'));
    await tester.pumpAndSettle();
    expect(find.text('งบประมาณรายหมวดหมู่'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('บิลประจำรายเดือน (Recurring Bills)'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('บิลประจำรายเดือน (Recurring Bills)'), findsOneWidget);

    // Navigate to Settings tab
    await tester.tap(find.text('ตั้งค่า'));
    await tester.pumpAndSettle();
    expect(find.text('ตั้งค่าครอบครัว & ระบบ'), findsOneWidget);

    // Open Quick Add FAB
    await tester.tap(find.text('บันทึกรายการ'));
    await tester.pumpAndSettle();
    expect(find.text('บันทึกรายการด่วน'), findsOneWidget);

    // Tap calculator keys: 2, 5, 0 -> save
    await tester.tap(find.text('2').last);
    await tester.tap(find.text('5').last);
    await tester.tap(find.text('0').last);
    await tester.pump();

    final saveBtn = find.byKey(const Key('save_transaction_button'));
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('บันทึกรายการด่วน'), findsNothing);
  });
}
