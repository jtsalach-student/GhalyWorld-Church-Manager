import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/design_tokens.dart' show DesignTokens;

/// Supported visual representations for interactive charts.
enum ChartVisualType { areaLine, bar, stepLine, scatter }

/// Aggregation granularity used to keep charts readable as history grows.
enum ChartGranularity { auto, raw, monthly, quarterly }

/// Sliding time-window presets for large datasets.
enum ChartWindowPreset { last12, last24, last52, all }

class ChartDataPoint {
  final String label;
  final double value;
  final double? secondaryValue;

  const ChartDataPoint({
    required this.label,
    required this.value,
    this.secondaryValue,
  });
}

class ChartSeriesConfig {
  final String title;
  final String subtitle;
  final Color accentColor;
  final Color? secondaryColor;
  final String primarySeriesName;
  final String? secondarySeriesName;
  final String Function(double value) valueFormatter;
  final String Function(double value)? secondaryValueFormatter;
  final bool sumOnAggregate;
  final bool sharedScale;
  final ChartVisualType initialChartType;
  final List<ChartDataPoint> points;

  const ChartSeriesConfig({
    required this.title,
    required this.subtitle,
    required this.accentColor,
    this.secondaryColor,
    required this.primarySeriesName,
    this.secondarySeriesName,
    required this.valueFormatter,
    this.secondaryValueFormatter,
    this.sumOnAggregate = false,
    this.sharedScale = true,
    this.initialChartType = ChartVisualType.areaLine,
    required this.points,
  });
}

const _monthShortNames = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

final _isoYearMonthRegex = RegExp(r'^(\d{4})-(\d{2})');

/// Computes a clean human-readable axis ceiling >= [rawMax].
double computeNiceAxisMax(double rawMax) {
  if (!rawMax.isFinite || rawMax <= 0) return 10.0;
  final exp = (math.log(rawMax) / math.ln10).floor();
  final magnitude = math.pow(10.0, exp).toDouble();
  final fraction = rawMax / magnitude;
  const niceFractions = <double>[1.0, 1.2, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0];
  for (final nf in niceFractions) {
    if (fraction <= nf + 1e-9) {
      return nf * magnitude;
    }
  }
  return 10.0 * magnitude;
}

/// Resolves the effective granularity when [requested] is [ChartGranularity.auto].
ChartGranularity resolveEffectiveGranularity(
  ChartGranularity requested,
  int pointCount,
) {
  if (requested != ChartGranularity.auto) return requested;
  if (pointCount <= 120) return ChartGranularity.raw;
  if (pointCount <= 260) return ChartGranularity.monthly;
  return ChartGranularity.quarterly;
}

/// Slices [source] by [window] and aggregates into monthly/quarterly buckets
/// when requested (or automatically when data grows large), using sum for
/// financial amounts and arithmetic average for attendance headcounts.
List<ChartDataPoint> processChartPoints(
  List<ChartDataPoint> source, {
  required ChartWindowPreset window,
  required ChartGranularity granularity,
  required bool sumOnAggregate,
}) {
  if (source.isEmpty) return const [];

  final maxItems = switch (window) {
    ChartWindowPreset.last12 => 12,
    ChartWindowPreset.last24 => 24,
    ChartWindowPreset.last52 => 52,
    ChartWindowPreset.all => source.length,
  };
  final sliced = source.length > maxItems
      ? source.sublist(source.length - maxItems)
      : source;

  final effective = resolveEffectiveGranularity(granularity, sliced.length);
  if (effective == ChartGranularity.raw) {
    return sliced;
  }

  final buckets = <String, _AggregateBucket>{};
  var dateMatches = 0;

  for (final pt in sliced) {
    final m = _isoYearMonthRegex.firstMatch(pt.label.trim());
    if (m == null) continue;
    dateMatches += 1;
    final year = m.group(1)!;
    final monthNum = int.tryParse(m.group(2)!) ?? 1;
    final clampedMonth = monthNum.clamp(1, 12);

    late final String key;
    late final String displayLabel;
    if (effective == ChartGranularity.monthly) {
      key = '$year-${clampedMonth.toString().padLeft(2, '0')}';
      displayLabel = "${_monthShortNames[clampedMonth - 1]} '${year.substring(2)}";
    } else {
      final quarter = ((clampedMonth - 1) ~/ 3) + 1;
      key = '$year-Q$quarter';
      displayLabel = 'Q$quarter $year';
    }

    final bucket = buckets.putIfAbsent(
      key,
      () => _AggregateBucket(displayLabel: displayLabel),
    );
    bucket.primarySum += pt.value;
    bucket.primaryCount += 1;
    if (pt.secondaryValue != null) {
      bucket.secondarySum += pt.secondaryValue!;
      bucket.secondaryCount += 1;
    }
  }

  // If labels are categorical (e.g. branch names) rather than ISO dates, keep raw order.
  if (dateMatches == 0 || buckets.isEmpty) {
    return sliced;
  }

  final sortedKeys = buckets.keys.toList()..sort();
  return [
    for (final k in sortedKeys)
      () {
        final b = buckets[k]!;
        final val = sumOnAggregate || b.primaryCount == 0
            ? b.primarySum
            : b.primarySum / b.primaryCount;
        final sec = b.secondaryCount == 0
            ? null
            : (sumOnAggregate
                ? b.secondarySum
                : b.secondarySum / b.secondaryCount);
        return ChartDataPoint(
          label: b.displayLabel,
          value: val,
          secondaryValue: sec,
        );
      }(),
  ];
}

class _AggregateBucket {
  final String displayLabel;
  double primarySum = 0;
  int primaryCount = 0;
  double secondarySum = 0;
  int secondaryCount = 0;

  _AggregateBucket({required this.displayLabel});
}

