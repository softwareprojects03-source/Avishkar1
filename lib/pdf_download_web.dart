import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<bool> downloadPdf(Uint8List bytes, String filename) async {
  if (bytes.isEmpty) return false;
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'application/pdf'),
  );
  final url = web.URL.createObjectURL(blob);
  final body = web.document.body;
  if (body == null) {
    web.URL.revokeObjectURL(url);
    return false;
  }
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  body.append(anchor);
  anchor.click();
  anchor.remove();
  // Let the browser finish the download before releasing its object URL.
  web.window.setTimeout(
    (() => web.URL.revokeObjectURL(url)).toJS,
    null,
    60000,
  );
  return true;
}

bool openPdf(Uint8List bytes) {
  if (bytes.isEmpty) return false;
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'application/pdf'),
  );
  final url = web.URL.createObjectURL(blob);
  final opened = web.window.open(url, '_blank');
  if (opened == null) {
    web.URL.revokeObjectURL(url);
    return false;
  }
  // Keep the object URL valid while the PDF viewer is open. The browser
  // releases it when the page is closed.
  return true;
}
