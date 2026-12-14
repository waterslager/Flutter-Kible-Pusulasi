import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

/// Titreşim — yalnızca Flutter paketleriyle (kendi Kotlin kodu yok).
class QiblaHaptics {
  QiblaHaptics._();

  static bool? _hasVibrator; // her titreşimde kanala sormamak için önbellek

  static Future<void> vibrate(int ms) async {
    try {
      _hasVibrator ??= await Vibration.hasVibrator() == true;
      if (_hasVibrator == true) {
        await Vibration.vibrate(duration: ms);
        return;
      }
    } catch (_) {}
    try {
      await HapticFeedback.vibrate();
    } catch (_) {}
  }
}
