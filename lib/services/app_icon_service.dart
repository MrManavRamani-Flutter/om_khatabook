import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Switches the live macOS Dock / Finder / Desktop icon AND Windows Taskbar / Window icon
/// between the two bundled OM Mavtar Group logo presets, with optional app restart.
class AppIconService {
  static const MethodChannel _channel = MethodChannel('om_khatabook/app_icon');

  static Future<bool> applyAppIconPreset(
    String presetAssetPath, {
    bool restartApp = false,
  }) async {
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) {
      return true;
    }
    if (!Platform.isMacOS && !Platform.isWindows) {
      return false;
    }
    try {
      final result = await _channel.invokeMethod<bool>('setAppIcon', {
        'preset': presetAssetPath,
        'restart': restartApp,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('AppIconService.applyAppIconPreset warning: $e');
      return false;
    }
  }
}

