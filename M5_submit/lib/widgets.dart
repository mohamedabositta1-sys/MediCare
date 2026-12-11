// ============================================================
//  عناصر الواجهة المشتركة (نفس ألوان M6 بالظبط)
// ============================================================
import 'package:flutter/material.dart';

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

/// لون النسبة: أحمر تحت 50، برتقالي لحد 79، أخضر فوق كده.
Color colorForPct(double pct) {
  if (pct >= 80) return brandGreen;
  if (pct >= 50) return amberText;
  return redText;
}

Color softForPct(double pct) {
  if (pct >= 80) return greenSoft;
  if (pct >= 50) return amberSoft;
  return redSoft;
}

String pctText(double pct) {
  final String text = pct.toStringAsFixed(1);
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}

/// كارت أبيض بحدود خفيفة - نفس whiteCard في M6.
Widget whiteCard({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) {
  return Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: lineColor),
    ),
    child: child,
  );
}

Widget sectionTitle(String text) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: brandGreen),
    ),
  );
}

/// مربع رقم صغير: تم أخذها / فائتة / تم تخطيها.
Widget statTile({
  required IconData icon,
  required String label,
  required String value,
  required Color color,
  required Color background,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(14)),
    child: Column(
      children: <Widget>[
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11, color: grayText)),
      ],
    ),
  );
}

Widget statusChip(String label, Color color, Color background) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
    child: Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold)),
  );
}

Widget errorBox(String message, {VoidCallback? onRetry}) {
  return whiteCard(
    child: Column(
      children: <Widget>[
        const Icon(Icons.cloud_off, color: redText, size: 32),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: redText, height: 1.5),
        ),
        if (onRetry != null) ...<Widget>[
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('حاولي تاني')),
        ],
      ],
    ),
  );
}

Widget emptyBox(String title, String message) {
  return whiteCard(
    child: Column(
      children: <Widget>[
        const Icon(Icons.bar_chart, color: grayText, size: 32),
        const SizedBox(height: 8),
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(message, textAlign: TextAlign.center, style: const TextStyle(color: grayText, height: 1.5)),
      ],
    ),
  );
}
