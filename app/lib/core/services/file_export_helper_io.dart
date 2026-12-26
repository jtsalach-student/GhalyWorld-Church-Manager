import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'file_export_helper.dart';

Future<ExportSaveResult> saveExportBytesImpl({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  Directory targetDir;
  try {
    targetDir = await getApplicationDocumentsDirectory();
  } catch (_) {
    targetDir = Directory.systemTemp;
  }
  final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
  final file = File('${targetDir.path}/$safeName');
  await file.writeAsBytes(bytes, flush: true);
  return ExportSaveResult(
    fileName: safeName,
    byteLength: bytes.length,
    localPath: file.path,
    triggeredBrowserDownload: false,
  );
}
