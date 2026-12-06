// ============================================================
//  M6 - Family Tracking  |  واجهة Flutter بسيطة (ملف واحد)
//  التشغيل: flutter run -d chrome
// ============================================================

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// ============================================================
// 1) عنوان السيرفر  <-- أهم إعداد في الملف
// ============================================================
// بدائل لو شغّلتي على حاجة تانية (فعّلي واحدة بس):
// const String apiBase = 'http://10.0.2.2/api.php';   // محاكي أندرويد (AVD)
// ملاحظة مهمة: لو شغّلتي على Chrome / الويب لازم تضيفي CORS headers في api.php
const String apiBase = 'http://localhost/api.php';

// ============================================================
// 2) المستخدم الحالي (اللي عامل login)
// ============================================================
// 1 = محمد (مريض) ، 2 = منى (فرد العائلة). غيّريها لـ 2 عشان تشوفي الجهة التانية.
const int currentUserId = 1;

// ألوان الهوية بتاعة المشروع
const Color brandGreen = Color(0xFF176B45);
const Color softGreen = Color(0xFFE8F3EE);
const Color pageBackground = Color(0xFFF4F8F5);
const Color grayText = Color(0xFF6B7A72);
const Color lineColor = Color(0xFFE1EAE4);
const Color redText = Color(0xFFB3261E);
const Color redSoft = Color(0xFFFDECEC);
const Color greenSoft = Color(0xFFE7F5EC);
const Color amberText = Color(0xFFB26A00);
const Color amberSoft = Color(0xFFFFF4E0);

void main() {
  runApp(const MedicareApp());
}

// ============================================================
//  التطبيق نفسه + الثيم + اتجاه الكتابة من اليمين للشمال
// ============================================================
class MedicareApp extends StatelessWidget {
  const MedicareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'M6 - متابعة العائلة',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: brandGreen),
        scaffoldBackgroundColor: pageBackground,
        appBarTheme: const AppBarTheme(
          backgroundColor: brandGreen,
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
      ),
      // كل التطبيق RTL (عربي)
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const HomeScreen(),
    );
  }
}

// ============================================================
//  الشاشة الرئيسية: الخمس شاشات بتوع M6
// ============================================================
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('M6 - متابعة العائلة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'أهلاً يا محمد 👋',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: brandGreen,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'المستخدم الحالي: $currentUserId',
                  style: const TextStyle(color: grayText),
                ),
                const SizedBox(height: 2),
                Text(
                  apiBase,
                  style: const TextStyle(color: grayText, fontSize: 12),
                ),
              ],
            ),
          ),
          _MenuCard(
            icon: Icons.person_add_alt_1,
            title: 'إرسال طلب متابعة',
            subtitle: 'المريض يبعت طلب لحد من العيلة',
            onTap: () => _open(context, const SendRequestScreen()),
          ),
          _MenuCard(
            icon: Icons.inbox,
            title: 'الطلبات الواردة',
            subtitle: 'اقبلي أو ارفضي طلبات المتابعة',
            onTap: () => _open(context, const RequestsScreen()),
          ),
          _MenuCard(
            icon: Icons.people_alt,
            title: 'الروابط العائلية',
            subtitle: 'مين بيتابعني ومين أنا متابعهم وإلغاء الربط',
            onTap: () => _open(context, const LinksScreen()),
          ),
          _MenuCard(
            icon: Icons.medication,
            title: 'جرعات المريض',
            subtitle: 'الأدوية والمواعيد وحالة الأخذ النهاردة',
            onTap: () => _open(context, const DosesScreen()),
          ),
          _MenuCard(
            icon: Icons.settings,
            title: 'الإعدادات والاتصال',
            subtitle: 'عنوان السيرفر وفحص ping',
            onTap: () => _open(context, const SettingsScreen()),
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
  }
}

// كارت في القائمة الرئيسية
class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: lineColor),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: softGreen,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: brandGreen),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(fontSize: 12, color: grayText),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_left, size: 20, color: grayText),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
//  شاشة 1: إرسال طلب متابعة (family_request_send)
// ============================================================
class SendRequestScreen extends StatefulWidget {
  const SendRequestScreen({super.key});

