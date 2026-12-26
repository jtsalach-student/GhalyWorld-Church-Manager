import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/core/theme/design_tokens.dart';
import 'package:church_manager/shared/widgets/interactive_chart_viewer.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Growing-data engine aggregates large series into monthly/quarterly buckets and caps X-axis ticks', () {
    // 150 weekly ISO dates starting 2024-01-07
    final start = DateTime(2024, 1, 7);
    final raw = [
      for (var i = 0; i < 150; i++)
        () {
          final d = start.add(Duration(days: i * 7));
          final iso =
              '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
          return ChartDataPoint(label: iso, value: 100.0 + (i % 4) * 10);
        }(),
    ];

    // Auto picks monthly for 41..160 points, averaging attendance when sumOnAggregate is false
    final autoMonthlyAvg = processChartPoints(
      raw,
      window: ChartWindowPreset.all,
      granularity: ChartGranularity.auto,
      sumOnAggregate: false,
    );
    expect(autoMonthlyAvg.length, inInclusiveRange(30, 36));
    expect(autoMonthlyAvg.first.label, "Jan '24");
    expect(autoMonthlyAvg.first.value, inInclusiveRange(110.0, 125.0));

    // When sumOnAggregate is true (offerings/expenses), monthly bucket sums values
    final autoMonthlySum = processChartPoints(
      raw,
      window: ChartWindowPreset.all,
      granularity: ChartGranularity.monthly,
      sumOnAggregate: true,
    );
    expect(autoMonthlySum.first.value, greaterThan(400.0));

    // Quarterly aggregation condenses further
    final quarterly = processChartPoints(
      raw,
      window: ChartWindowPreset.all,
      granularity: ChartGranularity.quarterly,
      sumOnAggregate: false,
    );
    expect(quarterly.length, inInclusiveRange(10, 13));
    expect(quarterly.first.label, 'Q1 2024');

    // Window preset last12 slices to the last 12 raw entries
    final last12 = processChartPoints(
      raw,
      window: ChartWindowPreset.last12,
      granularity: ChartGranularity.auto,
      sumOnAggregate: false,
    );
    expect(last12.length, 12);
    expect(last12.first.label, raw[raw.length - 12].label);

    // Sparse tick selection strictly obeys maxTicks and includes endpoints
    final ticks = selectSparseTickIndices(150, 6);
    expect(ticks.length, 6);
    expect(ticks.first, 0);
    expect(ticks.last, 149);
  });

  testWidgets('InteractiveChartCanvas shows hovered point values on mouse hover', (tester) async {
    const pts = [
      ChartDataPoint(label: '2026-11-01', value: 120),
      ChartDataPoint(label: '2026-11-08', value: 145),
      ChartDataPoint(label: '2026-11-15', value: 168),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: buildCobaltClarityTheme(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: InteractiveChartCanvas(
              points: pts,
              accentColor: DesignTokens.accentGreen,
              primarySeriesName: 'Sunday Service',
              valueFormatter: (v) => '${v.round()} attendees',
              height: 140,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final canvasFinder = find.byType(InteractiveChartCanvas);
    final box = tester.getRect(canvasFinder);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: Offset(box.center.dx, box.top + 40));
    await tester.pump();
    await gesture.moveTo(Offset(box.right - 20, box.top + 40));
    await tester.pumpAndSettle();

    expect(find.textContaining('2026-11-15'), findsWidgets);
    expect(find.textContaining('168 attendees'), findsOneWidget);
  });

  testWidgets('Genie expand opens full-screen inspector with chart type switcher and closes back to source', (tester) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cardKey = GlobalKey();
    final start = DateTime(2025, 1, 5);
    final pts = [
      for (var i = 0; i < 60; i++)
        () {
          final d = start.add(Duration(days: i * 7));
          final iso =
              '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
          return ChartDataPoint(label: iso, value: 90.0 + i * 2);
        }(),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: buildCobaltClarityTheme(),
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (ctx) => Card(
                key: cardKey,
                child: SizedBox(
                  width: 340,
                  height: 180,
                  child: InteractiveChartCanvas(
                    points: pts,
                    accentColor: DesignTokens.accentGreen,
                    primarySeriesName: 'Attendance',
                    valueFormatter: (v) => '${v.round()} attendees',
                    height: 120,
                    onTapExpand: () => showGenieChartInspector(
                      ctx,
                      sourceKey: cardKey,
                      config: ChartSeriesConfig(
                        title: 'Sunday Attendance Growth',
                        subtitle: 'Historical trend',
                        accentColor: DesignTokens.accentGreen,
                        primarySeriesName: 'Attendance',
                        valueFormatter: (v) => '${v.round()} attendees',
                        points: pts,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(InteractiveChartCanvas));
    await tester.pumpAndSettle();

    // Enlarged inspector is open with toolbar tools and KPI chips
    expect(find.text('Sunday Attendance Growth'), findsOneWidget);
    expect(find.text('Bar'), findsOneWidget);
    expect(find.text('Step'), findsOneWidget);
    expect(find.text('Dots'), findsOneWidget);
    expect(find.text('Trendline'), findsOneWidget);

    // Switch chart types in enlarged view
    await tester.tap(find.text('Bar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Step'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dots'));
    await tester.pumpAndSettle();

    // Close back with Genie minimize button
    await tester.tap(find.byKey(const Key('genie-minimize-chart-btn')));
    await tester.pumpAndSettle();

    expect(find.text('Sunday Attendance Growth'), findsNothing);
    expect(find.byType(InteractiveChartCanvas), findsOneWidget);
  });

  test('computeNiceAxisMax rounds raw maxima cleanly for exact chart scaling', () {
    expect(computeNiceAxisMax(0), 10.0);
    expect(computeNiceAxisMax(6), 6.0);
    expect(computeNiceAxisMax(6.5), 8.0);
    expect(computeNiceAxisMax(33), 40.0);
    expect(computeNiceAxisMax(1004.5), 1200.0);
  });

  test('50 weekly points stay exact raw services under auto granularity', () {
    final start = DateTime(2025, 12, 14);
    final raw50 = [
      for (var i = 0; i < 50; i++)
        () {
          final d = start.add(Duration(days: i * 7));
          final iso =
              '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
          return ChartDataPoint(label: iso, value: 10.0 + (i % 7) * 3);
        }(),
    ];

    expect(resolveEffectiveGranularity(ChartGranularity.auto, raw50.length), ChartGranularity.raw);

    final processed = processChartPoints(
      raw50,
      window: ChartWindowPreset.all,
      granularity: ChartGranularity.auto,
      sumOnAggregate: false,
    );
    expect(processed.length, 50);
    expect(processed.first.label, raw50.first.label);
    expect(processed.last.label, raw50.last.label);
    expect(processed.first.value, raw50.first.value);
    expect(processed.last.value, raw50.last.value);
  });

  testWidgets('Dual-series chart with sharedScale false renders independent Left and Right axes', (tester) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cardKey = GlobalKey();
    const pts = [
      ChartDataPoint(label: '2026-10-18', value: 18, secondaryValue: 420.50),
      ChartDataPoint(label: '2026-10-25', value: 10, secondaryValue: 0.0),
      ChartDataPoint(label: '2026-11-01', value: 33, secondaryValue: 1004.50),
      ChartDataPoint(label: '2026-11-08', value: 16, secondaryValue: 24.0),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: buildCobaltClarityTheme(),
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (ctx) => Card(
                key: cardKey,
                child: SizedBox(
                  width: 420,
                  height: 200,
                  child: InteractiveChartCanvas(
                    points: pts,
                    accentColor: DesignTokens.primary,
                    secondaryColor: DesignTokens.accentGreen,
                    primarySeriesName: 'Attendance',
                    secondarySeriesName: 'Offerings',
                    valueFormatter: (v) => '${v.round()}',
                    secondaryValueFormatter: (v) => 'GHS ${v.toStringAsFixed(2)}',
                    sharedScale: false,
                    showYAxis: true,
                    height: 160,
                    onTapExpand: () => showGenieChartInspector(
                      ctx,
                      sourceKey: cardKey,
                      config: ChartSeriesConfig(
                        title: 'Attendance vs Offerings',
                        subtitle: 'Dual-axis comparison',
                        accentColor: DesignTokens.primary,
                        secondaryColor: DesignTokens.accentGreen,
                        primarySeriesName: 'Attendance',
                        secondarySeriesName: 'Offerings',
                        valueFormatter: (v) => '${v.round()}',
                        secondaryValueFormatter: (v) => 'GHS ${v.toStringAsFixed(2)}',
                        sharedScale: false,
                        points: pts,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(InteractiveChartCanvas), findsOneWidget);

    await tester.tap(find.byType(InteractiveChartCanvas));
    await tester.pumpAndSettle();

    expect(find.text('Attendance vs Offerings'), findsOneWidget);
    expect(find.textContaining('(Left axis)'), findsOneWidget);
    expect(find.textContaining('(Right axis)'), findsOneWidget);
  });

  test('alignPairedChartSeries aligns mismatched ISO dates chronologically and preserves non-ISO label order', () {
    final isoAligned = alignPairedChartSeries(
      const [
        {'label': '2026-10-18', 'value': 24},
        {'label': '2026-10-25', 'value': 10},
      ],
      const [
        {'label': '2026-10-21', 'value': 8},
        {'label': '2026-10-25', 'value': 15},
      ],
    );
    expect(isoAligned.map((p) => p.label).toList(), [
      '2026-10-18',
      '2026-10-21',
      '2026-10-25',
    ]);
    expect(isoAligned[0].value, 24.0);
    expect(isoAligned[0].secondaryValue, 0.0);
    expect(isoAligned[1].value, 0.0);
    expect(isoAligned[1].secondaryValue, 8.0);
    expect(isoAligned[2].value, 10.0);
    expect(isoAligned[2].secondaryValue, 15.0);

    final branchAligned = alignPairedChartSeries(
      const [
        {'label': 'North Branch', 'value': 42},
        {'label': 'Main Campus', 'value': 110},
      ],
      const [
        {'label': 'Main Campus', 'value': 350.5},
      ],
    );
    expect(branchAligned.map((p) => p.label).toList(), [
      'North Branch',
      'Main Campus',
    ]);
    expect(branchAligned[0].value, 42.0);
    expect(branchAligned[0].secondaryValue, 0.0);
    expect(branchAligned[1].value, 110.0);
    expect(branchAligned[1].secondaryValue, 350.5);
  });
}
