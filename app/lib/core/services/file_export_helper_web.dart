import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'file_export_helper.dart';

@JS('document.createElement')
external _JsElement _createElement(String tagName);

@JS('document.body')
external _JsElement? get _documentBody;

extension type _JsElement(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void appendChild(_JsElement child);
  external void removeChild(_JsElement child);
  external void click();
}

Future<ExportSaveResult> saveExportBytesImpl({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  final cleanMime = mimeType.split(';').first.trim();
  final b64 = base64Encode(bytes);
  final anchor = _createElement('a')
    ..href = 'data:$cleanMime;base64,$b64'
    ..download = fileName;

  final body = _documentBody;
  if (body != null) {
    body.appendChild(anchor);
    anchor.click();
    body.removeChild(anchor);
  } else {
    anchor.click();
  }

  return ExportSaveResult(
    fileName: fileName,
    byteLength: bytes.length,
    localPath: null,
    triggeredBrowserDownload: true,
  );
}
