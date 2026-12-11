// ============================================================
//  موديلات البيانات اللي راجعة من statistics_api.php
// ============================================================

int asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

double asDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

String asString(dynamic value) {
  if (value == null) return '';
  return value.toString();
}

Map<String, dynamic> asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

List<Map<String, dynamic>> asMapList(dynamic value) {
  if (value is List) {
    return value
        .whereType<Map>()
        .map((Map item) => Map<String, dynamic>.from(item))
        .toList();
  }
  return <Map<String, dynamic>>[];
}

/// الأرقام الأساسية لأي فترة: كام جرعة، كام اتاخد، كام اتفوّت.
class DoseCounts {
  const DoseCounts({
    required this.total,
    required this.taken,
    required this.missed,
    required this.skipped,
    required this.pending,
    required this.due,
    required this.adherencePct,
  });

  final int total;
  final int taken;
  final int missed;
  final int skipped;
  final int pending;
  final int due;
  final double adherencePct;

  factory DoseCounts.fromJson(Map<String, dynamic> json) {
    return DoseCounts(
      total: asInt(json['total']),
      taken: asInt(json['taken']),
      missed: asInt(json['missed']),
      skipped: asInt(json['skipped']),
      pending: asInt(json['pending']),
      due: asInt(json['due']),
      adherencePct: asDouble(json['adherence_pct']),
    );
  }

  static const DoseCounts empty = DoseCounts(
    total: 0,
    taken: 0,
    missed: 0,
    skipped: 0,
    pending: 0,
    due: 0,
    adherencePct: 0,
  );
}

class StatsUser {
  const StatsUser({required this.id, required this.fullName});

  final int id;
  final String fullName;

  factory StatsUser.fromJson(Map<String, dynamic> json) {
    return StatsUser(id: asInt(json['id']), fullName: asString(json['full_name']));
  }
}

class StatsRange {
  const StatsRange({
    required this.from,
    required this.to,
    required this.label,
    required this.days,
  });

  final String from;
  final String to;
  final String label;
  final int days;

  factory StatsRange.fromJson(Map<String, dynamic> json) {
    return StatsRange(
      from: asString(json['from']),
      to: asString(json['to']),
      label: asString(json['label']),
      days: asInt(json['days']),
    );
  }
}

/// يوم واحد في الرسم البياني اليومي.
class DoseDay {
  const DoseDay({
    required this.date,
    required this.weekday,
    required this.day,
    required this.counts,
  });

  final String date;
  final String weekday;
  final int day;
  final DoseCounts counts;

  factory DoseDay.fromJson(Map<String, dynamic> json) {
    return DoseDay(
      date: asString(json['date']),
      weekday: asString(json['weekday']),
      day: asInt(json['day']),
      counts: DoseCounts.fromJson(json),
    );
  }
}

/// نسبة دواء واحد.
class MedicineStat {
  const MedicineStat({
    required this.medicineId,
    required this.name,
    required this.dosage,
    required this.counts,
  });

  final int medicineId;
  final String name;
  final String dosage;
  final DoseCounts counts;

  factory MedicineStat.fromJson(Map<String, dynamic> json) {
    return MedicineStat(
      medicineId: asInt(json['medicine_id']),
      name: asString(json['name']),
      dosage: asString(json['dosage']),
      counts: DoseCounts.fromJson(json),
    );
  }
}

class DayPoint {
  const DayPoint({required this.date, required this.weekday, required this.pct});

  final String date;
  final String weekday;
  final double pct;

  factory DayPoint.fromJson(Map<String, dynamic> json) {
    return DayPoint(
      date: asString(json['date']),
      weekday: asString(json['weekday']),
      pct: asDouble(json['pct']),
    );
  }
}

class StatsSummary {
  const StatsSummary({
    required this.counts,
    required this.prevAdherencePct,
    required this.changePct,
    required this.streakDays,
    this.bestDay,
    this.worstDay,
  });

  final DoseCounts counts;
  final double prevAdherencePct;
  final double changePct;
  final int streakDays;
  final DayPoint? bestDay;
  final DayPoint? worstDay;

  factory StatsSummary.fromJson(Map<String, dynamic> json) {
    final dynamic best = json['best_day'];
    final dynamic worst = json['worst_day'];
    return StatsSummary(
      counts: DoseCounts.fromJson(json),
      prevAdherencePct: asDouble(json['prev_adherence_pct']),
      changePct: asDouble(json['change_pct']),
      streakDays: asInt(json['streak_days']),
      bestDay: best is Map ? DayPoint.fromJson(asMap(best)) : null,
      worstDay: worst is Map ? DayPoint.fromJson(asMap(worst)) : null,
    );
  }
}

class StatsOverview {
  const StatsOverview({
    required this.user,
    required this.range,
    required this.summary,
    required this.series,
    required this.byMedicine,
  });

  final StatsUser user;
  final StatsRange range;
  final StatsSummary summary;
  final List<DoseDay> series;
  final List<MedicineStat> byMedicine;

  factory StatsOverview.fromJson(Map<String, dynamic> json) {
    return StatsOverview(
      user: StatsUser.fromJson(asMap(json['user'])),
      range: StatsRange.fromJson(asMap(json['range'])),
      summary: StatsSummary.fromJson(asMap(json['summary'])),
      series: asMapList(json['series']).map(DoseDay.fromJson).toList(),
      byMedicine: asMapList(json['by_medicine']).map(MedicineStat.fromJson).toList(),
    );
  }
}

class WeekStat {
  const WeekStat({
    required this.weekStart,
    required this.weekEnd,
    required this.label,
    required this.counts,
    required this.changePct,
  });

  final String weekStart;
  final String weekEnd;
  final String label;
  final DoseCounts counts;
  final double changePct;