/// Returns up to [maxTicks] evenly spaced indices in `[0, count - 1]`,
/// always including the first and last indices when [count] > 1.
List<int> selectSparseTickIndices(int count, int maxTicks) {
  if (count <= 0 || maxTicks <= 0) return const [];
  if (count == 1) return const [0];
  if (count <= maxTicks) {
    return List<int>.generate(count, (i) => i);
  }
  if (maxTicks == 1) return const [0];

  final result = <int>[];
  final step = (count - 1) / (maxTicks - 1);
  for (var i = 0; i < maxTicks; i++) {
    final idx = (i * step).round().clamp(0, count - 1);
    if (result.isEmpty || result.last != idx) {
      result.add(idx);
    }
  }
  if (result.last != count - 1) {
    result[result.length - 1] = count - 1;
  }
  return result;
}

/// Computes a trailing simple moving average over [values].
List<double> computeMovingAverage(List<double> values, {int window = 4}) {
  if (values.isEmpty) return const [];
  final w = math.max(1, window);
  final out = <double>[];
  double running = 0;
  for (var i = 0; i < values.length; i++) {
    running += values[i];
    if (i >= w) {
      running -= values[i - w];
    }
    final denom = math.min(i + 1, w);
    out.add(running / denom);
  }
  return out;
}

