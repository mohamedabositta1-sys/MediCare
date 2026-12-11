// ============================================================
//  الرسوم البيانية - مرسومة بـ Flutter نفسه (مفيش package زيادة)
// ============================================================
import 'package:flutter/material.dart';

import 'stats_models.dart';
import 'widgets.dart';

/// دايرة النسبة الكبيرة.
class AdherenceGauge extends StatelessWidget {
  const AdherenceGauge({
    super.key,
    required this.pct,
    this.size = 148,
    this.label = 'نسبة الالتزام',
    this.note,
  });

  final double pct;
  final double size;
  final String label;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final Color color = colorForPct(pct);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: (pct / 100).clamp(0.0, 1.0),
              strokeWidth: 12,
              backgroundColor: softGreen,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              strokeCap: StrokeCap.round,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '${pctText(pct)}%',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: color),
              ),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(fontSize: 11, color: grayText)),
              if (note != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(note!, style: const TextStyle(fontSize: 10, color: grayText)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// أعمدة يومية: كل عمود = يوم، ارتفاعه = نسبة الالتزام.
class DailyBarChart extends StatelessWidget {
  const DailyBarChart({
    super.key,
    required this.days,
    this.height = 150,
    this.showWeekday = false,
  });

  final List<DoseDay> days;
  final double height;
  final bool showWeekday;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return const SizedBox.shrink();
    }
    final bool dense = days.length > 10;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: days.map((DoseDay day) {
              final double factor = day.counts.due == 0 ? 0 : (day.counts.adherencePct / 100).clamp(0.0, 1.0);
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: dense ? 1 : 3),
                  child: Column(
                    children: <Widget>[
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: factor == 0 ? 0.02 : factor,
                            child: Container(
                              decoration: BoxDecoration(
                                color: day.counts.due == 0 ? lineColor : colorForPct(day.counts.adherencePct),
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        showWeekday ? day.weekday : '${day.day}',
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: TextStyle(fontSize: dense ? 8 : 10, color: grayText),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

/// خط بيوضح نسبة الالتزام أسبوع بأسبوع.
class WeeklyTrendChart extends StatelessWidget {
  const WeeklyTrendChart({super.key, required this.weeks, this.height = 140});

  final List<WeekStat> weeks;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (weeks.isEmpty) {
      return const SizedBox.shrink();
    }
    final List<double> values = weeks.map((WeekStat week) => week.counts.adherencePct).toList();
    return Column(
      children: <Widget>[
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _TrendPainter(values: values, color: brandGreen)),
        ),
        const SizedBox(height: 6),
        Row(
          children: weeks
              .map((WeekStat week) => Expanded(
                    child: Text(
                      week.label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 9, color: grayText),
                    ),
                  ))
              .toList(),
        ),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) {
      return;
    }
    const double left = 8;
    const double right = 8;
    const double top = 12;
    const double bottom = 8;
    final double width = size.width - left - right;
    final double height = size.height - top - bottom;

    final Paint grid = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    for (final double pct in <double>[0, 50, 100]) {
      final double y = top + height - (height * pct / 100);
      canvas.drawLine(Offset(left, y), Offset(left + width, y), grid);
    }

    final double step = values.length == 1 ? 0 : width / (values.length - 1);
    final Path path = Path();
    final List<Offset> points = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final double x = left + step * i;
      final double y = top + height - (height * values[i].clamp(0, 100) / 100);
      points.add(Offset(x, y));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );

    for (final Offset point in points) {
      canvas.drawCircle(point, 4, Paint()..color = Colors.white);
      canvas.drawCircle(
        point,
        4,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.color != color;
  }
}

/// سطر دواء واحد: الاسم + شريط النسبة + التفاصيل.
class MedicineProgressRow extends StatelessWidget {
  const MedicineProgressRow({super.key, required this.medicine, this.onTap});

  final MedicineStat medicine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = colorForPct(medicine.counts.adherencePct);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    medicine.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                Text(
                  '${pctText(medicine.counts.adherencePct)}%',
                  style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                if (onTap != null) const Icon(Icons.chevron_left, size: 18, color: grayText),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (medicine.counts.adherencePct / 100).clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: softGreen,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${medicine.counts.taken} من ${medicine.counts.due} جرعة'
              '${medicine.counts.missed > 0 ? ' • فاتت ${medicine.counts.missed}' : ''}',
              style: const TextStyle(fontSize: 11, color: grayText),
            ),
          ],
        ),
      ),
    );
  }
}