  @override
  State<SendRequestScreen> createState() => _SendRequestScreenState();
}

class _SendRequestScreenState extends State<SendRequestScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _memberId = TextEditingController(text: '2');
  bool _loading = false;
  bool _ok = false;
  String _msg = '';

  @override
  void dispose() {
    _email.dispose();
    _memberId.dispose();
    super.dispose();
  }

  // نبعت الطلب ونعرض رسالة السيرفر زي ما هي
  Future<void> _send() async {
    if (_memberId.text.trim().isEmpty) {
      setState(() {
        _ok = false;
        _msg = 'اكتبي رقم فرد العائلة الأول (family_member_id)';
      });
      return;
    }
    setState(() {
      _loading = true;
      _msg = '';
    });
    final ApiResult res = await ApiService.sendFamilyRequest(
      familyMemberId: _memberId.text.trim(),
      patientEmail: _email.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _ok = res.success;
      _msg = res.message.isEmpty
          ? (res.success ? 'تم إرسال الطلب' : 'حصل خطأ')
          : res.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إرسال طلب متابعة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'المريض يبعت طلب لفرد من العيلة عشان يتابع جرعاته.',
                  style: TextStyle(color: grayText),
                ),
                const SizedBox(height: 16),
                inputField(
                  controller: _email,
                  label: 'إيميل المريض',
                  hint: 'مثال: nada@example.com',
                  keyboard: TextInputType.emailAddress,
                ),
                const SizedBox(height: 12),
                inputField(
                  controller: _memberId,
                  label: 'رقم فرد العائلة (family_member_id)',
                  hint: '2',
                  keyboard: TextInputType.number,
                ),
                const SizedBox(height: 16),
                primaryButton(
                  label: 'إرسال الطلب',
                  loading: _loading,
                  onPressed: _send,
                ),
                if (_msg.isNotEmpty) messageBox(success: _ok, text: _msg),
              ],
            ),
          ),
          const Text(
            'من بيانات الداتابيز: فرد العائلة رقم 2 = منى (mona@example.com).',
            style: TextStyle(fontSize: 12, color: grayText),
          ),
        ],
      ),
    );
  }
}

