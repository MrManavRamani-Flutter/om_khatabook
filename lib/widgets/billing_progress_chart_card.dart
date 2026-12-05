import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../models/challan_entry.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

enum ProgressGranularity {
  day('Day Wise'),
  week('Week Wise'),
  month('Month Wise'),
  year('Year Wise'),
  custom('Custom');

  final String label;
  const ProgressGranularity(this.label);
}

class _ProgressBucket {
  final String label;
  final double billed;
  final double collected;
  final int count;

  const _ProgressBucket({
    required this.label,
    required this.billed,
    required this.collected,
    required this.count,
  });
}

class BillingProgressChartCard extends StatefulWidget {
  final List<ChallanEntry> challans;

  const BillingProgressChartCard({super.key, required this.challans});

  @override
  State<BillingProgressChartCard> createState() =>
      _BillingProgressChartCardState();
}

class _BillingProgressChartCardState extends State<BillingProgressChartCard> {
  ProgressGranularity _granularity = ProgressGranularity.month;
  DateTimeRange? _customRange;
  int? _selectedIndex;

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final initial = _customRange ??
        DateTimeRange(
          start: now.subtract(const Duration(days: 29)),
          end: now,
        );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: initial,
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _granularity = ProgressGranularity.custom;
        _selectedIndex = null;
      });
    }
  }

  List<_ProgressBucket> _buildBuckets() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final active = widget.challans.where((c) => !c.isDeleted).toList();

    switch (_granularity) {
      case ProgressGranularity.day:
        return List.generate(14, (i) {
          final day = today.subtract(Duration(days: 13 - i));
          final items = active.where((c) =>
              c.date.year == day.year &&
              c.date.month == day.month &&
              c.date.day == day.day);
          return _sumBucket(DateFormat('dd MMM').format(day), items);
        });

      case ProgressGranularity.week:
        final startOfCurrentWeek =
            today.subtract(Duration(days: today.weekday - 1));
        return List.generate(8, (i) {
          final weekStart =
              startOfCurrentWeek.subtract(Duration(days: (7 - i) * 7));
          final weekEnd = weekStart.add(const Duration(days: 6));
          final items = active.where((c) {
            final d = DateTime(c.date.year, c.date.month, c.date.day);
            return !d.isBefore(weekStart) && !d.isAfter(weekEnd);
          });
          return _sumBucket(DateFormat('dd/MM').format(weekStart), items);
        });

      case ProgressGranularity.month:
        return List.generate(8, (i) {
          final monthDate = DateTime(today.year, today.month - (7 - i), 1);
          final items = active.where((c) =>
              c.date.year == monthDate.year && c.date.month == monthDate.month);
          return _sumBucket(DateFormat('MMM yy').format(monthDate), items);
        });

      case ProgressGranularity.year:
        final years = active.map((c) => c.date.year).toSet().toList()..sort();
        final currentYear = today.year;
        final minYear = years.isEmpty
            ? currentYear - 2
            : math.min(years.first, currentYear - 2);
        final maxYear =
            years.isEmpty ? currentYear : math.max(years.last, currentYear);
        final list = <_ProgressBucket>[];
        for (int y = minYear; y <= maxYear; y++) {
          final items = active.where((c) => c.date.year == y);
          list.add(_sumBucket('$y', items));
        }
        return list;

      case ProgressGranularity.custom:
        final range = _customRange ??
            DateTimeRange(
              start: today.subtract(const Duration(days: 29)),
              end: today,
            );
        final start =
            DateTime(range.start.year, range.start.month, range.start.day);
        final end = DateTime(range.end.year, range.end.month, range.end.day);
        final totalDays = end.difference(start).inDays + 1;

        if (totalDays <= 31) {
          return List.generate(totalDays, (i) {
            final day = start.add(Duration(days: i));
            final items = active.where((c) =>
                c.date.year == day.year &&
                c.date.month == day.month &&
                c.date.day == day.day);
            return _sumBucket(DateFormat('dd/MM').format(day), items);
          });
        } else if (totalDays <= 140) {
          final buckets = <_ProgressBucket>[];
          var cursor = start;
          while (!cursor.isAfter(end)) {
            final bucketEnd = cursor.add(const Duration(days: 6));
            final actualEnd = bucketEnd.isAfter(end) ? end : bucketEnd;
            final items = active.where((c) {
              final d = DateTime(c.date.year, c.date.month, c.date.day);
              return !d.isBefore(cursor) && !d.isAfter(actualEnd);
            });
            buckets.add(_sumBucket(DateFormat('dd/MM').format(cursor), items));
            cursor = cursor.add(const Duration(days: 7));
          }
          return buckets;
        } else {
          final buckets = <_ProgressBucket>[];
          var cursor = DateTime(start.year, start.month, 1);
          final endMonth = DateTime(end.year, end.month, 1);
          while (!cursor.isAfter(endMonth)) {
            final items = active.where((c) {
              final d = DateTime(c.date.year, c.date.month, c.date.day);
              return d.year == cursor.year &&
                  d.month == cursor.month &&
                  !d.isBefore(start) &&
                  !d.isAfter(end);
            });
            buckets.add(_sumBucket(DateFormat('MMM yy').format(cursor), items));
            cursor = DateTime(cursor.year, cursor.month + 1, 1);
          }
          return buckets;
        }
    }
  }

  _ProgressBucket _sumBucket(String label, Iterable<ChallanEntry> items) {
    double billed = 0;
    double collected = 0;
    int count = 0;
    for (final c in items) {
      billed += c.finalAmount;
      if (c.paymentOption == PaymentOption.cash) {
        collected += c.paidAmount;
      } else if (c.chequeDetails?.status == ChequeStatus.cleared) {
        collected += c.finalAmount;
      }
      count++;
    }
    return _ProgressBucket(
      label: label,
      billed: billed,
      collected: collected,
      count: count,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final buckets = _buildBuckets();
    final totalBilled = buckets.fold(0.0, (s, b) => s + b.billed);
    final totalCollected = buckets.fold(0.0, (s, b) => s + b.collected);

    // Trend comparison: last non-zero (or last) vs previous bucket
    double currentVal = buckets.isNotEmpty ? buckets.last.billed : 0;
    double prevVal = buckets.length >= 2 ? buckets[buckets.length - 2].billed : 0;
    if (buckets.length >= 2 && currentVal == 0 && prevVal == 0) {
      // Compare second half vs first half if trailing buckets are empty
      final mid = buckets.length ~/ 2;
      prevVal = buckets.take(mid).fold(0.0, (s, b) => s + b.billed);
      currentVal = buckets.skip(mid).fold(0.0, (s, b) => s + b.billed);
    }

    final diff = currentVal - prevVal;
    final double pctChange = prevVal > 0
        ? (diff / prevVal) * 100.0
        : (currentVal > 0 ? 100.0 : 0.0);
    final bool isUp = diff > 0.01;
    final bool isDown = diff < -0.01;
    final trendColor = isUp
        ? AppColors.successText
        : (isDown ? AppColors.warningText : Colors.grey);

    final selectedBucket = (_selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < buckets.length)
        ? buckets[_selectedIndex!]
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER + TREND BADGE
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.show_chart_rounded, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Business Progress Chart',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _granularity == ProgressGranularity.custom &&
                                  _customRange != null
                              ? 'Custom: ${Formatters.date(_customRange!.start)} - ${Formatters.date(_customRange!.end)}'
                              : 'Track whether billing & collections are going Up or Down',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? AppColors.darkMutedText
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: trendColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: trendColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isUp
                            ? Icons.trending_up_rounded
                            : (isDown
                                ? Icons.trending_down_rounded
                                : Icons.trending_flat_rounded),
                        size: 16,
                        color: trendColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isUp
                            ? 'UP +${pctChange.abs().toStringAsFixed(1)}%'
                            : (isDown
                                ? 'DOWN -${pctChange.abs().toStringAsFixed(1)}%'
                                : 'STEADY 0.0%'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: trendColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // GRANULARITY FILTER PILLS
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ProgressGranularity.values.map((g) {
                final selected = _granularity == g;
                return ChoiceChip(
                  label: Text(g.label),
                  selected: selected,
                  selectedColor: AppColors.primary.withValues(alpha: 0.2),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected
                        ? (isDark ? AppColors.primaryLight : AppColors.primary)
                        : null,
                  ),
                  onSelected: (_) {
                    if (g == ProgressGranularity.custom) {
                      _pickCustomRange();
                    } else {
                      setState(() {
                        _granularity = g;
                        _selectedIndex = null;
                      });
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // LEGEND & PERIOD TOTALS
            Wrap(
              spacing: 16,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _legendDot(AppColors.primary,
                    'Billed (${Formatters.currency(totalBilled)})'),
                _legendDot(AppColors.successText,
                    'Collected (${Formatters.currency(totalCollected)})'),
                if (selectedBucket != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${selectedBucket.label}: Billed ${Formatters.currency(selectedBucket.billed)} • Collected ${Formatters.currency(selectedBucket.collected)} (${selectedBucket.count} entries)',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.primaryLight : AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // CHART CANVAS
            SizedBox(
              height: 230,
              width: double.infinity,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return GestureDetector(
                    onTapDown: (details) {
                      if (buckets.isEmpty) return;
                      const leftPad = 56.0;
                      const rightPad = 12.0;
                      final plotW =
                          (constraints.maxWidth - leftPad - rightPad)
                              .clamp(1.0, double.infinity);
                      final relX = details.localPosition.dx - leftPad;
                      if (relX < 0 || relX > plotW) return;
                      final idx = ((relX / plotW) * buckets.length)
                          .floor()
                          .clamp(0, buckets.length - 1);
                      setState(() {
                        _selectedIndex = _selectedIndex == idx ? null : idx;
                      });
                    },
                    child: CustomPaint(
                      painter: _ProgressChartPainter(
                        buckets: buckets,
                        primaryColor: isDark
                            ? AppColors.primaryLight
                            : AppColors.primary,
                        collectedColor: AppColors.successText,
                        gridColor: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.08),
                        textColor: isDark
                            ? AppColors.darkMutedText
                            : Colors.grey.shade700,
                        selectedIndex: _selectedIndex,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _ProgressChartPainter extends CustomPainter {
  final List<_ProgressBucket> buckets;
  final Color primaryColor;
  final Color collectedColor;
  final Color gridColor;
  final Color textColor;
  final int? selectedIndex;

  _ProgressChartPainter({
    required this.buckets,
    required this.primaryColor,
    required this.collectedColor,
    required this.gridColor,
    required this.textColor,
    this.selectedIndex,
  });

  String _compactMoney(double val) {
    if (val >= 10000000) return '₹${(val / 10000000).toStringAsFixed(1)}Cr';
    if (val >= 100000) return '₹${(val / 100000).toStringAsFixed(1)}L';
    if (val >= 1000) return '₹${(val / 1000).toStringAsFixed(0)}K';
    return '₹${val.toStringAsFixed(0)}';
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;

    const leftPad = 56.0;
    const rightPad = 12.0;
    const topPad = 14.0;
    const bottomPad = 28.0;

    final plotW = size.width - leftPad - rightPad;
    final plotH = size.height - topPad - bottomPad;
    if (plotW <= 0 || plotH <= 0) return;

    final rawMax = buckets.fold<double>(
      0.0,
      (m, b) => math.max(m, math.max(b.billed, b.collected)),
    );
    final maxVal = rawMax <= 0 ? 1000.0 : rawMax * 1.15;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    // Draw 4 horizontal grid lines & Y-axis labels
    const steps = 4;
    for (int i = 0; i <= steps; i++) {
      final ratio = i / steps;
      final y = topPad + plotH * (1 - ratio);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + plotW, y), gridPaint);

      final labelVal = maxVal * ratio;
      final tp = TextPainter(
        text: TextSpan(
          text: _compactMoney(labelVal),
          style: TextStyle(fontSize: 10, color: textColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y - tp.height / 2));
    }

    final slotW = plotW / buckets.length;
    final barW = math.min(22.0, slotW * 0.34);

    final linePoints = <Offset>[];

    for (int i = 0; i < buckets.length; i++) {
      final b = buckets[i];
      final cx = leftPad + slotW * (i + 0.5);
      final isSel = selectedIndex == i;

      // Billed bar
      final billedH = (b.billed / maxVal) * plotH;
      final billedRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - barW - 1, topPad + plotH - billedH, barW, billedH),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        billedRect,
        Paint()
          ..color = primaryColor.withValues(alpha: isSel ? 0.55 : 0.28),
      );

      // Collected bar
      final colH = (b.collected / maxVal) * plotH;
      final colRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx + 1, topPad + plotH - colH, barW, colH),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        colRect,
        Paint()
          ..color = collectedColor.withValues(alpha: isSel ? 0.85 : 0.55),
      );

      linePoints.add(Offset(cx, topPad + plotH - billedH));

      // X-axis label (skip every other if crowded)
      final showLabel = buckets.length <= 10 || i.isEven || i == buckets.length - 1;
      if (showLabel) {
        final tp = TextPainter(
          text: TextSpan(
            text: b.label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
              color: isSel ? primaryColor : textColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, topPad + plotH + 8));
      }
    }

    // Trend line across Billed points
    if (linePoints.length >= 2) {
      final path = Path()..moveTo(linePoints.first.dx, linePoints.first.dy);
      for (int i = 1; i < linePoints.length; i++) {
        path.lineTo(linePoints[i].dx, linePoints[i].dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = primaryColor
          ..strokeWidth = 2.2
          ..style = PaintingStyle.stroke,
      );
    }

    // Data point dots
    for (int i = 0; i < linePoints.length; i++) {
      final pt = linePoints[i];
      final isSel = selectedIndex == i;
      canvas.drawCircle(
        pt,
        isSel ? 5.0 : 3.5,
        Paint()..color = primaryColor,
      );
      canvas.drawCircle(
        pt,
        isSel ? 2.2 : 1.5,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressChartPainter oldDelegate) {
    return oldDelegate.buckets != buckets ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.primaryColor != primaryColor;
  }
}
