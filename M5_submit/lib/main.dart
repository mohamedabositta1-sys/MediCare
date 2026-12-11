// ============================================================
//  M5 - Statistics & Reports
//  تطبيق كامل لوحده لتشغيل الجزء الخامس، وبنفس شكل تطبيق M6.
//  عشان تحطي الشاشات في تطبيق الفريق: انقلي الشاشات + widgets
//  + charts + stats_api + stats_models + config، وبعدين ضيفي
//  كروت القائمة اللي تحت في الشاشة الرئيسية بتاعتكم.
// ============================================================
import 'package:flutter/material.dart';

import 'config.dart';
import 'patient_stats_screen.dart';
import 'reports_screen.dart';
import 'statistics_screen.dart';
import 'stats_api.dart';
import 'stats_models.dart';
import 'widgets.dart';

void main() {
  runApp(const MedicareM5App());
}

class MedicareM5App extends StatelessWidget {
  const MedicareM5App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'M5 - الإحصائيات والتقارير',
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
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const StatsHomeScreen(),
    );
  }
}

class StatsHomeScreen extends StatelessWidget {
  const StatsHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('M5 - الإحصائيات والتقارير')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          whiteCard(
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'الجزء الخامس',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: brandGreen),
                ),
                SizedBox(height: 6),
                Text(
                  'إحصائيات الالتزام بالأدوية والتقارير الشهرية',
                  style: TextStyle(color: grayText),
                ),
                SizedBox(height: 2),
                Text(
                  statsApiBase,
                  style: TextStyle(color: grayText, fontSize: 11),
                ),
              ],
            ),
          ),
          _MenuCard(
            icon: Icons.insights,
            title: 'الإحصائيات',
            subtitle: 'نسبة الالتزام، الجرعات الفائتة، ورسوم بيانية',
            onTap: () => _open(context, const StatisticsScreen()),
          ),
          _MenuCard(
            icon: Icons.description,
            title: 'التقارير الشهرية',
            subtitle: 'تقرير الشهر + حفظه + نسخه للدكتور',
            onTap: () => _open(context, const ReportsScreen()),
          ),
          _MenuCard(
            icon: Icons.family_restroom,
            title: 'إحصائيات مريض متابع',
            subtitle: 'للمرضى المرتبطين بيكي من جزء 6',
            onTap: () => _open(context, const PatientStatsScreen()),
          ),
          _MenuCard(
            icon: Icons.wifi_tethering,
            title: 'فحص الاتصال',
            subtitle: 'اتأكدي إن الـ API وقاعدة البيانات شغالين',
            onTap: () => _open(context, const ConnectionScreen()),
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
  }
}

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
                  decoration: const BoxDecoration(color: softGreen, shape: BoxShape.circle),
                  child: Icon(icon, color: brandGreen),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(subtitle, style: const TextStyle(fontSize: 12, color: grayText)),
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
//  شاشة فحص الاتصال: بتنده action=ping وبتوري الجداول
// ============================================================
class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key});

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  bool _loading = false;
  String? _message;
  Map<String, dynamic>? _data;

  Future<void> _ping() async {
    setState(() {
      _loading = true;
      _message = null;
      _data = null;
    });
    final StatsApiResult result = await StatsApi.ping();
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _message = result.message;
      _data = result.success ? result.dataMap : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic> tables = _data == null ? <String, dynamic>{} : asMap(_data!['tables']);
    return Scaffold(
      appBar: AppBar(title: const Text('فحص الاتصال')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          whiteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('عنوان السيرفر', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const SelectableText(statsApiBase, style: TextStyle(fontSize: 12, color: grayText)),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _ping,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandGreen,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(_loading ? 'بيجرب...' : 'جربي الاتصال'),
                  ),
                ),
              ],
            ),
          ),
          if (_message != null)
            whiteCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(_message!, style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (tables.isNotEmpty)
                    ...tables.entries.map((MapEntry<String, dynamic> entry) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            '${entry.key}: ${entry.value}',
                            style: const TextStyle(fontSize: 12, color: grayText),
                          ),
                        )),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