// ============================================================
//  شاشة 2: الطلبات الواردة + قبول / رفض
//  family_requests_incoming  و  family_request_respond
// ============================================================
class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key});

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  bool _loading = true;
  String _error = '';
  List<Map<String, dynamic>> _items = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  // نجيب الطلبات الواردة للمستخدم الحالي
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    final ApiResult res = await ApiService.familyRequests();
    if (!mounted) return;
    final dynamic raw = res.data['requests'];
    setState(() {
      _loading = false;
      _items = raw is List
          ? raw.whereType<Map<String, dynamic>>().toList()
          : <Map<String, dynamic>>[];
      _error = res.success ? '' : res.message;
    });
  }

  // قبول أو رفض، وبعدها نحدّث القائمة
  Future<void> _respond(int id, String action) async {
    final ApiResult res = await ApiService.respondToRequest(
      requestId: id,
      action: action,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.message.isEmpty ? (res.success ? 'تم' : 'حصل خطأ') : res.message,
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الطلبات الواردة'),
        actions: <Widget>[
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
            tooltip: 'تحديث',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  if (_error.isNotEmpty) messageBox(success: false, text: _error),
                  if (_items.isEmpty && _error.isEmpty)
                    whiteCard(child: const Text('مفيش طلبات واردة دلوقتي.')),
                  ..._items.map(_requestCard),
                ],
              ),
            ),
    );
  }

  // كارت الطلب الواحد
  Widget _requestCard(Map<String, dynamic> r) {
    final int id = _toInt(r['id']);
    final String status = (r['status'] ?? 'pending').toString();
    final String name = (r['family_member_name'] ?? 'بدون اسم').toString();
    final String email = (r['family_member_email'] ?? '').toString();
    final String createdAt = (r['created_at'] ?? '').toString();
    final bool pending = status == 'pending';
    return whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              statusChip(status),
            ],
          ),
          const SizedBox(height: 4),
          Text(email, style: const TextStyle(color: grayText, fontSize: 13)),
          Text(
            'تاريخ الطلب: $createdAt',
            style: const TextStyle(color: grayText, fontSize: 12),
          ),
          if (pending) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _respond(id, 'accept'),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('قبول'),
                    style: FilledButton.styleFrom(backgroundColor: brandGreen),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _respond(id, 'reject'),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('رفض'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: redText,
                      side: const BorderSide(color: Color(0xFFE3A6A6)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================
//  شاشة 3: مين بيتابعني / مين أنا متابعهم + إلغاء الربط
//  family_patients_list  و  family_revoke
// ============================================================
class LinksScreen extends StatefulWidget {
  const LinksScreen({super.key});

  @override
  State<LinksScreen> createState() => _LinksScreenState();
}

class _LinksScreenState extends State<LinksScreen> {
  // patient = اللي بيتابعوني ، family = اللي أنا متابعهم
  String _role = 'patient';
  bool _loading = true;
  String _error = '';
  List<Map<String, dynamic>> _links = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    final ApiResult res = await ApiService.familyLinks(role: _role);
    if (!mounted) return;
    final dynamic raw = res.data['links'];
    setState(() {
      _loading = false;
      _links = raw is List
          ? raw.whereType<Map<String, dynamic>>().toList()
          : <Map<String, dynamic>>[];
      _error = res.success ? '' : res.message;
    });
  }

  // إلغاء الربط وبعدها تحديث القائمة
  Future<void> _revoke(int linkId) async {
    final ApiResult res = await ApiService.revokeLink(linkId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.message.isEmpty
              ? (res.success ? 'تم إلغاء الربط' : 'حصل خطأ')
              : res.message,
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الروابط العائلية')),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(16),
            child: SegmentedButton<String>(
              segments: const <ButtonSegment<String>>[
                ButtonSegment<String>(
                  value: 'patient',
                  label: Text('بيتابعوني'),
                  icon: Icon(Icons.favorite, size: 18),
                ),
                ButtonSegment<String>(
                  value: 'family',
                  label: Text('أنا متابعهم'),
                  icon: Icon(Icons.visibility, size: 18),
                ),
              ],
              selected: <String>{_role},
              onSelectionChanged: (Set<String> value) {
                setState(() {
                  _role = value.first;
                });
                _load();
              },
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: softGreen,
                selectedForegroundColor: brandGreen,
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: <Widget>[
                        if (_error.isNotEmpty)
                          messageBox(success: false, text: _error),
                        if (_links.isEmpty && _error.isEmpty)
                          whiteCard(child: const Text('مفيش روابط في الجزء ده.')),
                        ..._links.map(_linkCard),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _linkCard(Map<String, dynamic> link) {
    final int linkId = _toInt(link['id']);
    final String name = (link['family_member_name'] ?? 'بدون اسم').toString();
    final String email = (link['family_member_email'] ?? '').toString();
    final String createdAt = (link['created_at'] ?? '').toString();
    final int count = _toInt(link['count']);
    return whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: softGreen,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'عدد الأدوية: $count',
                  style: const TextStyle(fontSize: 11, color: brandGreen),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(email, style: const TextStyle(color: grayText, fontSize: 13)),
          Text(
            'بداية الربط: $createdAt',
            style: const TextStyle(color: grayText, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => _revoke(linkId),
              icon: const Icon(Icons.link_off, size: 18),
              label: const Text('إلغاء الربط'),
              style: OutlinedButton.styleFrom(
                foregroundColor: redText,
                side: const BorderSide(color: Color(0xFFE3A6A6)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
//  شاشة 4: جرعات المريض (patient_medicines)
// ============================================================
class DosesScreen extends StatefulWidget {
  const DosesScreen({super.key});

  @override
  State<DosesScreen> createState() => _DosesScreenState();
}

class _DosesScreenState extends State<DosesScreen> {
  final TextEditingController _patientId =
      TextEditingController(text: currentUserId.toString());
  final TextEditingController _memberId = TextEditingController(text: '2');

  bool _loading = false;
  bool _asked = false;
  bool _ok = false;
  String _msg = '';
  String _patientName = '';
  String _today = '';
  int _taken = 0;
  int _total = 0;
  List<Map<String, dynamic>> _medicines = <Map<String, dynamic>>[];

  @override
  void dispose() {
    _patientId.dispose();
    _memberId.dispose();
    super.dispose();
  }

  // نجيب أدوية المريض مع ملخص الجرعات النهاردة
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _asked = true;
      _msg = '';
    });
    final ApiResult res = await ApiService.patientMedicines(
      patientId: _patientId.text.trim(),
      familyMemberId: _memberId.text.trim(),
    );
    if (!mounted) return;
    final dynamic patient = res.data['patient'];
    final dynamic rawMeds = res.data['medicines'];
    setState(() {
      _loading = false;
      _ok = res.success;
      _msg = res.success ? '' : res.message;
      _patientName =
          patient is Map ? (patient['full_name'] ?? '').toString() : '';
      _today = (res.data['today'] ?? '').toString();
      _taken = _toInt(res.data['taken_count']);
      _total = _toInt(res.data['total_count']);
      _medicines = rawMeds is List
          ? rawMeds.whereType<Map<String, dynamic>>().toList()
          : <Map<String, dynamic>>[];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('جرعات المريض')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'اختاري المريض وفرد العائلة المرتبط بيه، وبعدها اضغطي عرض الجرعات.',
                  style: TextStyle(color: grayText),
                ),
                const SizedBox(height: 16),
                inputField(
                  controller: _patientId,
                  label: 'رقم المريض (patient_id)',
                  hint: '1',
                  keyboard: TextInputType.number,
                ),
                const SizedBox(height: 12),
                inputField(
                  controller: _memberId,
                  label: 'رقم فرد العائلة (family_member_id)',
                  hint: '2',
                  keyboard: TextInputType.number,
                ),
                const SizedBox(height: 16),
                primaryButton(
                  label: 'عرض الجرعات',
                  loading: _loading,
                  onPressed: _load,
                ),
                if (_msg.isNotEmpty) messageBox(success: false, text: _msg),
              ],
            ),
          ),
          if (_asked && _ok) ...<Widget>[
            whiteCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _patientName.isEmpty
                        ? 'المريض رقم ${_patientId.text}'
                        : _patientName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: brandGreen,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'الجرعات النهاردة: $_taken من $_total',
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _total == 0 ? 0 : _taken / _total,
                      minHeight: 8,
                      backgroundColor: softGreen,
                      valueColor:
                          const AlwaysStoppedAnimation<Color>(brandGreen),
                    ),
                  ),
                  if (_today.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      'التاريخ: $_today',
                      style: const TextStyle(fontSize: 12, color: grayText),
                    ),
                  ],
                ],
              ),
            ),
            if (_medicines.isEmpty)
              whiteCard(child: const Text('مفيش أدوية مسجلة للمريض ده.')),
            ..._medicines.map(_medicineCard),
          ],
        ],
      ),
    );
  }

  // كارت الدوا: الاسم + الجرعة + المواعيد + حالة الأخذ
  Widget _medicineCard(Map<String, dynamic> m) {
    final String name = (m['name'] ?? '').toString();
    final String dosage = (m['dosage'] ?? '').toString();
    final String notes = (m['notes'] ?? '').toString();
    final String startDate = (m['start_date'] ?? '').toString();
    final String endDate = (m['end_date'] ?? '').toString();
    final String lastTaken = (m['last_taken_date'] ?? '').toString();
    final bool takenToday = m['taken_today'] == true;
    final dynamic rawTimes = m['times'];
    final List<String> times = rawTimes is List
        ? rawTimes.map((dynamic e) => e.toString()).toList()
        : <String>[];
    return whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: softGreen,
                  shape: BoxShape.circle,
                ),
                child:
                    const Icon(Icons.medication, color: brandGreen, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (dosage.isNotEmpty)
                      Text(
                        dosage,
                        style: const TextStyle(fontSize: 13, color: grayText),
                      ),
                  ],
                ),
              ),
              statusChip(takenToday ? 'taken' : 'not_taken'),
            ],
          ),
          if (times.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: times.map((String t) {
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F6F3),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: lineColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.alarm, size: 14, color: brandGreen),
                      const SizedBox(width: 4),
                      Text(t, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          if (notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'ملاحظات: $notes',
              style: const TextStyle(fontSize: 12, color: grayText),
            ),
          ],
          if (startDate.isNotEmpty || endDate.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'من $startDate إلى $endDate',
              style: const TextStyle(fontSize: 12, color: grayText),
            ),
          ],
          if (lastTaken.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'آخر مرة اتاخد: $lastTaken',
              style: const TextStyle(fontSize: 12, color: grayText),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================
//  شاشة 5: الإعدادات وفحص الاتصال بالسيرفر (ping)
// ============================================================
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _status = 'لسه ما اتعملش فحص';
  bool _ok = true;
  bool _loading = false;

  Future<void> _check() async {
    setState(() {
      _loading = true;
    });
    final ApiResult res = await ApiService.ping();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _ok = res.success;
      _status = res.message.isEmpty
          ? (res.success ? 'السيرفر شغال' : 'السيرفر مش راد')
          : res.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات والاتصال')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'إعدادات الملف',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'apiBase: $apiBase',
                  style: const TextStyle(fontSize: 12, color: grayText),
                ),
                const SizedBox(height: 4),
                Text(
                  'currentUserId: $currentUserId',
                  style: const TextStyle(fontSize: 12, color: grayText),
                ),
                const SizedBox(height: 4),
                const Text(
                  'عشان تغيّري المستخدم، عدّلي currentUserId فوق في أول الملف.',
                  style: TextStyle(fontSize: 12, color: grayText),
                ),
              ],
            ),
          ),
          whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'فحص الاتصال (ping)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Icon(
                      _ok ? Icons.wifi_tethering : Icons.wifi_off,
                      size: 18,
                      color: _ok ? brandGreen : redText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _status,
                        style: TextStyle(color: _ok ? grayText : redText),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                primaryButton(
                  label: _loading ? 'جاري الفحص...' : 'فحص ping',
                  loading: _loading,
                  onPressed: _check,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
//  أدوات صغيرة مستخدمة في كل الشاشات
// ============================================================
Widget whiteCard({required Widget child}) {
  return Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: lineColor),
    ),
    child: child,
  );
}

