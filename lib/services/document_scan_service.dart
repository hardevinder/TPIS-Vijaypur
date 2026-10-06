import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';

class DocumentScanService {
  const DocumentScanService._();

  // The Play-services scanner is presented in a separate Android activity.
  // Starting a second instance before that activity has returned can leave a
  // blank scanner activity on some devices.
  static bool _scanInProgress = false;

  static String _localPath(String raw) {
    if (raw.isEmpty) return '';
    final uri = Uri.tryParse(raw);
    if (uri != null && uri.scheme == 'file') {
      try {
        return uri.toFilePath();
      } catch (_) {}
    }
    return raw.replaceFirst(RegExp(r'^file://'), '');
  }

  /// Opens Android's document scanner directly (gallery import disabled).
  /// Returns a local multi-page PDF path, or null when the teacher cancels.
  static Future<String?> scanPdf({int pageLimit = 10}) async {
    if (kIsWeb || !Platform.isAndroid) {
      throw UnsupportedError('Direct document scan is available on Android.');
    }

    if (_scanInProgress) return null;
    _scanInProgress = true;

    // Keeping this bounded materially reduces the native scanner's peak memory
    // use when it creates the PDF before returning control to Flutter.
    final safePageLimit = pageLimit.clamp(1, 10).toInt();

    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const {DocumentFormat.pdf},
        mode: ScannerMode.base,
        pageLimit: safePageLimit,
        isGalleryImport: false,
      ),
    );

    try {
      final result = await scanner.scanDocument();
      final path = _localPath(result.pdf?.uri.trim() ?? '');
      if (path.isEmpty) return null;
      final file = File(path);
      if (!await file.exists()) {
        throw const FileSystemException('Scanned PDF was not created');
      }
      return path;
    } on PlatformException catch (error) {
      final message = error.message ?? error.code;
      if (message.toLowerCase().contains('cancel')) return null;
      rethrow;
    } finally {
      try {
        await scanner.close();
      } finally {
        _scanInProgress = false;
      }
    }
  }
}
