import 'dart:convert';
import 'dart:typed_data';
import 'package:church_manager/core/services/service_stats_importer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ServiceStatsImporter parses user CSV with Attendance = Total and Above12 = Total - Below12', () {
    const csv = '''Timestamp,Date ,Attendance ,Children below 12,offering ,first timers ,new converts 
2025-12-14 13:18:46,2025-12-14,14,6,38,1,15
2025-12-21 13:12:49,2025-12-21,23,4,121,O,8
2025-12-24 22:04:31,2025-12-24,24,4,40.5,O,O
2025-12-28 12:41:40,2025-12-28,15,3,60,0,0
2026-01-01 08:15:49,2025-12-31,33,4,324.5,4,O
2026-01-04 12:54:35,2026-01-04,9,2,7,0,0
2026-01-11 12:37:52,2026-01-11,19,2,46.6,0,0
2026-01-18 12:36:20,2026-01-18,20,5,30,0,8
2026-01-25 12:51:12,2026-01-25,16,2,63,2,4
2026-02-01 12:11:51,2026-02-01,12,2,25,0,4
2026-02-08 13:36:18,2026-02-08,15,3,25,0,2
2026-02-15 12:26:42,2026-02-15,20,3,49.5,0,5
2026-02-22 12:55:47,2026-02-22,18,4,187,1,4
2026-03-01 12:50:00,2026-03-01,15,2,138,0,5
2026-03-08 21:09:26,2026-03-08,13,2,208.7,0,0
2026-03-18 17:36:18,2026-03-15,15,2,124,0,4
2026-03-22 12:54:02,2026-03-22,15,2,138,1,3
2026-03-29 13:24:28,2026-03-29,10,2,151,0,0
2026-04-05 13:04:07,2026-04-05,20,2,138.7,2,6
2026-04-12 12:46:29,2026-04-12,18,4,120.5,0,4
2026-04-19 12:16:26,2026-04-19,15,4,90.5,0,6
2026-04-26 13:12:28,2026-04-26,12,2,62,0,3
2026-05-03 12:42:26,2026-05-03,13,2,142.5,0,4
2026-05-10 14:59:13,2026-05-10,17,5,26,0,4
2026-05-17 13:26:15,2026-05-17,24,5,64,2,7
2026-05-24 14:56:34,2026-05-24,13,5,6.6,O,O
2026-05-31 12:40:13,2026-05-31,14,4,22,0,4
2026-06-07 12:58:04,2026-06-07,18,2,66,1,5
2026-06-22 12:09:57,2026-06-21,20,4,50,1,6
2026-06-28 12:10:54,2026-06-28,22,3,94.2,0,8
2026-07-05 13:14:15,2026-07-05,19,3,250,2,9
2026-11-17 10:44:20,2026-07-12,23,3,119,3,11
2026-11-17 10:45:02,2026-07-19,18,3,62,2,4
2026-11-17 10:46:04,2026-07-26,21,5,157.7,2,7
2026-11-17 10:48:51,2026-08-02,15,5,60.9,0,4
2026-11-17 10:49:38,2026-08-09,12,2,45,0,0
2026-11-17 10:50:47,2026-08-16,12,2,40,1,0
2026-11-17 10:51:39,2026-08-23,13,2,54,0,0
2026-11-17 10:52:24,2026-08-30,9,2,830,0,0
2026-11-17 10:53:41,2026-09-06,17,4,140,0,0
2026-11-17 10:56:55,2026-09-13,20,3,44,1,1
2026-11-17 10:59:48,2026-09-20,15,2,14,1,1
2026-11-17 11:00:35,2026-09-27,11,2,1004.5,1,1
2026-11-17 11:02:40,2026-10-04,13,2,41,0,0
2026-11-17 11:04:16,2026-10-11,13,3,53.5,1,3
2026-11-17 11:05:30,2026-10-18,13,3,64.5,0,3
2026-11-17 11:06:37,2026-10-25,10,0,0,0,0
2026-11-17 11:07:32,2026-11-01,14,4,99,3,0
2026-11-17 11:08:05,2026-11-08,14,4,52,1,0
2026-11-17 11:09:14,2026-11-15,16,2,24,3,1''';

    final rows = ServiceStatsImporter.parseBytes(
      bytes: Uint8List.fromList(utf8.encode(csv)),
      fileName: 'service_stats.csv',
    );

    expect(rows.length, 50);

    // Row 0: 2025-12-14 -> total 14, below12 6, above12 8, offering 38, firstTimers 1, newConverts 15
    expect(rows[0].serviceDate, '2025-12-14');
    expect(rows[0].totalAttendance, 14);
    expect(rows[0].attendeesBelow12, 6);
    expect(rows[0].attendeesAbove12, 8);
    expect(rows[0].offeringAmount, 38.0);
    expect(rows[0].firstTimers, 1);
    expect(rows[0].newConverts, 15);

    // Row 1: letter 'O' in first timers -> 0
    expect(rows[1].serviceDate, '2025-12-21');
    expect(rows[1].totalAttendance, 23);
    expect(rows[1].attendeesBelow12, 4);
    expect(rows[1].attendeesAbove12, 19);
    expect(rows[1].firstTimers, 0);
    expect(rows[1].newConverts, 8);

    // Row 2: letter 'O' in both first timers and new converts -> 0, 0
    expect(rows[2].serviceDate, '2025-12-24');
    expect(rows[2].attendeesAbove12, 20);
    expect(rows[2].offeringAmount, 40.5);
    expect(rows[2].firstTimers, 0);
    expect(rows[2].newConverts, 0);

    // Last row: 2026-11-15
    expect(rows.last.serviceDate, '2026-11-15');
    expect(rows.last.totalAttendance, 16);
    expect(rows.last.attendeesBelow12, 2);
    expect(rows.last.attendeesAbove12, 14);
    expect(rows.last.offeringAmount, 24.0);
    expect(rows.last.firstTimers, 3);
    expect(rows.last.newConverts, 1);
  });
}