Widget inputField({
  required TextEditingController controller,
  required String label,
  String hint = '',
  TextInputType keyboard = TextInputType.text,
}) {
  return TextField(
    controller: controller,
    keyboardType: keyboard,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint.isEmpty ? null : hint,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

Widget primaryButton({
  required String label,
  required VoidCallback onPressed,
  bool loading = false,
}) {
  return SizedBox(
    height: 48,
    width: double.infinity,
    child: FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: brandGreen,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: loading
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(label, style: const TextStyle(fontSize: 16)),
    ),
  );
}

// صندوق رسالة نجاح أو فشل من السيرفر
Widget messageBox({required bool success, required String text}) {
  return Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: success ? greenSoft : redSoft,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: success ? const Color(0xFF9FD5B5) : const Color(0xFFF3B4B4),
      ),
    ),
    child: Row(
      children: <Widget>[
        Icon(
          success ? Icons.check_circle : Icons.error_outline,
          size: 20,
          color: success ? brandGreen : redText,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: success ? brandGreen : redText),
          ),
        ),
      ],
    ),
  );
}

// شيب صغير لحالة الطلب أو حالة الدوا
Widget statusChip(String status) {
  String label = 'قيد الانتظار';
  Color color = amberText;
  Color background = amberSoft;
  if (status == 'accepted') {
    label = 'مقبول';
    color = brandGreen;
    background = softGreen;
  } else if (status == 'rejected') {
    label = 'مرفوض';
    color = redText;
    background = redSoft;
  } else if (status == 'taken') {
    label = 'اتاخدت النهاردة';
    color = brandGreen;
    background = softGreen;
  } else if (status == 'not_taken') {
    label = 'لسه ما اتاخدتش';
    color = amberText;
    background = amberSoft;
  }
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    ),
  );
}

