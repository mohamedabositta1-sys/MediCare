// ============================================================
//  شاشة 4: إحصائيات مريض متابع - بتشتغل مع جزء 6 (M6)
//  بتقرا المرضى من family_patients_list، وبعدين بتفتح إحصائياتهم
//  بعد ما السيرفر يتأكد إن فيه family_links نشط.
// ============================================================
import 'package:flutter/material.dart';

import 'config.dart';
import 'reports_screen.dart';
import 'statistics_screen.dart';
import 'stats_api.dart';
import 'stats_models.dart';
import 'widgets.dart';

class PatientStatsScreen extends StatefulWidget {
  const PatientStatsScreen({super.key});

  @override
  State<PatientStatsScreen> createState() => _PatientStatsScreenState();
}

class _PatientStatsScreenState extends State<PatientStatsScreen> {
  bool _loading = true;
  List<FamilyPatient> _patients = <FamilyPatient>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final List<FamilyPatient> patients = await StatsApi.familyPatients(currentUserId);
    if (!mounted) {
      return;
    }
    setState(() {
      _patients = patients;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إحصائيات مريض متابع')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_patients.isEmpty)
              emptyBox(
                'مفيش مرضى متابعين',
                'الشاشة دي بتعرض إحصائيات المرضى اللي رابطينك بيهم من شاشة "الروابط العائلية" في جزء 6. '
                    'اربطي مريض الأول، وبعدها اسمه هيظهر هنا.',
              )
            else
              ..._patients.map((FamilyPatient patient) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => StatisticsScreen(
                            patientId: patient.patientId,
                            patientName: patient.patientName,
                          ),
                        ),
                      ),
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
                              child: const Icon(Icons.person, color: brandGreen),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                patient.patientName,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => ReportsScreen(
                                    patientId: patient.patientId,
                                    patientName: patient.patientName,
                                  ),
                                ),
                              ),
                              child: const Text('التقرير'),
                            ),
                            const Icon(Icons.chevron_left, size: 20, color: grayText),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
