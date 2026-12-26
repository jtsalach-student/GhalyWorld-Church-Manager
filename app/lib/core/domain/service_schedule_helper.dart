import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../models/service_schedule_models.dart';

bool _tzInitialized = false;

void ensureTimezonesInitialized() {
  if (!_tzInitialized) {
    tzdata.initializeTimeZones();
    _tzInitialized = true;
  }
}

const List<String> kCommonChurchTimezones = [
  'Africa/Accra',
  'Africa/Lagos',
  'Africa/Johannesburg',
  'Africa/Nairobi',
  'Europe/London',
  'Europe/Paris',
  'America/New_York',
  'America/Chicago',
  'America/Los_Angeles',
  'Asia/Dubai',
  'Australia/Sydney',
  'UTC',
];

abstract final class ServiceScheduleHelper {
  static final RegExp _ymdRe = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
  static final RegExp _hmRe = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');

  static bool isValidTimezone(String timezone) {
    if (timezone.trim().isEmpty) return false;
    try {
      ensureTimezonesInitialized();
      tz.getLocation(timezone.trim());
      return true;
    } catch (_) {
      return false;
    }
  }

  static String formatDelayLabel(int minutes) {
    if (minutes <= 0) return 'At closing time';
    if (minutes % 60 == 0) {
      final h = minutes ~/ 60;
      return '$h ${h == 1 ? 'hour' : 'hours'} after closing';
    }
    return '$minutes min after closing';
  }

  static List<int> parseDelaysCsv(String text, {List<int> fallback = const [15, 120, 300]}) {
    final parts = text
        .split(',')
        .map((s) => int.tryParse(s.trim()))
        .whereType<int>()
        .where((n) => n >= 0 && n <= 10080)
        .toSet()
        .toList()
      ..sort();
    return parts.isEmpty ? List<int>.from(fallback) : parts;
  }

  static String addDaysToYmd(String ymd, int days) {
    final m = _ymdRe.firstMatch(ymd.trim());
    if (m == null) return ymd;
    final dt = DateTime.utc(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!))
        .add(Duration(days: days));
    return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  static String formatInstantInZone(String? isoUtc, String timezone) {
    if (isoUtc == null || isoUtc.trim().isEmpty) return 'Not set';
    final parsed = DateTime.tryParse(isoUtc)?.toUtc();
    if (parsed == null) return isoUtc;
    try {
      ensureTimezonesInitialized();
      final loc = tz.getLocation(timezone.trim());
      final zoned = tz.TZDateTime.from(parsed, loc);
      return DateFormat('EEE, d MMM yyyy • HH:mm').format(zoned);
    } catch (_) {
      return DateFormat('EEE, d MMM yyyy • HH:mm').format(parsed);
    }
  }

