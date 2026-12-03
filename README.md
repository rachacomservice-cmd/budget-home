# Budget Home (แอปพลิเคชันจัดการค่าใช้จ่ายในบ้าน)

แอปพลิเคชันสำหรับสมาชิกในครอบครัวใช้บันทึกรายรับ-รายจ่ายในบ้านร่วมกัน รองรับการแยกสิทธิ์ **Admin / Member**, การบันทึกด่วนด้วยแป้นพิมพ์เครื่องคิดเลขในตัว, อ่านสลิปธนาคารไทย (OCR), ตั้งงบประมาณพร้อมแจ้งเตือน 80% / 100%, บิลประจำรายเดือน, มุมมองปฏิทิน, กราฟวิเคราะห์ 6 เดือน และส่งออก CSV

## การรันและทดสอบ
```bash
flutter pub get
flutter test
flutter run
```

## การเชื่อมต่อ Firebase (เมื่อต้องการเปิดใช้ Real-time Sync ข้ามเครื่อง)
1. สร้างโปรเจกต์ฟรี (Spark Plan) ที่ [Firebase Console](https://console.firebase.google.com)
2. เปิดใช้งาน **Authentication (Email/Password)**, **Cloud Firestore** และ **Firebase Storage**
3. รันคำสั่งเชื่อมต่อโปรเจกต์และ deploy กฎความปลอดภัย:
```bash
flutterfire configure
firebase deploy --only firestore:rules,storage
```
