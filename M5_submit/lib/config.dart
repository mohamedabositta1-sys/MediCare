// ============================================================
//  إعدادات الاتصال - عدّلي السطر اللي يناسب تشغيلك
// ============================================================
// Windows / Chrome:
const String statsApiBase = 'http://localhost/MediCare/statistics_api.php';
// محاكي أندرويد (AVD) - شغلي السطر ده بدل اللي فوق:
// const String statsApiBase = 'http://10.0.2.2/MediCare/statistics_api.php';

// ملف M6 بتاعك (متابعة العائلة) - بيستخدمه بس لمعرفة المرضى المتابعين
const String familyApiBase = 'http://localhost/MediCare/api.php';
// const String familyApiBase = 'http://10.0.2.2/MediCare/api.php';

// المستخدم اللي فاتح التطبيق دلوقتي
const int currentUserId = 1;

// ألوان المشروع الرسمية (نفس M6)
const int brandGreenValue = 0xFF176B45;
