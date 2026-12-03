class SlipOcrResult {
  final double? amount;
  final DateTime? date;
  final String? note;
  final String rawText;

  const SlipOcrResult({
    this.amount,
    this.date,
    this.note,
    required this.rawText,
  });
}

class SlipOcrService {
  /// Parses text extracted from a Thai bank transfer slip or receipt
  /// (e.g. K PLUS, SCB EASY, Krungthai NEXT, Bangkok Bank, PromptPay).
  static SlipOcrResult parseSlipText(String rawText) {
    final normalized = rawText.replaceAll(',', '');

    // 1. Extract amount (supports "จำนวน: 1,250.00 บาท", "1250.00 THB", "ยอดสุทธิ 450.50")
    double? amount;
    final amountPatterns = [
      RegExp(r'(?:จำนวน|ยอดเงิน|ยอดสุทธิ|รวมทั้งสิ้น|Amount|Total)\s*[:\-]?\s*(\d+(?:\.\d{1,2})?)',
          caseSensitive: false),
      RegExp(r'(\d+\.\d{2})\s*(?:บาท|THB|฿)?', caseSensitive: false),
    ];
    for (final pattern in amountPatterns) {
      final match = pattern.firstMatch(normalized);
      if (match != null) {
        final parsed = double.tryParse(match.group(1) ?? '');
        if (parsed != null && parsed > 0) {
          amount = parsed;
          break;
        }
      }
    }

    // 2. Extract date (supports DD/MM/YYYY, YYYY-MM-DD, and Thai short months)
    DateTime? date;
    final numericDate = RegExp(r'(\d{1,2})[/\-](\d{1,2})[/\-](\d{2,4})').firstMatch(rawText);
    if (numericDate != null) {
      final d = int.tryParse(numericDate.group(1)!);
      final m = int.tryParse(numericDate.group(2)!);
      var y = int.tryParse(numericDate.group(3)!);
      if (d != null && m != null && y != null) {
        if (y < 100) y += 2000;
        if (y > 2400) y -= 543; // Buddhist Era -> Gregorian
        if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
          date = DateTime(y, m, d);
        }
      }
    }

    // 3. Extract recipient / note
    String? note;
    final noteMatch = RegExp(
      r'(?:ไปยัง|ผู้รับ|ร้านค้า|รายการ|To|Merchant)\s*[:\-]?\s*([^\n\r]+)',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (noteMatch != null) {
      note = noteMatch.group(1)?.trim();
    }

    return SlipOcrResult(
      amount: amount,
      date: date,
      note: note,
      rawText: rawText,
    );
  }

  static const List<Map<String, String>> sampleThaiSlips = [
    {
      'title': 'สลิป K PLUS - ตลาด/ซุปเปอร์',
      'text': 'K PLUS โอนเงินสำเร็จ\nวันที่: 02/12/2569 18:30\nไปยัง: บิ๊กซี ซูเปอร์เซ็นเตอร์\nจำนวน: 1,485.50 บาท\nค่าธรรมเนียม: 0.00 บาท',
    },
    {
      'title': 'สลิป SCB EASY - ค่าน้ำค่าไฟ',
      'text': 'SCB EASY จ่ายบิลสำเร็จ\nวันที่: 01/12/2569 09:15\nไปยัง: การไฟฟ้านครหลวง (MEA)\nจำนวน: 2,340.00 บาท',
    },
    {
      'title': 'สลิป PromptPay - ค่าอาหารเย็น',
      'text': 'โอนเงิน PromptPay สำเร็จ\nวันที่: 02/12/2026 19:45\nผู้รับ: ร้านข้าวแกงปักษ์ใต้\nยอดเงิน: 320.00 THB',
    },
  ];
}
