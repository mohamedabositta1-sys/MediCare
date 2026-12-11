// ============================================================
//  شاشة 3: التقارير (report_monthly + report_save + reports_list)
// ============================================================
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'charts.dart';
import 'config.dart';
import 'stats_api.dart';
import 'stats_models.dart';
import 'widgets.dart';

const List<String> _monthNames = <String>[
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, this.patientId, this.patientName});

  final int? patientId;
  final String? patientName;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  bool _loading = true;
  bool _saving = false;
  String? _error;
  MonthlyReport? _report;
  List<SavedReport> _saved = <SavedReport>[];

  int get _userId => widget.patientId ?? currentUserId;
  int? get _viewerId => widget.patientId == null ? null : currentUserId;

  String get _monthKey =>
      '${_month.year}-${_month.month.toString().padLeft(2, '0')}';
  String get _monthLabel => '${_monthNames[_month.month - 1]} ${_month.year}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final StatsApiResult result = await StatsApi.monthlyReport(
      userId: _userId,
      month: _monthKey,
      viewerId: _viewerId,
    );
    final StatsApiResult savedResult = await StatsApi.reportsList(
      userId: _userId,
      viewerId: _viewerId,
    );
    if (!mounted) {
      return;
    }

    setState(() {
      _loading = false;
      if (result.success) {
        _report = MonthlyReport.fromJson(result.dataMap['report'] is Map
            ? asMap(result.dataMap['report'])
            : result.dataMap);
        _error = null;
      } else {
        _error = result.message;
      }
      _saved = savedResult.success
          ? asMapList(savedResult.dataMap['reports']).map(SavedReport.fromJson).toList()
          : <SavedReport>[];
    });
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
    _load();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final StatsApiResult result = await StatsApi.saveReport(userId: _userId, month: _monthKey);
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.success ? 'التقرير اتحفظ' : result.message)),
    );
    if (result.success) {
      _load();
    }
  }

  Future<void> _copy() async {
    final MonthlyReport? report = _report;
    if (report == null) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: report.text));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('اتنسخ - ابعته للدكتور على واتساب أو إيميل')),
    );
  }

  Future<void> _openSaved(SavedReport saved) async {
    final StatsApiResult result = await StatsApi.reportGet(
      userId: _userId,
      reportId: saved.id,
      viewerId: _viewerId,
    );
    if (!mounted) {
      return;
    }
    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
      return;
    }
    final Map<String, dynamic> payload = asMap(result.dataMap['report']);
    final String text = asString(payload['text']);
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(saved.label),
        content: SingleChildScrollView(
          child: SelectableText(
            text.isEmpty ? 'التقرير ده محفوظ بدون نص.' : text,
            style: const TextStyle(fontSize: 13, height: 1.7),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (!dialogContext.mounted) {
                return;
              }
              Navigator.of(dialogContext).pop();
              if (!mounted) {
                return;
              }
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('اتنسخ')),
              );
            },
            child: const Text('نسخ'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteSaved(SavedReport saved) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('حذف التقرير؟'),
        content: Text('هيتحذف تقرير ${saved.label} من القائمة.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حذف', style: TextStyle(color: redText)),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    final StatsApiResult result = await StatsApi.deleteReport(userId: _userId, reportId: saved.id);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.success ? 'اتحذف' : result.message)),
    );
    if (result.success) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.patientName == null ? 'التقارير' : 'تقارير ${widget.patientName}')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _monthSelector(),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...<Widget>[
              if (_error != null) errorBox(_error!, onRetry: _load),
              if (_report != null) ..._reportContent(_report!),
              const SizedBox(height: 4),
              _savedList(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _monthSelector() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: lineColor),
      ),
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: () => _shiftMonth(-1),
            icon: const Icon(Icons.chevron_right),
            tooltip: 'الشهر السابق',
          ),
          Expanded(
            child: Text(
              _monthLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
          IconButton(
            onPressed: _month == DateTime(DateTime.now().year, DateTime.now().month)
                ? null
                : () => _shiftMonth(1),
            icon: const Icon(Icons.chevron_left),
            tooltip: 'الشهر التالي',
          ),
        ],
      ),
    );
  }

  List<Widget> _reportContent(MonthlyReport report) {
    final DoseCounts counts = report.counts;
    if (counts.total == 0) {
      return <Widget>[
        emptyBox(
          'مفيش بيانات في الشهر ده',
          'اختاري شهر فيه جرعات مسجلة، أو سجّلي جرعات من الشاشة الرئيسية.',
        ),
      ];
    }

    return <Widget>[
      whiteCard(
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                AdherenceGauge(pct: counts.adherencePct, size: 120, note: report.periodLabel),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        report.patientName,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${report.periodFrom} إلى ${report.periodTo}',
                        style: const TextStyle(fontSize: 11, color: grayText),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${counts.taken} اتاخدت • ${counts.missed} فاتت • ${counts.skipped} اتخطت',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: <Widget>[
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_alt, size: 18),
                    label: Text(_saving ? 'بيتحفظ...' : 'حفظ التقرير'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brandGreen,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _copy,
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('نسخ النص'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      whiteCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            sectionTitle('التزام كل دواء الشهر ده'),
            ...report.byMedicine.map((MedicineStat medicine) => MedicineProgressRow(medicine: medicine)),
          ],
        ),
      ),
      whiteCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            sectionTitle('نص التقرير'),
            SelectableText(
              report.text,
              style: const TextStyle(fontSize: 12, height: 1.8),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _savedList() {
    return whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          sectionTitle('التقارير المحفوظة'),
          if (_saved.isEmpty)
            const Text(
              'لسه مفيش تقارير محفوظة. اضغطي "حفظ التقرير" فوق.',
              style: TextStyle(fontSize: 12, color: grayText),
            )
          else
            ..._saved.map((SavedReport saved) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: InkWell(
                        onTap: () => _openSaved(saved),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(saved.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text(
                              '${pctText(saved.adherencePct)}% التزام • ${saved.taken} من ${saved.total} جرعة',
                              style: const TextStyle(fontSize: 11, color: grayText),
                            ),
                          ],
                        ),
                      ),
                    ),
                    statusChip(
                      '${pctText(saved.adherencePct)}%',
                      colorForPct(saved.adherencePct),
                      softForPct(saved.adherencePct),
                    ),
                    IconButton(
                      onPressed: () => _deleteSaved(saved),
                      icon: const Icon(Icons.delete_outline, size: 18, color: grayText),
                      tooltip: 'حذف',
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
