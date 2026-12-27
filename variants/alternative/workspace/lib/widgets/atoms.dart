import 'package:flutter/material.dart';

import '../theme.dart';

/// Formats integer cents as `$123.45` (negative values as `-$12.00`).
String money(int cents) {
  final int magnitude = cents < 0 ? -cents : cents;
  final StringBuffer out = StringBuffer();
  if (cents < 0) out.write('-');
  out.write(r'$');
  out.write(magnitude ~/ 100);
  out.write('.');
  final int centsPart = magnitude % 100;
  if (centsPart < 10) out.write('0');
  out.write(centsPart);
  return out.toString();
}

/// A small rounded label used for statuses and facts.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.background, this.foreground});

  final String text;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? HushpineColors.pineSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: foreground ?? HushpineColors.pine,
        ),
      ),
    );
  }
}

/// Calm inline message used for validation and confirmations.
class Notice extends StatelessWidget {
  const Notice(this.message, {super.key, this.tone = NoticeTone.error, this.icon});

  final String message;
  final NoticeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bool error = tone == NoticeTone.error;
    final bool success = tone == NoticeTone.success;
    final Color bg = error
        ? HushpineColors.roseSoft
        : success
            ? HushpineColors.pineSoft
            : HushpineColors.amberSoft;
    final Color fg = error
        ? HushpineColors.rose
        : success
            ? HushpineColors.pine
            : HushpineColors.amber;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon ?? (error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded),
              size: 19, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: fg, fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}

enum NoticeTone { error, info, success }

/// Human-readable night range such as `Sep 1 to Sep 4` (ASCII hyphen-safe on
/// every bundled font; Roboto has no arrow glyph).
String dayRange(DateTime checkIn, DateTime checkOut) {
  const List<String> months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  String d(DateTime x) => '${months[x.month - 1]} ${x.day}';
  return '${d(checkIn)} - ${d(checkOut)}';
}

/// `4 nights` / `1 night`.
String nightsLabel(int nights) => '$nights ${nights == 1 ? 'night' : 'nights'}';

/// A thin divider in the house line colour.
class HairLine extends StatelessWidget {
  const HairLine({super.key});

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, color: HushpineColors.line);
}

/// A labelled money row used on summaries and receipts.
class MoneyRow extends StatelessWidget {
  const MoneyRow(this.label, this.amount, {super.key, this.emphasize = false, this.negative = false});

  final String label;
  final int amount;
  final bool emphasize;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: emphasize ? 10 : 4, bottom: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: emphasize ? 16 : 13.5,
                fontWeight: emphasize ? FontWeight.w800 : FontWeight.w500,
                color: emphasize ? HushpineColors.ink : HushpineColors.muted,
              ),
            ),
          ),
          Text(
            negative ? '-${money(amount)}' : money(amount),
            style: TextStyle(
              fontSize: emphasize ? 19 : 14,
              fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
              color: emphasize ? HushpineColors.pine : HushpineColors.ink,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
