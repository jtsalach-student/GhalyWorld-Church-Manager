import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

class ImportedServiceStatsRow {
  final String? serviceDate;
  final int? attendeesAbove12;
  final int? attendeesBelow12;
  final int? totalAttendance;
  final int? newConverts;
  final int? firstTimers;
  final double? titheAmount;
  final double? offeringAmount;

  const ImportedServiceStatsRow({
    this.serviceDate,
    this.attendeesAbove12,
    this.attendeesBelow12,
    this.totalAttendance,
    this.newConverts,
    this.firstTimers,
    this.titheAmount,
    this.offeringAmount,
  });

  bool get hasAnyValue =>
      attendeesAbove12 != null ||
      attendeesBelow12 != null ||
      totalAttendance != null ||
      newConverts != null ||
      firstTimers != null ||
      titheAmount != null ||
      offeringAmount != null;
}

class ServiceStatsImporter {
  static List<ImportedServiceStatsRow> parseBytes({
    required Uint8List bytes,
    required String fileName,
  }) {
    final lower = fileName.toLowerCase();
    final List<List<String>> grid;
    if (lower.endsWith('.xlsx')) {
      grid = _parseXlsx(bytes);
    } else if (lower.endsWith('.csv') || lower.endsWith('.txt')) {
      grid = _parseCsv(utf8.decode(bytes, allowMalformed: true));
    } else {
      throw const FormatException(
        'Please upload an Excel (.xlsx) or CSV (.csv) file.',
      );
    }

    final nonEmpty = grid
        .where((r) => r.any((c) => c.trim().isNotEmpty))
        .toList();
    if (nonEmpty.isEmpty) {
      throw const FormatException(
        'The uploaded spreadsheet is empty. Add your service stats and try again.',
      );
    }

    // Check if horizontal table (Row 0 has >= 2 recognizable headers)
    final headerMap = _mapHeaders(nonEmpty.first);
    if (headerMap.length >= 2 && nonEmpty.length >= 2) {
      final results = <ImportedServiceStatsRow>[];
      for (var i = 1; i < nonEmpty.length; i++) {
        final row = nonEmpty[i];
        final parsed = _rowFromColumns(row, headerMap);
        if (parsed.hasAnyValue) {
          results.add(parsed);
        }
      }
      if (results.isEmpty) {
        throw const FormatException(
          'Found column headers, but no numeric service stats rows below them.',
        );
      }
      return results;
    }

    // Fallback: vertical key-value sheet (Col 0 = label, Col 1 = value)
    final kv = <String, String>{};
    for (final row in nonEmpty) {
      if (row.length >= 2) {
        final k = _normalizeKey(row[0]);
        final v = row[1].trim();
        if (k.isNotEmpty && v.isNotEmpty) {
          kv[k] = v;
        }
      }
    }
    final single = _rowFromKeyValues(kv);
    if (!single.hasAnyValue) {
      throw const FormatException(
        'Could not match columns in this sheet. Include headers like Above 12, Below 12, Total, New Convert, First Timers, Tithe, and Offering.',
      );
    }
    return [single];
  }

  static List<List<String>> _parseCsv(String raw) {
    final lines = const LineSplitter().convert(raw);
    if (lines.isEmpty) return const [];
    final firstLine = lines.first;
    final delimiter =
        (';'.allMatches(firstLine).length > ','.allMatches(firstLine).length)
            ? ';'
            : ',';
    return lines.map((line) => _splitCsvLine(line, delimiter)).toList();
  }

  static List<String> _splitCsvLine(String line, String delimiter) {
    final cells = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == delimiter && !inQuotes) {
        cells.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    cells.add(buf.toString().trim());
    return cells;
  }

  static List<List<String>> _parseXlsx(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final sharedStrings = <String>[];
    final ssFile = archive.findFile('xl/sharedStrings.xml');
    if (ssFile != null) {
      final doc = XmlDocument.parse(
        utf8.decode(ssFile.content as List<int>, allowMalformed: true),
      );
      for (final si in doc.findAllElements('si')) {
        final text = si.findAllElements('t').map((e) => e.innerText).join();
        sharedStrings.add(text);
      }
    }

    ArchiveFile? sheetFile = archive.findFile('xl/worksheets/sheet1.xml');
    sheetFile ??= archive.files.cast<ArchiveFile?>().firstWhere(
          (f) =>
              f != null &&
              f.name.startsWith('xl/worksheets/sheet') &&
              f.name.endsWith('.xml'),
          orElse: () => null,
        );
    if (sheetFile == null) {
      throw const FormatException('No worksheet found inside the Excel file.');
    }

    final sheetDoc = XmlDocument.parse(
      utf8.decode(sheetFile.content as List<int>, allowMalformed: true),
    );
    final grid = <List<String>>[];
    for (final rowEl in sheetDoc.findAllElements('row')) {
      final rowCells = <int, String>{};
      var maxCol = -1;
      for (final cell in rowEl.findElements('c')) {
        final ref = cell.getAttribute('r') ?? '';
        final colIdx = _colIndexFromRef(ref);
        if (colIdx > maxCol) maxCol = colIdx;
        final type = cell.getAttribute('t');
        String value = '';
        if (type == 's') {
          final vStr = cell.getElement('v')?.innerText ?? '';
          final idx = int.tryParse(vStr);
          if (idx != null && idx >= 0 && idx < sharedStrings.length) {
            value = sharedStrings[idx];
          }
        } else if (type == 'inlineStr') {
          value = cell.findAllElements('t').map((e) => e.innerText).join();
        } else {
          value = cell.getElement('v')?.innerText ?? '';
        }
        rowCells[colIdx] = value.trim();
      }
      if (maxCol >= 0) {
        grid.add(List.generate(maxCol + 1, (i) => rowCells[i] ?? ''));
      }
    }
    return grid;
  }