  factory WeekStat.fromJson(Map<String, dynamic> json) {
    return WeekStat(
      weekStart: asString(json['week_start']),
      weekEnd: asString(json['week_end']),
      label: asString(json['label']),
      counts: DoseCounts.fromJson(json),
      changePct: asDouble(json['change_pct']),
    );
  }
}

class WeeklyAdherence {
  const WeeklyAdherence({
    required this.weeks,
    required this.averagePct,
    this.bestWeek,
  });

  final List<WeekStat> weeks;
  final double averagePct;
  final WeekStat? bestWeek;

  factory WeeklyAdherence.fromJson(Map<String, dynamic> json) {
    final dynamic best = json['best_week'];
    return WeeklyAdherence(
      weeks: asMapList(json['weeks']).map(WeekStat.fromJson).toList(),
      averagePct: asDouble(json['average_pct']),
      bestWeek: best is Map ? WeekStat.fromJson(asMap(best)) : null,
    );
  }
}

class DoseHistoryItem {
  const DoseHistoryItem({
    required this.date,
    required this.time,
    required this.weekday,
    required this.status,
    required this.takenAt,
  });

  final String date;
  final String time;
  final String weekday;
  final String status;
  final String takenAt;

  factory DoseHistoryItem.fromJson(Map<String, dynamic> json) {
    return DoseHistoryItem(
      date: asString(json['date']),
      time: asString(json['time']),
      weekday: asString(json['weekday']),
      status: asString(json['status']),
      takenAt: asString(json['taken_at']),
    );
  }

  String get statusLabel {
    switch (status) {
      case 'taken':
        return 'تم أخذها';
      case 'missed':
        return 'فائتة';
      case 'skipped':
        return 'تم تخطيها';
      default:
        return 'لم يحن موعدها';
    }
  }
}

class MedicineDetail {
  const MedicineDetail({
    required this.medicineId,
    required this.name,
    required this.dosage,
    required this.times,
    required this.rangeFrom,
    required this.rangeTo,
    required this.counts,
    required this.series,
    required this.history,
  });

  final int medicineId;
  final String name;
  final String dosage;
  final List<String> times;
  final String rangeFrom;
  final String rangeTo;
  final DoseCounts counts;
  final List<DoseDay> series;
  final List<DoseHistoryItem> history;

  factory MedicineDetail.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> medicine = asMap(json['medicine']);
    final Map<String, dynamic> range = asMap(json['range']);
    final dynamic times = medicine['times'];
    return MedicineDetail(
      medicineId: asInt(medicine['id']),
      name: asString(medicine['name']),
      dosage: asString(medicine['dosage']),
      times: times is List ? times.map(asString).toList() : <String>[],
      rangeFrom: asString(range['from']),
      rangeTo: asString(range['to']),
      counts: DoseCounts.fromJson(asMap(json['summary'])),
      series: asMapList(json['series']).map(DoseDay.fromJson).toList(),
      history: asMapList(json['history']).map(DoseHistoryItem.fromJson).toList(),
    );
  }
}

class MonthlyReport {
  const MonthlyReport({
    required this.patientName,
    required this.periodFrom,
    required this.periodTo,
    required this.periodLabel,
    required this.counts,
    required this.streakDays,
    required this.byMedicine,
    required this.series,
    required this.generatedAt,
    required this.text,
  });

  final String patientName;
  final String periodFrom;
  final String periodTo;
  final String periodLabel;
  final DoseCounts counts;
  final int streakDays;
  final List<MedicineStat> byMedicine;
  final List<DoseDay> series;
  final String generatedAt;
  final String text;

  factory MonthlyReport.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> patient = asMap(json['patient']);
    final Map<String, dynamic> period = asMap(json['period']);
    final Map<String, dynamic> summary = asMap(json['summary']);
    return MonthlyReport(
      patientName: asString(patient['full_name']),
      periodFrom: asString(period['from']),
      periodTo: asString(period['to']),
      periodLabel: asString(period['label']),
      counts: DoseCounts.fromJson(summary),
      streakDays: asInt(summary['streak_days']),
      byMedicine: asMapList(json['by_medicine']).map(MedicineStat.fromJson).toList(),
      series: asMapList(json['series']).map(DoseDay.fromJson).toList(),
      generatedAt: asString(json['generated_at']),
      text: asString(json['text']),
    );
  }
}

class SavedReport {
  const SavedReport({
    required this.id,
    required this.label,
    required this.periodStart,
    required this.periodEnd,
    required this.adherencePct,
    required this.total,
    required this.taken,
    required this.missed,
    required this.generatedAt,
  });

  final int id;
  final String label;
  final String periodStart;
  final String periodEnd;
  final double adherencePct;
  final int total;
  final int taken;
  final int missed;
  final String generatedAt;

  factory SavedReport.fromJson(Map<String, dynamic> json) {
    return SavedReport(
      id: asInt(json['id']),
      label: asString(json['label']),
      periodStart: asString(json['period_start']),
      periodEnd: asString(json['period_end']),
      adherencePct: asDouble(json['adherence_pct']),
      total: asInt(json['total']),
      taken: asInt(json['taken']),
      missed: asInt(json['missed']),
      generatedAt: asString(json['generated_at']),
    );
  }
}

/// مريض متابع من شاشة M6 (family_patients_list).
class FamilyPatient {
  const FamilyPatient({required this.patientId, required this.patientName});

  final int patientId;
  final String patientName;

  factory FamilyPatient.fromJson(Map<String, dynamic> json) {
    return FamilyPatient(
      patientId: asInt(json['patient_id']),
      patientName: asString(json['patient_name']),
    );
  }
}