// تحويل آمن لأي قيمة لرقم
int _toInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

// ============================================================
//  ApiService: كل الكلام مع api.php من هنا وبس
// ============================================================
class ApiResult {
  ApiResult(this.success, this.message, this.data);

  final bool success;
  final String message;
  final Map<String, dynamic> data;
}

class ApiService {
  // الرابط النهائي: api.php?action=...&باقي الباراميترز
  static Uri _uri(String action, Map<String, String> params) {
    return Uri.parse(apiBase).replace(
      queryParameters: <String, String>{'action': action, ...params, 'action': action}
,
    );
  }

  static Future<ApiResult> _send(
    String method,
    String action,
    Map<String, String> params,
  ) async {
    final Uri uri = _uri(action, params);
    const Duration limit = Duration(seconds: 20);
    try {
      http.Response res;
      if (method == 'POST') {
        // بنبعت الباراميترز في الـ body كمان عشان PHP تلاقيها في $_POST
        res = await http.post(uri, body: params).timeout(limit);
      } else if (method == 'PUT') {
        res = await http.put(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode(params)).timeout(limit);      } else if (method == 'DELETE') {
        res = await http.delete(uri).timeout(limit);
      } else {
        res = await http.get(uri).timeout(limit);
      }
      return _parse(res);
    } catch (e) {
      return ApiResult(
        false,
        'مش قادر أوصل للسيرفر. اتأكدي إن Apache شغال والرابط صح.\n$e',
        <String, dynamic>{},
      );
    }
  }

