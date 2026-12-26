import 'dart:convert';
import 'dart:typed_data';

import 'file_export_helper_stub.dart'
    if (dart.library.js_interop) 'file_export_helper_web.dart'
    if (dart.library.io) 'file_export_helper_io.dart' as platform_export;

class ExportSaveResult {
  final String fileName;
  final int byteLength;
  final String? localPath;
  final bool triggeredBrowserDownload;

  const ExportSaveResult({
    required this.fileName,
    required this.byteLength,
    this.localPath,
    required this.triggeredBrowserDownload,
  });

  String get userMessage => triggeredBrowserDownload
      ? 'Downloaded $fileName ($byteLength bytes)'
      : 'Saved $fileName ($byteLength bytes) to ${localPath ?? "documents"}';
}

Future<ExportSaveResult> saveBase64ExportFile({
  required String base64Content,
  required String fileName,
  required String mimeType,
}) async {
  final bytes = base64Decode(base64Content);
  return platform_export.saveExportBytesImpl(
    bytes: Uint8List.fromList(bytes),
    fileName: fileName,
    mimeType: mimeType,
  );
}
