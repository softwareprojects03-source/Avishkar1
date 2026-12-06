import 'dart:typed_data';

import 'pdf_download_stub.dart'
    if (dart.library.js_interop) 'pdf_download_web.dart'
    as implementation;

Future<bool> downloadPdf(Uint8List bytes, String filename) =>
    implementation.downloadPdf(bytes, filename);

bool openPdf(Uint8List bytes) => implementation.openPdf(bytes);
