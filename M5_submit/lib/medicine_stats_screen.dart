// ============================================================
//  شاشة 2: تفاصيل دواء واحد (medicine_stats)
// ============================================================
import 'package:flutter/material.dart';

import 'charts.dart';
import 'config.dart';
import 'stats_api.dart';
import 'stats_models.dart';
import 'widgets.dart';

class MedicineStatsScreen extends StatefulWidget {
  const MedicineStatsScreen({
    super.key,
    required this.medicineId,
    required this.medicineName,
    this.patientId,
  });

  final int medicineId;
  final String medicineName;
  final int? patientId;

  @override
  State<MedicineStatsScreen> createState() => _MedicineStatsScreenState();
}

class _MedicineStatsScreenState extends State<MedicineStatsScreen> {
  bool _loading = true;
  String? _error;
  MedicineDetail? _detail;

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

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final StatsApiResult result = await StatsApi.medicineStats(
      userId: _userId,
      medicineId: widget.medicineId,
      from: _format(DateTime.now().subtract(const Duration(days: 29))),
      to: _format(DateTime.now()),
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
    setState(() {
      _detail = MedicineDetail.fromJson(result.dataMap);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.medicineName)),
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
            else if (_error != null)
              errorBox(_error!, onRetry: _load)
            else if (_detail != null)
              ..._content(_detail!),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(MedicineDetail detail) {
    final DoseCounts counts = detail.counts;
    return <Widget>[
      whiteCard(
        child: Column(
          children: <Widget>[
            AdherenceGauge(
              pct: counts.adherencePct,
              size: 132,
              label: 'التزام الدواء',
              note: 'آخر 30 يوم',
            ),
            const SizedBox(height: 10),
            Text(
              '${detail.dosage.isEmpty ? 'بدون جرعة محددة' : detail.dosage}'
              '${detail.times.isEmpty ? '' : ' • ${detail.times.join(' - ')}'}',
              style: const TextStyle(fontSize: 12, color: grayText),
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
              icon: Icons.pending_actions,
              label: 'لسه',
              value: '${counts.pending}',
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
            sectionTitle('آخر 30 يوم'),
            const SizedBox(height: 6),
            DailyBarChart(days: detail.series),
          ],
        ),
      ),
      whiteCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            sectionTitle('سجل الجرعات'),
            if (detail.history.isEmpty)
              const Text('مفيش جرعات مسجلة للدواء ده.', style: TextStyle(color: grayText, fontSize: 12))
            else
              ...detail.history.map(_historyRow),
          ],
        ),
      ),
    ];
  }

  Widget _historyRow(DoseHistoryItem item) {
    Color color;
    Color background;
    switch (item.status) {
      case 'taken':
        color = brandGreen;
        background = greenSoft;
        break;
      case 'missed':
        color = redText;
        background = redSoft;
        break;
      case 'skipped':
        color = amberText;
        background = amberSoft;
        break;
      default:
        color = grayText;
        background = pageBackground;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('${item.weekday} ${item.date}', style: const TextStyle(fontSize: 13)),
                Text('الساعة ${item.time}', style: const TextStyle(fontSize: 11, color: grayText)),
              ],
            ),
          ),
          statusChip(item.statusLabel, color, background),
        ],
      ),
    );
  }
}
