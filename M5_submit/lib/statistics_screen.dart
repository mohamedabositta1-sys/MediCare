// ============================================================
//  شاشة 1: الإحصائيات (stats_overview + stats_weekly)
// ============================================================
import 'package:flutter/material.dart';

import 'charts.dart';
import 'config.dart';
import 'medicine_stats_screen.dart';
import 'stats_api.dart';
import 'stats_models.dart';
import 'widgets.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key, this.patientId, this.patientName});

  /// لو الشاشة مفتوحة لمريض متابع (M6) بنبعت الـ id، وإلا بنستخدم المستخدم الحالي.
  final int? patientId;
  final String? patientName;

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  static const List<int> _periods = <int>[1, 7, 30];

  int _days = 7;
  bool _loading = true;
  String? _error;
  StatsOverview? _overview;
  WeeklyAdherence? _weekly;

  int get _userId => widget.patientId ?? currentUserId;
  int? get _viewerId => widget.patientId == null ? null : currentUserId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _format(DateTime date) {
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  String get _from => _format(DateTime.now().subtract(Duration(days: _days - 1)));
  String get _to => _format(DateTime.now());

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final StatsApiResult result = await StatsApi.overview(
      userId: _userId,
      from: _from,
      to: _to,
      viewerId: _viewerId,
    );
    if (!mounted) {
      return;
    }
    if (!result.success) {
      setState(() {
        _loading = false;
        _error = result.message;
      });
      return;
    }

    final StatsOverview overview = StatsOverview.fromJson(result.dataMap);
    final StatsApiResult weeklyResult = await StatsApi.weekly(
      userId: _userId,
      weeks: 4,
      viewerId: _viewerId,
    );
    if (!mounted) {
      return;
    }

    setState(() {
      _overview = overview;
      _weekly = weeklyResult.success ? WeeklyAdherence.fromJson(weeklyResult.dataMap) : null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final String title = widget.patientName == null ? 'الإحصائيات' : 'إحصائيات ${widget.patientName}';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _periodSelector(),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              errorBox(_error!, onRetry: _load)
            else if (_overview != null)
              ..._content(_overview!),
          ],
        ),
      ),
    );
  }

  Widget _periodSelector() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: _periods.map((int days) {
          final bool selected = _days == days;
          final String label = days == 1 ? 'اليوم' : (days == 7 ? 'آخر 7 أيام' : 'آخر 30 يوم');
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  if (_days == days) {
                    return;
                  }
                  setState(() => _days = days);
                  _load();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected ? brandGreen : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: selected ? brandGreen : lineColor),
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selected ? Colors.white : grayText,
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  List<Widget> _content(StatsOverview overview) {
    final StatsSummary summary = overview.summary;
    final DoseCounts counts = summary.counts;

    if (counts.total == 0) {
      return <Widget>[
        emptyBox(
          'مفيش بيانات في الفترة دي',
          'أول ما تسجّلي جرعات في الشاشة الرئيسية (M2)، الأرقام والرسوم هتظهر هنا.',
        ),
      ];
    }

    return <Widget>[
      whiteCard(
        child: Row(
          children: <Widget>[
            AdherenceGauge(pct: counts.adherencePct, size: 132, note: overview.range.label),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _changeChip(summary.changePct),
                  const SizedBox(height: 8),
                  Text(
                    '${counts.taken} جرعة اتاخدت من ${counts.due}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${counts.total} جرعة مسجلة في ${overview.range.label}',
                    style: const TextStyle(fontSize: 11, color: grayText, height: 1.5),
                  ),
                  if (summary.streakDays > 0) ...<Widget>[
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        const Icon(Icons.local_fire_department, size: 16, color: amberText),
                        const SizedBox(width: 4),
                        Text(
                          '${summary.streakDays} يوم ورا بعض ملتزم',
                          style: const TextStyle(fontSize: 11, color: amberText),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      Row(
        children: <Widget>[
          Expanded(
            child: statTile(
              icon: Icons.check_circle,
              label: 'اتاخدت',
              value: '${counts.taken}',
              color: brandGreen,
              background: greenSoft,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: statTile(
              icon: Icons.cancel,
              label: 'فائتة',
              value: '${counts.missed}',
              color: redText,
              background: redSoft,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: statTile(
              icon: Icons.skip_next,
              label: 'اتخطت',
              value: '${counts.skipped}',
              color: amberText,
              background: amberSoft,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      whiteCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            sectionTitle('الالتزام اليومي'),
            const Text(
              'كل عمود يوم، وارتفاعه نسبة الجرعات اللي اتاخدت فيه',
              style: TextStyle(fontSize: 11, color: grayText),
            ),
            const SizedBox(height: 10),
            DailyBarChart(days: overview.series, showWeekday: overview.series.length <= 7),
          ],
        ),
      ),
      if (_weekly != null && _weekly!.weeks.isNotEmpty)
        whiteCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              sectionTitle('أسبوع بأسبوع'),
              Text(
                'متوسط آخر ${_weekly!.weeks.length} أسابيع: ${pctText(_weekly!.averagePct)}%',
                style: const TextStyle(fontSize: 12, color: grayText),
              ),
              const SizedBox(height: 10),
              WeeklyTrendChart(weeks: _weekly!.weeks),
            ],
          ),
        ),
      whiteCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            sectionTitle('الالتزام لكل دواء'),
            if (overview.byMedicine.isEmpty)
              const Text('مفيش أدوية مسجلة للمستخدم ده.', style: TextStyle(color: grayText, fontSize: 12))
            else
              ...overview.byMedicine.map(
                (MedicineStat medicine) => MedicineProgressRow(
                  medicine: medicine,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => MedicineStatsScreen(
                        medicineId: medicine.medicineId,
                        medicineName: medicine.name,
                        patientId: widget.patientId,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _changeChip(double change) {
    final bool up = change >= 0;
    final Color color = up ? brandGreen : redText;
    final Color background = up ? greenSoft : redSoft;
    return Row(
      children: <Widget>[
        statusChip(
          '${up ? '▲' : '▼'} ${pctText(change.abs())}% عن الفترة اللي فاتت',
          color,
          background,
        ),
      ],
    );
  }
}