  static ServiceSchedulePreview computePreview({
    required String timezone,
    String? serviceDate,
    String? closingDate,
    String? startTime,
    String? closingTime,
    bool overnightEndsNextDay = false,
    String scheduleStatus = 'draft',
    List<int> reminderDelaysMinutes = const [15, 120, 300],
    int reportDeadlineMinutes = 360,
    bool useActualClosingForReminders = false,
    String? actualClosingAtIso,
  }) {
    final tzName = timezone.trim();
    if (!isValidTimezone(tzName)) {
      return ServiceSchedulePreview(
        valid: false,
        validationError: 'Select or enter a valid IANA timezone (e.g. Africa/Accra, Europe/London).',
        scheduleStatus: scheduleStatus,
        timezone: tzName,
        serviceDateLocal: serviceDate,
        closingDateLocal: closingDate,
        localStartTime: startTime,
        localClosingTime: closingTime,
        overnightEndsNextDay: overnightEndsNextDay,
        delaysMinutes: reminderDelaysMinutes,
        deadlineMinutes: reportDeadlineMinutes,
        deadlineLabel: formatDelayLabel(reportDeadlineMinutes),
        useActualClosingForReminders: useActualClosingForReminders,
      );
    }

    ensureTimezonesInitialized();
    final location = tz.getLocation(tzName);

    final svcDateClean = serviceDate?.trim().isEmpty == true ? null : serviceDate?.trim();
    final startClean = startTime?.trim().isEmpty == true ? null : startTime?.trim();
    final closeClean = closingTime?.trim().isEmpty == true ? null : closingTime?.trim();
    final closeDateInput = closingDate?.trim().isEmpty == true ? null : closingDate?.trim();

    if (scheduleStatus == 'published') {
      if (svcDateClean == null || !_ymdRe.hasMatch(svcDateClean)) {
        return _invalid(
          'Published services require a valid service date (YYYY-MM-DD).',
          scheduleStatus: scheduleStatus,
          tzName: tzName,
          serviceDate: svcDateClean,
          closingDate: closeDateInput,
          startTime: startClean,
          closingTime: closeClean,
          overnightEndsNextDay: overnightEndsNextDay,
          delaysMinutes: reminderDelaysMinutes,
          deadlineMinutes: reportDeadlineMinutes,
          useActualClosing: useActualClosingForReminders,
        );
      }
      if (startClean == null || !_hmRe.hasMatch(startClean)) {
        return _invalid(
          'Published services require an explicit starting time (HH:MM).',
          scheduleStatus: scheduleStatus,
          tzName: tzName,
          serviceDate: svcDateClean,
          closingDate: closeDateInput,
          startTime: startClean,
          closingTime: closeClean,
          overnightEndsNextDay: overnightEndsNextDay,
          delaysMinutes: reminderDelaysMinutes,
          deadlineMinutes: reportDeadlineMinutes,
          useActualClosing: useActualClosingForReminders,
        );
      }
      if (closeClean == null || !_hmRe.hasMatch(closeClean)) {
        return _invalid(
          'Published services require an explicit closing time (HH:MM).',
          scheduleStatus: scheduleStatus,
          tzName: tzName,
          serviceDate: svcDateClean,
          closingDate: closeDateInput,
          startTime: startClean,
          closingTime: closeClean,
          overnightEndsNextDay: overnightEndsNextDay,
          delaysMinutes: reminderDelaysMinutes,
          deadlineMinutes: reportDeadlineMinutes,
          useActualClosing: useActualClosingForReminders,
        );
      }
    }

    String? effectiveClosingDate = closeDateInput;
    if (svcDateClean != null && _ymdRe.hasMatch(svcDateClean)) {
      if (effectiveClosingDate == null) {
        effectiveClosingDate = overnightEndsNextDay ? addDaysToYmd(svcDateClean, 1) : svcDateClean;
      } else {
        if (!_ymdRe.hasMatch(effectiveClosingDate)) {
          return _invalid(
            'Closing date must be YYYY-MM-DD.',
            scheduleStatus: scheduleStatus,
            tzName: tzName,
            serviceDate: svcDateClean,
            closingDate: effectiveClosingDate,
            startTime: startClean,
            closingTime: closeClean,
            overnightEndsNextDay: overnightEndsNextDay,
            delaysMinutes: reminderDelaysMinutes,
            deadlineMinutes: reportDeadlineMinutes,
            useActualClosing: useActualClosingForReminders,
          );
        }
        if (effectiveClosingDate.compareTo(svcDateClean) < 0) {
          return _invalid(
            'Closing date cannot be earlier than service date.',
            scheduleStatus: scheduleStatus,
            tzName: tzName,
            serviceDate: svcDateClean,
            closingDate: effectiveClosingDate,
            startTime: startClean,
            closingTime: closeClean,
            overnightEndsNextDay: overnightEndsNextDay,
            delaysMinutes: reminderDelaysMinutes,
            deadlineMinutes: reportDeadlineMinutes,
            useActualClosing: useActualClosingForReminders,
          );
        }
        if (overnightEndsNextDay && effectiveClosingDate == svcDateClean) {
          return _invalid(
            'Overnight services must explicitly specify the next closing date.',
            scheduleStatus: scheduleStatus,
            tzName: tzName,
            serviceDate: svcDateClean,
            closingDate: effectiveClosingDate,
            startTime: startClean,
            closingTime: closeClean,
            overnightEndsNextDay: overnightEndsNextDay,
            delaysMinutes: reminderDelaysMinutes,
            deadlineMinutes: reportDeadlineMinutes,
            useActualClosing: useActualClosingForReminders,
          );
        }
      }
    }

    tz.TZDateTime? startZoned;
    tz.TZDateTime? endZoned;
    if (svcDateClean != null && _ymdRe.hasMatch(svcDateClean) && startClean != null && _hmRe.hasMatch(startClean)) {
      final dm = _ymdRe.firstMatch(svcDateClean)!;
      final hm = _hmRe.firstMatch(startClean)!;
      startZoned = tz.TZDateTime(
        location,
        int.parse(dm.group(1)!),
        int.parse(dm.group(2)!),
        int.parse(dm.group(3)!),
        int.parse(hm.group(1)!),
        int.parse(hm.group(2)!),
      );
    }

    if (effectiveClosingDate != null &&
        _ymdRe.hasMatch(effectiveClosingDate) &&
        closeClean != null &&
        _hmRe.hasMatch(closeClean)) {
      final dm = _ymdRe.firstMatch(effectiveClosingDate)!;
      final hm = _hmRe.firstMatch(closeClean)!;
      endZoned = tz.TZDateTime(
        location,
        int.parse(dm.group(1)!),
        int.parse(dm.group(2)!),
        int.parse(dm.group(3)!),
        int.parse(hm.group(1)!),
        int.parse(hm.group(2)!),
      );
    }

    if (startZoned != null && endZoned != null && !endZoned.isAfter(startZoned)) {
      return _invalid(
        'Closing time must occur after starting time. Enable overnight and select the next closing date if the service crosses midnight.',
        scheduleStatus: scheduleStatus,
        tzName: tzName,
        serviceDate: svcDateClean,
        closingDate: effectiveClosingDate,
        startTime: startClean,
        closingTime: closeClean,
        overnightEndsNextDay: overnightEndsNextDay,
        delaysMinutes: reminderDelaysMinutes,
        deadlineMinutes: reportDeadlineMinutes,
        useActualClosing: useActualClosingForReminders,
      );
    }

    DateTime? basisUtc = endZoned?.toUtc();
    if (useActualClosingForReminders && actualClosingAtIso != null) {
      basisUtc = DateTime.tryParse(actualClosingAtIso)?.toUtc() ?? basisUtc;
    }

    final canGenerateReminders = scheduleStatus == 'published' && startZoned != null && basisUtc != null;
    final suppressedReason = canGenerateReminders
        ? null
        : scheduleStatus == 'draft'
            ? 'Draft service awaits configuration — no reminders will be scheduled until published with valid start and closing times.'
            : 'Specify service date, start time, and closing time to preview reminder stages.';

    final sortedDelays = (reminderDelaysMinutes.toSet().toList()..sort());
    final stages = <ReminderStagePreview>[];
    String? deadlineAtUtc;
    String? deadlineAtLocal;

    if (basisUtc != null) {
      for (var i = 0; i < sortedDelays.length; i++) {
        final d = sortedDelays[i];
        final trigUtc = basisUtc.add(Duration(minutes: d));
        final trigLocal = tz.TZDateTime.from(trigUtc, location);
        stages.add(
          ReminderStagePreview(
            stageKey: 'stage_${i + 1}',
            delayMinutes: d,
            label: i == 0
                ? 'First reminder (${formatDelayLabel(d)})'
                : i == sortedDelays.length - 1
                    ? 'Final reminder (${formatDelayLabel(d)})'
                    : 'Follow-up (${formatDelayLabel(d)})',
            triggerAtUtc: trigUtc.toIso8601String(),
            triggerAtLocal: DateFormat('EEE, d MMM • HH:mm').format(trigLocal),
          ),
        );
      }
      final dlUtc = basisUtc.add(Duration(minutes: reportDeadlineMinutes));
      final dlLocal = tz.TZDateTime.from(dlUtc, location);
      deadlineAtUtc = dlUtc.toIso8601String();
      deadlineAtLocal = DateFormat('EEE, d MMM yyyy • HH:mm').format(dlLocal);
    }

    return ServiceSchedulePreview(
      valid: true,
      scheduleStatus: scheduleStatus,
      timezone: tzName,
      serviceDateLocal: svcDateClean,
      closingDateLocal: effectiveClosingDate,
      localStartTime: startClean,
      localClosingTime: closeClean,
      overnightEndsNextDay: overnightEndsNextDay || (svcDateClean != null && effectiveClosingDate != null && effectiveClosingDate.compareTo(svcDateClean) > 0),
      startsAtUtc: startZoned?.toUtc().toIso8601String(),
      endsAtUtc: endZoned?.toUtc().toIso8601String(),
      startsAtLocal: startZoned != null ? DateFormat('EEE, d MMM yyyy • HH:mm').format(startZoned) : null,
      endsAtLocal: endZoned != null ? DateFormat('EEE, d MMM yyyy • HH:mm').format(endZoned) : null,
      canGenerateReminders: canGenerateReminders,
      remindersSuppressedReason: suppressedReason,
      delaysMinutes: sortedDelays,
      deadlineMinutes: reportDeadlineMinutes,
      deadlineLabel: formatDelayLabel(reportDeadlineMinutes),
      deadlineAtUtc: deadlineAtUtc,
      deadlineAtLocal: deadlineAtLocal,
      stages: stages,
      useActualClosingForReminders: useActualClosingForReminders,
    );
  }

  static ServiceSchedulePreview _invalid(
    String message, {
    required String scheduleStatus,
    required String tzName,
    String? serviceDate,
    String? closingDate,
    String? startTime,
    String? closingTime,
    required bool overnightEndsNextDay,
    required List<int> delaysMinutes,
    required int deadlineMinutes,
    required bool useActualClosing,
  }) {
    return ServiceSchedulePreview(
      valid: false,
      validationError: message,
      scheduleStatus: scheduleStatus,
      timezone: tzName,
      serviceDateLocal: serviceDate,
      closingDateLocal: closingDate,
      localStartTime: startTime,
      localClosingTime: closingTime,
      overnightEndsNextDay: overnightEndsNextDay,
      canGenerateReminders: false,
      delaysMinutes: delaysMinutes,
      deadlineMinutes: deadlineMinutes,
      deadlineLabel: formatDelayLabel(deadlineMinutes),
      useActualClosingForReminders: useActualClosing,
    );
  }
}
