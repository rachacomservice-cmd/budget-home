import 'package:intl/intl.dart';

String formatBaht(double amount, {bool showDecimal = false}) {
  final pattern = showDecimal ? '#,##0.00' : '#,##0';
  final formatter = NumberFormat(pattern);
  return '฿${formatter.format(amount)}';
}

String formatThaiMonthYear(DateTime date) {
  const months = [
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
  final thaiYear = date.year + 543;
  return '${months[date.month - 1]} $thaiYear';
}

String formatShortDate(DateTime date) {
  return '${date.day}/${date.month}/${date.year + 543}';
}
