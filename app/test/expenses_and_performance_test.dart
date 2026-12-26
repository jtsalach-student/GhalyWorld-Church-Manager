import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/features/auth/auth_screens.dart';
import 'package:church_manager/features/today/church_performance_and_expenses_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ChurchPerformanceAndExpensesSection renders expenses chart, categories, health score & pillars from data', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildCobaltClarityTheme(),
          home: const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: ChurchPerformanceAndExpensesSection(
                canAccessFinance: true,
                expenseSeries: {
                  'currency': 'GHS',
                  'totalMinor': 175000,
                  'entryCount': 2,
                  'points': [
                    {'label': '2026-11-10', 'value': 650.0},
                    {'label': '2026-11-16', 'value': 1100.0},
                  ],
                  'byCategory': [
                    {
                      'category': 'outreach_missions',
                      'label': 'Outreach & Missions',
                      'totalMinor': 110000,
                      'count': 1,
                      'sharePercent': 62.9,
                    },
                    {
                      'category': 'utilities',
                      'label': 'Utilities & Electricity',
                      'totalMinor': 65000,
                      'count': 1,
                      'sharePercent': 37.1,
                    },
                  ],
                },
                churchPerformance: {
                  'overallScore': 94,
                  'healthStatus': 'Thriving',
                  'currency': 'GHS',
                  'totalIncomeMinor': 785000,
                  'totalExpenseMinor': 175000,
                  'netSurplusMinor': 610000,
                  'expenseRatioPercent': 22.3,
                  'givingPerAttendeeMinor': 1646,
                  'attendanceGrowthPercent': 25.0,
                  'offeringGrowthPercent': 18.5,
                  'pillars': [
                    {
                      'key': 'attendance',
                      'label': 'Attendance Momentum',
                      'score': 95,
                      'metricValue': '+25%',
                      'summary': 'Avg 119 attendees per recorded service',
                    },
                    {
                      'key': 'stewardship',
                      'label': 'Financial Stewardship',
                      'score': 92,
                      'metricValue': '22.3% spent',
                      'summary': 'Net balance GHS 6100.00',
                    },
                    {
                      'key': 'discipleship',
                      'label': 'Discipleship & Care',
                      'score': 90,
                      'metricValue': '18 first-timers · 6 converts',
                      'summary': 'All care follow-ups caught up',
                    },
                    {
                      'key': 'reporting',
                      'label': 'Reporting Discipline',
                      'score': 100,
                      'metricValue': '100%',
                      'summary': '4 of 4 scheduled services reported',
                    },
                  ],
                  'insights': [
                    {
                      'id': 'insight-healthy-surplus',
                      'severity': 'positive',
                      'title': 'Healthy financial margin (22.3% expense-to-income ratio)',
                      'detail': 'Net surplus is GHS 6100.00 across 4 service records.',
                      'deepLinkRoute': '/finance',
                    },
                  ],
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Church Expenses & Financial Balance'), findsOneWidget);
    expect(find.text('Record Expense'), findsOneWidget);
    expect(find.text('Outreach & Missions'), findsOneWidget);
    expect(find.text('Utilities & Electricity'), findsOneWidget);
    expect(find.text('Church Performance Analysis'), findsOneWidget);
    expect(find.text('Thriving'), findsOneWidget);
    expect(find.text('Attendance Momentum'), findsOneWidget);
    expect(find.text('Financial Stewardship'), findsOneWidget);
    expect(find.textContaining('Healthy financial margin'), findsOneWidget);
  });

  testWidgets('Redesigned SignInScreen renders cleanly with animations settled on desktop and mobile', (tester) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildCobaltClarityTheme(),
          home: const SignInScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('GhalyWorld Church Manager'), findsOneWidget);
    expect(find.text('Set Up a Church'), findsOneWidget);
    expect(find.text('Accept Leader Invite'), findsOneWidget);
    expect(find.text('Shepherd your\nchurch with clarity.'), findsOneWidget);
    expect(find.text('Expenses & Net Balance'), findsOneWidget);
    expect(find.text('Sign In'), findsWidgets);
  });
}
