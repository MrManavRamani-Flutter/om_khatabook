import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../models/party.dart';
import '../utils/challan_text_parser.dart';

/// Cross-platform offline OCR service (no cloud AI APIs).
/// - Android / iOS: uses Google ML Kit on-device TextRecognizer.
/// - macOS: uses native Apple Vision (VNRecognizeTextRequest) via MethodChannel.
class ChallanOcrService {
  static const MethodChannel _macOsChannel = MethodChannel('om_khatabook/ocr');

  static bool get isSupported {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS || Platform.isMacOS;
  }

  /// Extracts raw text offline from an image file path.
  static Future<String> recognizeTextFromImage(String imagePath) async {
    if (kIsWeb) {
      throw UnsupportedError('Offline OCR is not supported on Web.');
    }

    if (Platform.isAndroid || Platform.isIOS) {
      final inputImage = InputImage.fromFilePath(imagePath);
      final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      try {
        final recognized = await textRecognizer.processImage(inputImage);
        return recognized.text;
      } finally {
        await textRecognizer.close();
      }
    }

    if (Platform.isMacOS) {
      final result = await _macOsChannel.invokeMethod<String>(
        'recognizeText',
        {'path': imagePath},
      );
      return result ?? '';
    }

    throw UnsupportedError(
      'Offline OCR is supported on Android, iOS, and macOS.',
    );
  }

  /// Runs offline OCR on [imagePath] and parses challan/bill fields using pure Dart rules.
  static Future<ParsedChallanData> scanAndParse(
    String imagePath, {
    required List<Party> parties,
  }) async {
    final rawText = await recognizeTextFromImage(imagePath);
    return ChallanTextParser.parse(rawText, parties: parties);
  }
}