  static ApiResult _parse(http.Response res) {
    try {
      final dynamic decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return ApiResult(
          false,
          'الرد مش JSON زي المتوقع (كود ${res.statusCode})',
          <String, dynamic>{},
        );
      }
      final dynamic rawData = decoded['data'];
      return ApiResult(
        decoded['success'] == true,
        (decoded['message'] ?? '').toString(),
        rawData is Map<String, dynamic> ? rawData : <String, dynamic>{},
      );
    } catch (_) {
      return ApiResult(
        false,
        'الرد مش JSON. يمكن فيه خطأ PHP في api.php (كود ${res.statusCode})',
        <String, dynamic>{},
      );
    }
  }

  // فحص إن السيرفر شغال
  static Future<ApiResult> ping() {
    return _send('GET', 'ping', <String, String>{});
  }

  // إرسال طلب متابعة
  static Future<ApiResult> sendFamilyRequest({
    required String familyMemberId,
    String patientEmail = '',
  }) {
    final Map<String, String> p = <String, String>{
      'family_member_id': familyMemberId,
    };
    if (patientEmail.isNotEmpty) {
      p['patient_email'] = patientEmail;
    } else {
      // لو مفيش إيميل، بنبعت آيدي المريض (المستخدم الحالي)
      p['patient_id'] = currentUserId.toString();
    }
    return _send('POST', 'family_request_send', p);
  }

  // الطلبات الواردة للمستخدم الحالي
  static Future<ApiResult> familyRequests({String type = 'incoming'}) {
    return _send('GET', 'family_requests_incoming', <String, String>{
      'user_id': currentUserId.toString(),
      'type': type,
    });
  }

  // قبول أو رفض طلب
  static Future<ApiResult> respondToRequest({
    required int requestId,
    required String action,
  }) {
    return _send('PUT', 'family_request_respond', <String, String>{
      'request_id': requestId.toString(),
      'user_id': currentUserId.toString(),
      'action': action, // accept أو reject
    });
  }

  // الروابط: role=patient (اللي بيتابعوني) أو role=family (اللي أنا متابعهم)
  static Future<ApiResult> familyLinks({String role = 'patient'}) {
    return _send('GET', 'family_patients_list', <String, String>{
      'user_id': currentUserId.toString(),
      'role': role,
    });
  }

  // إلغاء ربط
  static Future<ApiResult> revokeLink(int linkId) {
    return _send('DELETE', 'family_revoke', <String, String>{
      'link_id': linkId.toString(),
      'user_id': currentUserId.toString(),
    });
  }

  // جرعات مريض من خلال فرد عائلة مرتبط
  static Future<ApiResult> patientMedicines({
    required String patientId,
    required String familyMemberId,
  }) {
    return _send('GET', 'patient_medicines', <String, String>{
      'patient_id': patientId,
      'family_member_id': familyMemberId,
    });
  }
}