  static int _colIndexFromRef(String ref) {
    final letters = ref.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    var idx = 0;
    for (var i = 0; i < letters.length; i++) {
      idx = idx * 26 + (letters.codeUnitAt(i) - 64);
    }
    return idx > 0 ? idx - 1 : 0;
  }

  static String _normalizeKey(String raw) {
    return raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  static String? _classifyField(String normalizedKey) {
    if (normalizedKey.contains('date')) return 'date';
    if (normalizedKey.contains('above12') ||
        normalizedKey.contains('adults') ||
        normalizedKey == 'above') {
      return 'above12';
    }
    if (normalizedKey.contains('below12') ||
        normalizedKey.contains('below') ||
        normalizedKey.contains('children') ||
        normalizedKey.contains('kids')) {
      return 'below12';
    }
    if (normalizedKey.contains('total') || normalizedKey == 'attendance') {
      return 'total';
    }
    if (normalizedKey.contains('convert')) return 'newConvert';
    if (normalizedKey.contains('firsttimer') || normalizedKey.contains('visitor')) {
      return 'firstTimers';
    }
    if (normalizedKey.contains('tithe')) return 'tithe';
    if (normalizedKey.contains('offering')) return 'offering';
    return null;
  }

  static Map<int, String> _mapHeaders(List<String> headers) {
    final map = <int, String>{};
    for (var i = 0; i < headers.length; i++) {
      final field = _classifyField(_normalizeKey(headers[i]));
      if (field != null) {
        map[i] = field;
      }
    }
    return map;
  }

  static ImportedServiceStatsRow _rowFromColumns(
    List<String> row,
    Map<int, String> headerMap,
  ) {
    final values = <String, String>{};
    for (final entry in headerMap.entries) {
      if (entry.key < row.length) {
        values[entry.value] = row[entry.key].trim();
      }
    }
    return _buildRow(values);
  }

  static ImportedServiceStatsRow _rowFromKeyValues(Map<String, String> kv) {
    final values = <String, String>{};
    for (final entry in kv.entries) {
      final field = _classifyField(entry.key);
      if (field != null) {
        values[field] = entry.value;
      }
    }
    return _buildRow(values);
  }

  static ImportedServiceStatsRow _buildRow(Map<String, String> values) {
    var above12 = _parseInt(values['above12']);
    var below12 = _parseInt(values['below12']);
    var total = _parseInt(values['total']);

    if (total != null) {
      if (above12 == null && below12 != null) {
        above12 = (total - below12).clamp(0, total);
      } else if (above12 == null && below12 == null) {
        above12 = total;
      } else if (below12 == null && above12 != null) {
        below12 = (total - above12).clamp(0, total);
      }
    } else if (above12 != null || below12 != null) {
      total = (above12 ?? 0) + (below12 ?? 0);
    }

    return ImportedServiceStatsRow(
      serviceDate: _parseDate(values['date']),
      attendeesAbove12: above12,
      attendeesBelow12: below12,
      totalAttendance: total,
      newConverts: _parseInt(values['newConvert']),
      firstTimers: _parseInt(values['firstTimers']),
      titheAmount: _parseDouble(values['tithe']),
      offeringAmount: _parseDouble(values['offering']),
    );
  }

  static String _normalizeNumericText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.toUpperCase() == 'O') return '0';
    return trimmed.replaceAll(RegExp(r'[^0-9.-]'), '');
  }

  static int? _parseInt(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final cleaned = _normalizeNumericText(raw);
    if (cleaned.isEmpty) return null;
    final d = double.tryParse(cleaned);
    return d?.round();
  }

  static double? _parseDouble(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final cleaned = _normalizeNumericText(raw);
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  static String? _parseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final s = raw.trim();
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return s;
    final slash = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(s);
    if (slash != null) {
      final dd = slash.group(1)!.padLeft(2, '0');
      final mm = slash.group(2)!.padLeft(2, '0');
      final yyyy = slash.group(3)!;
      return '$yyyy-$mm-$dd';
    }
    // Excel serial date (days since 1899-12-30)
    final serial = double.tryParse(s);
    if (serial != null && serial > 20000 && serial < 90000) {
      final dt = DateTime.utc(1899, 12, 30).add(Duration(days: serial.round()));
      final yyyy = dt.year.toString().padLeft(4, '0');
      final mm = dt.month.toString().padLeft(2, '0');
      final dd = dt.day.toString().padLeft(2, '0');
      return '$yyyy-$mm-$dd';
    }
    return null;
  }
}