final _isoFullDateRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Aligns two raw `{label, value}` series by exact matching label (and sorts
/// chronologically when all labels are `YYYY-MM-DD` ISO dates), instead of
/// zipping by array index.
List<ChartDataPoint> alignPairedChartSeries(
  List<dynamic> rawLeft,
  List<dynamic> rawRight,
) {
  final leftMap = <String, double>{};
  final rightMap = <String, double>{};
  final orderedLabels = <String>[];
  final seen = <String>{};

  void ingest(List<dynamic> rawList, Map<String, double> target) {
    for (var i = 0; i < rawList.length; i++) {
      final rawItem = rawList[i];
      final item = rawItem is Map ? rawItem : const <dynamic, dynamic>{};
      final rawLabel = item['label']?.toString().trim() ?? '';
      final label = rawLabel.isEmpty ? 'Wk ${i + 1}' : rawLabel;
      final value = (item['value'] as num? ?? 0).toDouble();
      target[label] = (target[label] ?? 0.0) + value;
      if (seen.add(label)) {
        orderedLabels.add(label);
      }
    }
  }

  ingest(rawLeft, leftMap);
  ingest(rawRight, rightMap);

  if (orderedLabels.isNotEmpty && orderedLabels.every(_isoFullDateRegex.hasMatch)) {
    orderedLabels.sort();
  }

  return [
    for (final lbl in orderedLabels)
      ChartDataPoint(
        label: lbl,
        value: leftMap[lbl] ?? 0.0,
        secondaryValue: rightMap[lbl] ?? 0.0,
      ),
  ];
}

/// Interactive chart canvas with pointer hover tooltips, crosshair guide,
/// Y/X sparse axis ticks, optional trendline/point labels, and tap-to-expand.
class InteractiveChartCanvas extends StatefulWidget {
  final List<ChartDataPoint> points;
  final ChartVisualType chartType;
  final Color accentColor;
  final Color? secondaryColor;
  final String primarySeriesName;
  final String? secondarySeriesName;
  final String Function(double value) valueFormatter;
  final String Function(double value)? secondaryValueFormatter;
  final double height;
  final bool showGrid;
  final bool showYAxis;
  final bool showXAxis;
  final bool showMovingAverage;
  final bool showPointValues;
  final bool compactInline;
  final bool sharedScale;
  final List<double>? backdropValues;
  final VoidCallback? onTapExpand;
  final int maxXTicks;

  const InteractiveChartCanvas({
    super.key,
    required this.points,
    this.chartType = ChartVisualType.areaLine,
    required this.accentColor,
    this.secondaryColor,
    this.primarySeriesName = 'Value',
    this.secondarySeriesName,
    required this.valueFormatter,
    this.secondaryValueFormatter,
    this.height = 120,
    this.showGrid = true,
    this.showYAxis = false,
    this.showXAxis = true,
    this.showMovingAverage = false,
    this.showPointValues = false,
    this.compactInline = true,
    this.sharedScale = true,
    this.backdropValues,
    this.onTapExpand,
    this.maxXTicks = 5,
  });

  @override
  State<InteractiveChartCanvas> createState() => _InteractiveChartCanvasState();
}

class _InteractiveChartCanvasState extends State<InteractiveChartCanvas> {
  static const double _topPad = 10.0;
  static const double _bottomPad = 6.0;

  int? _hoveredIndex;

  bool get _hasSecondary => widget.points.any((p) => p.secondaryValue != null);
  bool get _useDualYAxis => _hasSecondary && !widget.sharedScale;
  double get _leftGutter => widget.showYAxis ? 56.0 : 4.0;
  double get _rightGutter => (widget.showYAxis && _useDualYAxis) ? 56.0 : 6.0;

  void _updateHover(Offset localPos, double totalWidth) {
    final pts = widget.points;
    if (pts.isEmpty) return;

    final plotWidth = math.max(1.0, totalWidth - _leftGutter - _rightGutter);
    final relX = (localPos.dx - _leftGutter).clamp(0.0, plotWidth);

    int nearest;
    if (pts.length == 1) {
      nearest = 0;
    } else if (widget.chartType == ChartVisualType.bar) {
      final idx = ((relX / plotWidth) * pts.length).floor();
      nearest = idx.clamp(0, pts.length - 1);
    } else {
      final idx = ((relX / plotWidth) * (pts.length - 1)).round();
      nearest = idx.clamp(0, pts.length - 1);
    }

    if (_hoveredIndex != nearest) {
      setState(() => _hoveredIndex = nearest);
    }
  }

  void _clearHover() {
    if (_hoveredIndex != null) {
      setState(() => _hoveredIndex = null);
    }
  }

  String _formatAxisNumber(double v) {
    final abs = v.abs();
    if (abs >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (abs >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    if (v == v.roundToDouble()) return '${v.round()}';
    return v.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final pts = widget.points;
    if (pts.isEmpty) {
      return SizedBox(
        height: widget.height + (widget.showXAxis ? 20 : 0),
        child: Center(
          child: Text(
            'No data points recorded yet',
            style: TextStyle(fontSize: 12, color: DesignTokens.inkMutedFor(context)),
          ),
        ),
      );
    }

    final isDark = DesignTokens.isDark(context);
    final secColor = widget.secondaryColor ?? DesignTokens.primary;
    final movingAvg = widget.showMovingAverage
        ? computeMovingAverage(pts.map((p) => p.value).toList())
        : const <double>[];

    double maxPrimary = 0.0;
    double maxSecondary = 0.0;
    for (final p in pts) {
      maxPrimary = math.max(maxPrimary, p.value);
      if (p.secondaryValue != null) {
        maxSecondary = math.max(maxSecondary, p.secondaryValue!);
      }
    }
    final double yMax = _useDualYAxis
        ? computeNiceAxisMax(maxPrimary)
        : computeNiceAxisMax(math.max(maxPrimary, maxSecondary));
    final double secondaryYMax = _useDualYAxis ? computeNiceAxisMax(maxSecondary) : yMax;
    const double yMin = 0.0;

    final tickIndices = selectSparseTickIndices(pts.length, widget.maxXTicks);

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 300.0;
        final plotWidth = math.max(1.0, totalWidth - _leftGutter - _rightGutter);
        final hoveredIdx = _hoveredIndex != null && _hoveredIndex! < pts.length
            ? _hoveredIndex
            : null;

        double pointCenterX(int idx) {
          if (pts.length <= 1) return _leftGutter + plotWidth / 2;
          if (widget.chartType == ChartVisualType.bar) {
            final slotW = plotWidth / pts.length;
            return _leftGutter + slotW * (idx + 0.5);
          }
          return _leftGutter + (plotWidth * idx) / (pts.length - 1);
        }

        final double? hoveredCenterX = hoveredIdx != null ? pointCenterX(hoveredIdx) : null;

        const tooltipWidth = 208.0;
        final double tooltipLeft = hoveredCenterX == null
            ? 8.0
            : (hoveredCenterX - tooltipWidth / 2)
                .clamp(4.0, math.max(4.0, totalWidth - tooltipWidth - 4.0))
                .toDouble();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: widget.height,
              width: double.infinity,
              child: MouseRegion(
                cursor: widget.onTapExpand != null
                    ? SystemMouseCursors.click
                    : SystemMouseCursors.precise,
                onHover: (e) => _updateHover(e.localPosition, totalWidth),
                onExit: (_) => _clearHover(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onTapExpand,
                  onLongPressStart: (d) => _updateHover(d.localPosition, totalWidth),
                  onLongPressMoveUpdate: (d) => _updateHover(d.localPosition, totalWidth),
                  onLongPressEnd: (_) => _clearHover(),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (widget.showYAxis)
                        Positioned(
                          left: 0,
                          top: math.max(0.0, _topPad - 6.0),
                          bottom: math.max(0.0, _bottomPad - 6.0),
                          width: _leftGutter - 6,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _formatAxisNumber(yMax),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesignTokens.tabularStyle.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: _useDualYAxis
                                      ? widget.accentColor
                                      : DesignTokens.inkMutedFor(context),
                                ),
                              ),
                              Text(
                                _formatAxisNumber(yMax / 2),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesignTokens.tabularStyle.copyWith(
                                  fontSize: 10,
                                  color: DesignTokens.inkMutedFor(context),
                                ),
                              ),
                              Text(
                                _formatAxisNumber(yMin),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesignTokens.tabularStyle.copyWith(
                                  fontSize: 10,
                                  color: DesignTokens.inkMutedFor(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (widget.showYAxis && _useDualYAxis)
                        Positioned(
                          right: 0,
                          top: math.max(0.0, _topPad - 6.0),
                          bottom: math.max(0.0, _bottomPad - 6.0),
                          width: _rightGutter - 6,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _formatAxisNumber(secondaryYMax),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesignTokens.tabularStyle.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: secColor,
                                ),
                              ),
                              Text(
                                _formatAxisNumber(secondaryYMax / 2),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesignTokens.tabularStyle.copyWith(
                                  fontSize: 10,
                                  color: secColor.withValues(alpha: 0.78),
                                ),
                              ),
                              Text(
                                '0',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesignTokens.tabularStyle.copyWith(
                                  fontSize: 10,
                                  color: DesignTokens.inkMutedFor(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Positioned.fill(
                        left: _leftGutter,
                        right: _rightGutter,
                        child: CustomPaint(
                          painter: _UnifiedInteractiveChartPainter(
                            points: pts,
                            chartType: widget.chartType,
                            accentColor: widget.accentColor,
                            secondaryColor: secColor,
                            movingAverage: movingAvg,
                            hoveredIndex: hoveredIdx,
                            showGrid: widget.showGrid,
                            showPointValues: widget.showPointValues,
                            compactInline: widget.compactInline,
                            sharedScale: widget.sharedScale,
                            isDark: isDark,
                            yMin: yMin,
                            yMax: yMax,
                            secondaryYMax: secondaryYMax,
                            topPad: _topPad,
                            bottomPad: _bottomPad,
                            formatCompactValue: _formatAxisNumber,
                          ),
                        ),
                      ),
                      if (hoveredIdx != null)
                        Positioned(
                          top: 4,
                          left: tooltipLeft,
                          width: math.min<double>(tooltipWidth, math.max<double>(120.0, totalWidth - 8.0)),
                          child: IgnorePointer(
                            child: _ChartHoverTooltip(
                              point: pts[hoveredIdx],
                              previousPoint: hoveredIdx > 0 ? pts[hoveredIdx - 1] : null,
                              primarySeriesName: widget.primarySeriesName,
                              secondarySeriesName: widget.secondarySeriesName,
                              accentColor: widget.accentColor,
                              secondaryColor: secColor,
                              valueFormatter: widget.valueFormatter,
                              secondaryValueFormatter: widget.secondaryValueFormatter,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.showXAxis && tickIndices.isNotEmpty) ...[
              const SizedBox(height: 6),
              SizedBox(
                height: 16,
                width: totalWidth,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var ti = 0; ti < tickIndices.length; ti++)
                      () {
                        final idx = tickIndices[ti];
                        final cx = pointCenterX(idx);
                        const lblW = 72.0;
                        final double left = tickIndices.length == 1
                            ? (totalWidth - lblW) / 2
                            : ti == 0
                                ? math.max(0.0, cx - 4.0)
                                : ti == tickIndices.length - 1
                                    ? math.min(totalWidth - lblW, cx - lblW + 4.0)
                                    : (cx - lblW / 2).clamp(0.0, math.max(0.0, totalWidth - lblW));
                        final TextAlign align = tickIndices.length == 1
                            ? TextAlign.center
                            : ti == 0
                                ? TextAlign.left
                                : ti == tickIndices.length - 1
                                    ? TextAlign.right
                                    : TextAlign.center;
                        return Positioned(
                          left: left,
                          top: 0,
                          width: lblW,
                          child: Text(
                            pts[idx].label,
                            maxLines: 1,
                            textAlign: align,
                            overflow: TextOverflow.ellipsis,
                            style: DesignTokens.tabularStyle.copyWith(
                              fontSize: 10.5,
                              fontWeight: hoveredIdx == idx ? FontWeight.w700 : FontWeight.w500,
                              color: hoveredIdx == idx
                                  ? DesignTokens.ink(context)
                                  : DesignTokens.inkMutedFor(context),
                            ),
                          ),
                        );
                      }(),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ChartHoverTooltip extends StatelessWidget {
  final ChartDataPoint point;
  final ChartDataPoint? previousPoint;
  final String primarySeriesName;
  final String? secondarySeriesName;
  final Color accentColor;
  final Color? secondaryColor;
  final String Function(double) valueFormatter;
  final String Function(double)? secondaryValueFormatter;

  const _ChartHoverTooltip({
    required this.point,
    this.previousPoint,
    required this.primarySeriesName,
    this.secondarySeriesName,
    required this.accentColor,
    this.secondaryColor,
    required this.valueFormatter,
    this.secondaryValueFormatter,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = DesignTokens.isDark(context);
    double? deltaPct;
    if (previousPoint != null) {
      final prev = previousPoint!.value;
      if (prev.abs() > 1e-6) {
        deltaPct = ((point.value - prev) / prev) * 100.0;
      } else if (point.value > 0) {
        deltaPct = 100.0;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xEC0F172A) : const Color(0xF5FFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.55),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x30000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  point.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.inkMutedFor(context),
                  ),
                ),
              ),
              if (deltaPct != null)
                Text(
                  '${deltaPct >= 0 ? '+' : ''}${deltaPct.toStringAsFixed(1)}%',
                  style: DesignTokens.tabularStyle.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: deltaPct >= 0 ? DesignTokens.success : DesignTokens.danger,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(shape: BoxShape.circle, color: accentColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$primarySeriesName: ${valueFormatter(point.value)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesignTokens.tabularStyle.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: DesignTokens.ink(context),
                  ),
                ),
              ),
            ],
          ),
          if (point.secondaryValue != null && secondarySeriesName != null) ...[
            const SizedBox(height: 3),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: secondaryColor ?? DesignTokens.primary,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$secondarySeriesName: ${(secondaryValueFormatter ?? valueFormatter)(point.secondaryValue!)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesignTokens.tabularStyle.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: DesignTokens.ink(context),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _UnifiedInteractiveChartPainter extends CustomPainter {
  final List<ChartDataPoint> points;
  final ChartVisualType chartType;
  final Color accentColor;
  final Color? secondaryColor;
  final List<double> movingAverage;
  final int? hoveredIndex;
  final bool showGrid;
  final bool showPointValues;
  final bool compactInline;
  final bool sharedScale;
  final bool isDark;
  final double yMin;
  final double yMax;
  final double secondaryYMax;
  final double topPad;
  final double bottomPad;
  final String Function(double) formatCompactValue;

  const _UnifiedInteractiveChartPainter({
    required this.points,
    required this.chartType,
    required this.accentColor,
    this.secondaryColor,
    required this.movingAverage,
    this.hoveredIndex,
    required this.showGrid,
    required this.showPointValues,
    required this.compactInline,
    required this.sharedScale,
    required this.isDark,
    required this.yMin,
    required this.yMax,
    required this.secondaryYMax,
    required this.topPad,
    required this.bottomPad,
    required this.formatCompactValue,
  });

  double _yForOnAxis(double v, double axisMax, double h) {
    final usableH = math.max(1.0, h - topPad - bottomPad);
    final span = math.max(1e-6, axisMax - yMin);
    final norm = ((v - yMin) / span).clamp(0.0, 1.0);
    return topPad + usableH * (1.0 - norm);
  }

  double _xFor(int i, int count, double w) {
    if (count <= 1) return w / 2;
    if (chartType == ChartVisualType.bar) {
      final slot = w / count;
      return slot * (i + 0.5);
    }
    return (w * i) / (count - 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final count = points.length;
    if (count == 0) return;

    final usableH = math.max(1.0, size.height - topPad - bottomPad);
    final baseY = topPad + usableH;

    if (showGrid) {
      final hGridPaint = Paint()
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFF0F172A).withValues(alpha: 0.08)
        ..strokeWidth = 1.0;
      for (final y in [topPad, topPad + usableH * 0.5, baseY]) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), hGridPaint);
      }

      if (!compactInline || count <= 18) {
        final vGuidePaint = Paint()
          ..color = isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFF0F172A).withValues(alpha: 0.07)
          ..strokeWidth = 1.0;
        final guideIndices = selectSparseTickIndices(count, compactInline ? 8 : 14);
        for (final i in guideIndices) {
          final x = _xFor(i, count, size.width);
          double y = topPad;
          while (y < baseY) {
            canvas.drawLine(
              Offset(x, y),
              Offset(x, math.min(baseY, y + 3)),
              vGuidePaint,
            );
            y += 7;
          }
        }
      }
    }

    final primaryOffsets = <Offset>[
      for (var i = 0; i < count; i++)
        Offset(_xFor(i, count, size.width), _yForOnAxis(points[i].value, yMax, size.height)),
    ];

    final hasSecondary = points.any((p) => p.secondaryValue != null);
    final secColor = secondaryColor ?? DesignTokens.primary;
    final secAxisMax = sharedScale ? yMax : secondaryYMax;
    final secondaryOffsets = <Offset>[
      if (hasSecondary)
        for (var i = 0; i < count; i++)
          Offset(
            _xFor(i, count, size.width),
            _yForOnAxis(points[i].secondaryValue ?? 0, secAxisMax, size.height),
          ),
    ];

    switch (chartType) {
      case ChartVisualType.areaLine:
        _drawLineSeries(canvas, size, baseY, primaryOffsets, accentColor, fill: true);
        if (hasSecondary) {
          _drawLineSeries(canvas, size, baseY, secondaryOffsets, secColor, fill: false);
        }
        break;
      case ChartVisualType.stepLine:
        _drawStepSeries(canvas, baseY, primaryOffsets, accentColor, fill: true);
        if (hasSecondary) {
          _drawStepSeries(canvas, baseY, secondaryOffsets, secColor, fill: false);
        }
        break;
      case ChartVisualType.bar:
        _drawBarSeries(canvas, size, baseY, count, secAxisMax);
        break;
      case ChartVisualType.scatter:
        _drawScatterSeries(canvas, primaryOffsets, accentColor);
        if (hasSecondary) {
          _drawScatterSeries(canvas, secondaryOffsets, secColor);
        }
        break;
    }

    // Optional Moving Average Trendline (computed on exact primary axis)
    if (movingAverage.length == count && count >= 2) {
      final avgOffsets = <Offset>[
        for (var i = 0; i < count; i++)
          Offset(_xFor(i, count, size.width), _yForOnAxis(movingAverage[i], yMax, size.height)),
      ];
      final trendPaint = Paint()
        ..color = DesignTokens.warning
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < avgOffsets.length - 1; i++) {
        _drawDashedSegment(canvas, avgOffsets[i], avgOffsets[i + 1], trendPaint);
      }
    }

    // Optional numeric labels above points when dense clutter is low
    if (showPointValues && count <= 24) {
      final labelStyle = TextStyle(
        fontSize: 9.5,
        fontWeight: FontWeight.w700,
        color: isDark ? Colors.white.withValues(alpha: 0.85) : const Color(0xFF334155),
      );
      for (var i = 0; i < count; i++) {
        final tp = TextPainter(
          text: TextSpan(text: formatCompactValue(points[i].value), style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        final p = primaryOffsets[i];
        tp.paint(
          canvas,
          Offset(
            (p.dx - tp.width / 2).clamp(0.0, math.max(0.0, size.width - tp.width)),
            math.max(0.0, p.dy - tp.height - 5),
          ),
        );
      }
    }

    // Crosshair & Active Point Highlight on Hover
    if (hoveredIndex != null && hoveredIndex! < count) {
      final hi = hoveredIndex!;
      final p = primaryOffsets[hi];

      final crossPaint = Paint()
        ..color = accentColor.withValues(alpha: 0.55)
        ..strokeWidth = 1.2;
      _drawDashedSegment(canvas, Offset(p.dx, topPad), Offset(p.dx, baseY), crossPaint);

      canvas.drawCircle(p, 7.5, Paint()..color = accentColor.withValues(alpha: 0.25));
      canvas.drawCircle(p, 4.2, Paint()..color = accentColor);
      canvas.drawCircle(
        p,
        2.0,
        Paint()..color = isDark ? DesignTokens.surface : Colors.white,
      );

      if (hasSecondary && hi < secondaryOffsets.length && points[hi].secondaryValue != null) {
        final sp = secondaryOffsets[hi];
        canvas.drawCircle(sp, 6.5, Paint()..color = secColor.withValues(alpha: 0.25));
        canvas.drawCircle(sp, 3.8, Paint()..color = secColor);
      }
    }
  }

  /// Exact vertex-to-vertex line & area fill (no Bezier smoothing distortion).
  void _drawLineSeries(
    Canvas canvas,
    Size size,
    double baseY,
    List<Offset> pts,
    Color color, {
    required bool fill,
  }) {
    if (pts.isEmpty) return;
    if (pts.length == 1) {
      canvas.drawCircle(pts.first, 4.5, Paint()..color = color);
      return;
    }

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }

    if (fill) {
      final areaPath = Path.from(path)
        ..lineTo(pts.last.dx, baseY)
        ..lineTo(pts.first.dx, baseY)
        ..close();
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.22),
            color.withValues(alpha: 0.01),
          ],
        ).createShader(Rect.fromLTRB(0, topPad, size.width, baseY));
      canvas.drawPath(areaPath, fillPaint);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = compactInline ? 2.1 : 2.6
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    if (!compactInline || pts.length <= 24) {
      final dotRadius = pts.length > 35 ? 2.1 : 3.0;
      final dotPaint = Paint()..color = color;
      for (final p in pts) {
        canvas.drawCircle(p, dotRadius, dotPaint);
      }
    }
  }

  void _drawStepSeries(
    Canvas canvas,
    double baseY,
    List<Offset> pts,
    Color color, {
    required bool fill,
  }) {
    if (pts.isEmpty) return;
    if (pts.length == 1) {
      canvas.drawCircle(pts.first, 4.5, Paint()..color = color);
      return;
    }
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final curr = pts[i];
      final next = pts[i + 1];
      path.lineTo(next.dx, curr.dy);
      path.lineTo(next.dx, next.dy);
    }

    if (fill) {
      final areaPath = Path.from(path)
        ..lineTo(pts.last.dx, baseY)
        ..lineTo(pts.first.dx, baseY)
        ..close();
      canvas.drawPath(
        areaPath,
        Paint()..color = color.withValues(alpha: 0.14),
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = compactInline ? 2.1 : 2.6
        ..style = PaintingStyle.stroke,
    );

    if (!compactInline || pts.length <= 24) {
      for (final p in pts) {
        canvas.drawCircle(p, 2.5, Paint()..color = color);
      }
    }
  }

  void _drawBarSeries(
    Canvas canvas,
    Size size,
    double baseY,
    int count,
    double secAxisMax,
  ) {
    final slotW = size.width / count;
    final hasSecondary = points.any((p) => p.secondaryValue != null);
    final secColor = secondaryColor ?? DesignTokens.primary;

    for (var i = 0; i < count; i++) {
      final isHovered = hoveredIndex == i;
      final p = points[i];
      final slotLeft = slotW * i;
      final barPad = math.max(1.5, slotW * 0.16);

      if (hasSecondary && p.secondaryValue != null) {
        final singleW = math.max(2.0, (slotW - barPad * 2.5) / 2);
        final y1 = _yForOnAxis(p.value, yMax, size.height);
        final y2 = _yForOnAxis(p.secondaryValue!, secAxisMax, size.height);
        final h1 = p.value <= 0 ? 1.0 : math.max(1.5, baseY - y1);
        final h2 = p.secondaryValue! <= 0 ? 1.0 : math.max(1.5, baseY - y2);
        final r1 = RRect.fromRectAndCorners(
          Rect.fromLTWH(slotLeft + barPad, baseY - h1, singleW, h1),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        );
        final r2 = RRect.fromRectAndCorners(
          Rect.fromLTWH(slotLeft + barPad + singleW + 2, baseY - h2, singleW, h2),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        );
        canvas.drawRRect(
          r1,
          Paint()..color = isHovered ? accentColor : accentColor.withValues(alpha: 0.85),
        );
        canvas.drawRRect(
          r2,
          Paint()..color = isHovered ? secColor : secColor.withValues(alpha: 0.85),
        );
      } else {
        final barW = math.max(3.0, slotW - barPad * 2);
        final y = _yForOnAxis(p.value, yMax, size.height);
        final barH = p.value <= 0 ? 1.0 : math.max(1.5, baseY - y);
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(slotLeft + barPad, baseY - barH, barW, barH),
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        );
        canvas.drawRRect(
          rect,
          Paint()..color = isHovered ? accentColor : accentColor.withValues(alpha: 0.80),
        );
      }
    }
  }

  void _drawScatterSeries(Canvas canvas, List<Offset> pts, Color color) {
    final radius = compactInline ? 3.5 : 5.0;
    for (final p in pts) {
      canvas.drawCircle(
        p,
        radius + 2.5,
        Paint()..color = color.withValues(alpha: 0.16),
      );
      canvas.drawCircle(p, radius, Paint()..color = color);
    }
  }

  void _drawDashedSegment(Canvas canvas, Offset a, Offset b, Paint paint) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist < 1) return;
    const dash = 4.0;
    const gap = 3.5;
    double traveled = 0;
    while (traveled < dist) {
      final startFrac = traveled / dist;
      final endFrac = math.min(1.0, (traveled + dash) / dist);
      canvas.drawLine(
        Offset(a.dx + dx * startFrac, a.dy + dy * startFrac),
        Offset(a.dx + dx * endFrac, a.dy + dy * endFrac),
        paint,
      );
      traveled += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _UnifiedInteractiveChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.chartType != chartType ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.showGrid != showGrid ||
        oldDelegate.showPointValues != showPointValues ||
        oldDelegate.sharedScale != sharedScale ||
        oldDelegate.movingAverage.length != movingAverage.length ||
        oldDelegate.isDark != isDark ||
        oldDelegate.yMax != yMax ||
        oldDelegate.secondaryYMax != secondaryYMax ||
        oldDelegate.yMin != yMin;
  }
}

/// Opens a full-screen chart inspector that expands from [sourceKey]'s card
/// with a macOS-style "genie into its cup" morph animation, returning back into
/// the exact source card when closed.
Future<void> showGenieChartInspector(
  BuildContext context, {
  required GlobalKey sourceKey,
  required ChartSeriesConfig config,
}) {
  final screenSize = MediaQuery.sizeOf(context);
  Rect sourceRect = Rect.fromCenter(
    center: Offset(screenSize.width / 2, screenSize.height / 2),
    width: math.min(340, screenSize.width * 0.8),
    height: 220,
  );

  final renderObj = sourceKey.currentContext?.findRenderObject();
  if (renderObj is RenderBox && renderObj.hasSize) {
    final topLeft = renderObj.localToGlobal(Offset.zero);
    sourceRect = topLeft & renderObj.size;
  }

  final reduceMotion = MediaQuery.disableAnimationsOf(context);

  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.transparent,
      transitionDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 480),
      reverseTransitionDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 420),
      pageBuilder: (_, _, _) => _EnlargedChartInspectorDialog(config: config),
      transitionsBuilder: (ctx, animation, _, child) {
        if (reduceMotion) {
          return Container(
            color: Colors.black54,
            padding: const EdgeInsets.all(20),
            child: child,
          );
        }

        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );

        final size = MediaQuery.sizeOf(ctx);
        final isWide = size.width >= 820;
        final insetH = isWide ? 32.0 : 12.0;
        final insetV = isWide ? 24.0 : 14.0;
        final targetRect = Rect.fromLTWH(
          insetH,
          insetV,
          math.max(280.0, size.width - insetH * 2),
          math.max(320.0, size.height - insetV * 2),
        );

        return AnimatedBuilder(
          animation: curved,
          builder: (_, _) {
            final t = curved.value.clamp(0.0, 1.0);
            final currentRect = Rect.lerp(sourceRect, targetRect, t)!;
            final anchorXNorm =
                ((sourceRect.center.dx - targetRect.left) / targetRect.width)
                    .clamp(0.12, 0.88);
            final cupBelow = sourceRect.center.dy >= targetRect.center.dy;
            final opacity = (t / 0.22).clamp(0.0, 1.0);
            final blurSigma = 8.0 * t;

            return Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(ctx).maybePop(),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: 0.56 * t),
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: currentRect,
                  child: Opacity(
                    opacity: opacity,
                    child: ClipPath(
                      clipper: _GenieCupClipper(
                        progress: t,
                        anchorXNorm: anchorXNorm,
                        cupAtBottom: cupBelow,
                        borderRadius: 22.0 * t + 16.0 * (1.0 - t),
                      ),
                      child: FittedBox(
                        fit: BoxFit.fill,
                        child: SizedBox(
                          width: targetRect.width,
                          height: targetRect.height,
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    ),
  );
}

/// Clips the transitioning inspector card along symmetric cubic Bezier funnel
/// walls so it visibly emerges from—and sucks back into—the source card cup.
class _GenieCupClipper extends CustomClipper<Path> {
  final double progress;
  final double anchorXNorm;
  final bool cupAtBottom;
  final double borderRadius;

  const _GenieCupClipper({
    required this.progress,
    required this.anchorXNorm,
    required this.cupAtBottom,
    required this.borderRadius,
  });

  @override
  Path getClip(Size size) {
    final pinch = math.sin(progress * math.pi) * 0.34;
    if (pinch <= 0.004) {
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Offset.zero & size,
            Radius.circular(borderRadius),
          ),
        );
    }

    final anchorX = size.width * anchorXNorm;
    final waistHalf = (size.width * 0.5) * (1.0 - pinch);
    final cupLeft = (anchorX - waistHalf).clamp(0.0, size.width * 0.48);
    final cupRight = (anchorX + waistHalf).clamp(size.width * 0.52, size.width);

    if (cupAtBottom) {
      return Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..cubicTo(
          size.width,
          size.height * 0.46,
          cupRight,
          size.height * 0.68,
          cupRight,
          size.height,
        )
        ..lineTo(cupLeft, size.height)
        ..cubicTo(
          cupLeft,
          size.height * 0.68,
          0,
          size.height * 0.46,
          0,
          0,
        )
        ..close();
    }

    return Path()
      ..moveTo(cupLeft, 0)
      ..lineTo(cupRight, 0)
      ..cubicTo(
        cupRight,
        size.height * 0.32,
        size.width,
        size.height * 0.54,
        size.width,
        size.height,
      )
      ..lineTo(0, size.height)
      ..cubicTo(
        0,
        size.height * 0.54,
        cupLeft,
        size.height * 0.32,
        cupLeft,
        0,
      )
      ..close();
  }

  @override
  bool shouldReclip(covariant _GenieCupClipper oldClipper) {
    return oldClipper.progress != progress ||
        oldClipper.anchorXNorm != anchorXNorm ||
        oldClipper.cupAtBottom != cupAtBottom ||
        oldClipper.borderRadius != borderRadius;
  }
}

class _EnlargedChartInspectorDialog extends StatefulWidget {
  final ChartSeriesConfig config;

  const _EnlargedChartInspectorDialog({required this.config});

  @override
  State<_EnlargedChartInspectorDialog> createState() =>
      _EnlargedChartInspectorDialogState();
}

class _EnlargedChartInspectorDialogState
    extends State<_EnlargedChartInspectorDialog> {
  late ChartVisualType _chartType;
  ChartWindowPreset _window = ChartWindowPreset.all;
  ChartGranularity _granularity = ChartGranularity.auto;
  bool _showMovingAverage = true;
  bool _showPointValues = false;
  double _zoom = 1.0;
  final ScrollController _chartHScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _chartType = widget.config.initialChartType;
  }

  @override
  void dispose() {
    _chartHScrollController.dispose();
    super.dispose();
  }

  String _granularityLabel(ChartGranularity g, int rawCount) {
    final effective = resolveEffectiveGranularity(g, rawCount);
    return switch (effective) {
      ChartGranularity.raw => 'Detailed ($rawCount pts)',
      ChartGranularity.monthly => 'Monthly roll-up',
      ChartGranularity.quarterly => 'Quarterly roll-up',
      ChartGranularity.auto => 'Auto',
    };
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final visiblePoints = processChartPoints(
      cfg.points,
      window: _window,
      granularity: _granularity,
      sumOnAggregate: cfg.sumOnAggregate,
    );

    final vals = visiblePoints.map((p) => p.value).toList();
    final total = vals.fold<double>(0, (a, b) => a + b);
    final avg = vals.isEmpty ? 0.0 : total / vals.length;
    final latest = vals.isEmpty ? 0.0 : vals.last;
    final peak = vals.isEmpty ? 0.0 : vals.reduce(math.max);
    final low = vals.isEmpty ? 0.0 : vals.reduce(math.min);
    final double? changePct = vals.length >= 2 && vals.first.abs() > 1e-6
        ? ((vals.last - vals.first) / vals.first) * 100.0
        : null;

    final isDark = DesignTokens.isDark(context);
    final surface = isDark ? DesignTokens.surface : Colors.white;
    final border = DesignTokens.borderFor(context);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Focus(
        autofocus: true,
        child: Material(
          color: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border, width: 1.4),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x45000000),
                  blurRadius: 36,
                  offset: Offset(0, 18),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: cfg.accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(LucideIcons.barChart3, size: 20, color: cfg.accentColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cfg.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                          Text(
                            '${cfg.subtitle} · ${_granularityLabel(_granularity, cfg.points.length)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: DesignTokens.inkMutedFor(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.tonalIcon(
                      key: const Key('genie-minimize-chart-btn'),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(LucideIcons.minimize2, size: 16),
                      label: const Text('Close'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Tools Bar (Chart Type, Time Window, Granularity, Trendline, Values, Zoom)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: DesignTokens.glassOverlay(context, 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SegmentedButton<ChartVisualType>(
                        segments: const [
                          ButtonSegment(
                            value: ChartVisualType.areaLine,
                            icon: Icon(LucideIcons.trendingUp, size: 14),
                            label: Text('Area'),
                          ),
                          ButtonSegment(
                            value: ChartVisualType.bar,
                            icon: Icon(LucideIcons.barChart2, size: 14),
                            label: Text('Bar'),
                          ),
                          ButtonSegment(
                            value: ChartVisualType.stepLine,
                            icon: Icon(LucideIcons.activity, size: 14),
                            label: Text('Step'),
                          ),
                          ButtonSegment(
                            value: ChartVisualType.scatter,
                            icon: Icon(LucideIcons.circleDot, size: 14),
                            label: Text('Dots'),
                          ),
                        ],
                        selected: {_chartType},
                        onSelectionChanged: (s) => setState(() => _chartType = s.first),
                      ),
                      SegmentedButton<ChartWindowPreset>(
                        segments: const [
                          ButtonSegment(value: ChartWindowPreset.last12, label: Text('12')),
                          ButtonSegment(value: ChartWindowPreset.last24, label: Text('24')),
                          ButtonSegment(value: ChartWindowPreset.last52, label: Text('52')),
                          ButtonSegment(value: ChartWindowPreset.all, label: Text('All')),
                        ],
                        selected: {_window},
                        onSelectionChanged: (s) => setState(() => _window = s.first),
                      ),
                      DropdownButtonHideUnderline(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: border),
                          ),
                          child: DropdownButton<ChartGranularity>(
                            key: const Key('genie-granularity-dropdown'),
                            value: _granularity,
                            isDense: true,
                            dropdownColor: DesignTokens.surfaceFor(context),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: DesignTokens.ink(context),
                            ),
                            items: const [
                              DropdownMenuItem(value: ChartGranularity.auto, child: Text('Scale: Auto')),
                              DropdownMenuItem(value: ChartGranularity.raw, child: Text('Scale: Raw Points')),
                              DropdownMenuItem(value: ChartGranularity.monthly, child: Text('Scale: Monthly')),
                              DropdownMenuItem(value: ChartGranularity.quarterly, child: Text('Scale: Quarterly')),
                            ],
                            onChanged: (g) {
                              if (g != null) setState(() => _granularity = g);
                            },
                          ),
                        ),
                      ),
                      FilterChip(
                        label: const Text('Trendline'),
                        selected: _showMovingAverage,
                        onSelected: (v) => setState(() => _showMovingAverage = v),
                      ),
                      FilterChip(
                        label: const Text('Values'),
                        selected: _showPointValues,
                        onSelected: (v) => setState(() => _showPointValues = v),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Zoom out',
                            visualDensity: VisualDensity.compact,
                            onPressed: _zoom > 1.0
                                ? () => setState(() => _zoom = math.max(1.0, _zoom - 0.5))
                                : null,
                            icon: const Icon(LucideIcons.zoomOut, size: 16),
                          ),
                          Text(
                            '${_zoom.toStringAsFixed(1)}x',
                            style: DesignTokens.tabularStyle.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: DesignTokens.ink(context),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Zoom in for dense data',
                            visualDensity: VisualDensity.compact,
                            onPressed: _zoom < 4.0
                                ? () => setState(() => _zoom = math.min(4.0, _zoom + 0.5))
                                : null,
                            icon: const Icon(LucideIcons.zoomIn, size: 16),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Dynamic Summary KPI Strip
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _InspectorKpiChip(label: 'Latest', value: cfg.valueFormatter(latest), color: cfg.accentColor),
                    _InspectorKpiChip(label: 'Average', value: cfg.valueFormatter(avg), color: DesignTokens.primary),
                    _InspectorKpiChip(label: 'Peak', value: cfg.valueFormatter(peak), color: DesignTokens.success),
                    _InspectorKpiChip(label: 'Low', value: cfg.valueFormatter(low), color: DesignTokens.warning),
                    _InspectorKpiChip(label: 'Total', value: cfg.valueFormatter(total), color: const Color(0xFF8B5CF6)),
                    if (changePct != null)
                      _InspectorKpiChip(
                        label: 'Change',
                        value: '${changePct >= 0 ? '+' : ''}${changePct.toStringAsFixed(1)}%',
                        color: changePct >= 0 ? DesignTokens.success : DesignTokens.danger,
                      ),
                  ],
                ),
                if (cfg.secondarySeriesName != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: cfg.accentColor),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            cfg.sharedScale ? cfg.primarySeriesName : '${cfg.primarySeriesName} (Left axis)',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: DesignTokens.ink(context)),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: cfg.secondaryColor ?? DesignTokens.primary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            cfg.sharedScale ? cfg.secondarySeriesName! : '${cfg.secondarySeriesName!} (Right axis)',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: DesignTokens.ink(context)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),

                // Expanded Scrollable / Zoomable Chart Canvas
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final availW = constraints.maxWidth.isFinite ? constraints.maxWidth : 600.0;
                      final availH = math.max(120.0, constraints.maxHeight - 60.0);
                      final minSpacing = _chartType == ChartVisualType.bar ? 34.0 : 26.0;
                      final naturalW = visiblePoints.length * minSpacing * _zoom;
                      final chartW = math.max(availW, _zoom > 1.0 ? math.max(availW * _zoom, naturalW) : naturalW);
                      final maxTicks = math.max(6, (chartW / 86.0).floor());

                      return Container(
                        padding: const EdgeInsets.fromLTRB(8, 12, 12, 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: border),
                          color: DesignTokens.glassOverlay(context, 0.02),
                        ),
                        child: Scrollbar(
                          controller: _chartHScrollController,
                          thumbVisibility: chartW > availW + 4,
                          child: SingleChildScrollView(
                            controller: _chartHScrollController,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: chartW - 22,
                              child: InteractiveChartCanvas(
                                points: visiblePoints,
                                chartType: _chartType,
                                accentColor: cfg.accentColor,
                                secondaryColor: cfg.secondaryColor,
                                primarySeriesName: cfg.primarySeriesName,
                                secondarySeriesName: cfg.secondarySeriesName,
                                valueFormatter: cfg.valueFormatter,
                                secondaryValueFormatter: cfg.secondaryValueFormatter,
                                height: availH,
                                showGrid: true,
                                showYAxis: true,
                                showXAxis: true,
                                showMovingAverage: _showMovingAverage,
                                showPointValues: _showPointValues,
                                compactInline: false,
                                sharedScale: cfg.sharedScale,
                                maxXTicks: maxTicks,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tip: Hover or drag across points for exact values. Switch to Monthly/Quarterly scaling or zoom in when exploring multi-year records.',
                  style: TextStyle(fontSize: 11.5, color: DesignTokens.inkMutedFor(context)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InspectorKpiChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _InspectorKpiChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: DesignTokens.inkMutedFor(context)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: DesignTokens.tabularStyle.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: DesignTokens.ink(context),
            ),
          ),
        ],
      ),
    );
  }
}
