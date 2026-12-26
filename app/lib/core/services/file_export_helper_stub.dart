import 'dart:typed_data';

import 'file_export_helper.dart';

Future<ExportSaveResult> saveExportBytesImpl({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  return ExportSaveResult(
    fileName: fileName,
    byteLength: bytes.length,
    localPath: null,
    triggeredBrowserDownload: false,
  );
}
