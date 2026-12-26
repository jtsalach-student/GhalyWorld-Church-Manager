import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:church_manager/core/offline/local_database.dart';
import 'package:church_manager/core/services/api_client.dart';
import 'package:church_manager/core/services/service_stats_importer.dart';
import 'package:church_manager/core/theme/cobalt_theme.dart';
import 'package:church_manager/shared/widgets/error_handling.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppErrorDescriptor classifies validation, network, permission, and server errors', () {
    final val = AppErrorDescriptor.fromError(
      const ApiException(
        statusCode: 400,
        code: 'VALIDATION_ERROR',
        message: 'Please enter a valid church name.',
      ),
    );
    expect(val.type, AppErrorType.validation);
    expect(val.badgeLabel, 'Validation');

    final net = AppErrorDescriptor.fromError(
      const ApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: 'SocketException',
        isNetworkError: true,
      ),
    );
    expect(net.type, AppErrorType.network);
    expect(net.message, contains('Lost connection'));
    expect(net.message, contains('5 seconds'));

    final perm = AppErrorDescriptor.fromError(
      const ApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message: 'Forbidden',
      ),
    );
    expect(perm.type, AppErrorType.permission);

    final srv = AppErrorDescriptor.fromError(
      const ApiException(
        statusCode: 500,
        code: 'INTERNAL_ERROR',
        message: 'SqliteException: INSERT INTO local_activities failed at 127.0.0.1:5001',
      ),
    );
    expect(srv.type, AppErrorType.server);
    expect(srv.message.toLowerCase(), isNot(contains('sqlite')));
    expect(srv.message.toLowerCase(), isNot(contains('something went wrong')));
    expect(srv.message.toLowerCase(), contains('retry'));

    final pay = AppErrorDescriptor.fromError(
      const ApiException(
        statusCode: 402,
        code: 'CARD_DECLINED',
        message: 'Card declined',
      ),
    );
    expect(pay.message, contains("payment didn't go through"));
    expect(pay.message, contains('declined'));
    expect(pay.message, contains('different payment method'));
  });

  testWidgets('TypedErrorBanner shows typed badge, countdown, and Retry/Refresh/Contact Us actions', (tester) async {
    var retried = false;
    var refreshed = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildCobaltLightTheme(),
        home: Scaffold(
          body: TypedErrorBanner(
            error: const ApiException(
              statusCode: 0,
              code: 'NETWORK_ERROR',
              message: 'Network unreachable',
              isNetworkError: true,
            ),
            onRetry: () => retried = true,
            onRefresh: () => refreshed = true,
            enableAutoReconnect: true,
          ),
        ),
      ),
    );

    expect(find.text('Connection Lost'), findsOneWidget);
    expect(find.text('Lost connection — reconnecting in 5 seconds...'), findsOneWidget);
    expect(find.text('Retry Now'), findsOneWidget);
    expect(find.text('Refresh'), findsOneWidget);
    expect(find.text('Contact Us'), findsOneWidget);

    await tester.tap(find.text('Refresh'));
    expect(refreshed, isTrue);

    await tester.tap(find.text('Retry Now'));
    expect(retried, isTrue);
  });

  testWidgets('TypedErrorBanner for form validation shows only the problem without Retry or Contact Us', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCobaltLightTheme(),
        home: Scaffold(
          body: TypedErrorBanner(
            error: 'Please enter a church name (at least 2 characters).',
            onRetry: () {},
            onRefresh: () {},
          ),
        ),
      ),
    );

    expect(find.text('Please enter a church name (at least 2 characters).'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Refresh'), findsNothing);
    expect(find.text('Contact Us'), findsNothing);
  });

  test('AppLocalDatabase persists and lists local activities', () async {
    final db = AppLocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.saveLocalActivity(
      id: 'act-1',
      tenantId: 'local-tenant-1',
      branchId: 'branch-main',
      activityJson: {
        'id': 'act-1',
        'tenantId': 'local-tenant-1',
        'branchId': 'branch-main',
        'title': 'Midweek Prayer Service',
        'activityType': 'midweek_service',
        'mode': 'in_person',
        'startsAtUtc': '2026-11-18T18:00:00Z',
        'status': 'scheduled',
      },
    );

    final list = await db.listLocalActivities(tenantId: 'local-tenant-1');
    expect(list.length, 1);
    expect(list.first['title'], 'Midweek Prayer Service');

    await db.saveLocalServiceStats(
      tenantId: 'local-tenant-1',
      activityId: 'act-1',
      serviceDate: '2026-11-19',
      attendeesAbove12: 110,
      attendeesBelow12: 35,
      totalAttendance: 145,
      newConverts: 3,
      firstTimers: 7,
      titheAmount: 1200.50,
      offeringAmount: 850.00,
    );
    final stats = await db.listLocalServiceStats(
      tenantId: 'local-tenant-1',
      activityId: 'act-1',
    );
    expect(stats.length, 1);
    expect(stats.first.totalAttendance, 145);
    expect(stats.first.titheAmount, 1200.50);
  });

  test('ServiceStatsImporter parses CSV and XLSX spreadsheets accurately', () {
    const csvContent =
        'Service Date,Attendees Above 12yrs,Attendees Below,Total attendance,New convert,First timers,Tithe,Offering (Ghc)\n'
        '2026-11-19,120,40,160,4,9,1500.00,920.50\n';
    final csvRows = ServiceStatsImporter.parseBytes(
      bytes: Uint8List.fromList(utf8.encode(csvContent)),
      fileName: 'sunday_stats.csv',
    );
    expect(csvRows.length, 1);
    expect(csvRows.first.serviceDate, '2026-11-19');
    expect(csvRows.first.attendeesAbove12, 120);
    expect(csvRows.first.attendeesBelow12, 40);
    expect(csvRows.first.totalAttendance, 160);
    expect(csvRows.first.newConverts, 4);
    expect(csvRows.first.firstTimers, 9);
    expect(csvRows.first.titheAmount, 1500.00);
    expect(csvRows.first.offeringAmount, 920.50);

    // Build a minimal valid .xlsx ZIP archive
    const sharedStringsXml = '''<?xml version="1.0" encoding="UTF-8"?>
<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="4" uniqueCount="4">
  <si><t>Above 12</t></si>
  <si><t>Below 12</t></si>
  <si><t>Tithe</t></si>
  <si><t>Offering</t></si>
</sst>''';
    const sheet1Xml = '''<?xml version="1.0" encoding="UTF-8"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetData>
    <row r="1">
      <c r="A1" t="s"><v>0</v></c>
      <c r="B1" t="s"><v>1</v></c>
      <c r="C1" t="s"><v>2</v></c>
      <c r="D1" t="s"><v>3</v></c>
    </row>
    <row r="2">
      <c r="A2"><v>95</v></c>
      <c r="B2"><v>25</v></c>
      <c r="C2"><v>800</v></c>
      <c r="D2"><v>450.75</v></c>
    </row>
  </sheetData>
</worksheet>''';
    final archive = Archive()
      ..addFile(ArchiveFile('xl/sharedStrings.xml', sharedStringsXml.length, utf8.encode(sharedStringsXml)))
      ..addFile(ArchiveFile('xl/worksheets/sheet1.xml', sheet1Xml.length, utf8.encode(sheet1Xml)));
    final xlsxBytes = Uint8List.fromList(ZipEncoder().encode(archive));
    final xlsxRows = ServiceStatsImporter.parseBytes(
      bytes: xlsxBytes,
      fileName: 'stats.xlsx',
    );
    expect(xlsxRows.length, 1);
    expect(xlsxRows.first.attendeesAbove12, 95);
    expect(xlsxRows.first.attendeesBelow12, 25);
    expect(xlsxRows.first.totalAttendance, 120);
    expect(xlsxRows.first.titheAmount, 800.0);
    expect(xlsxRows.first.offeringAmount, 450.75);
  });
}
