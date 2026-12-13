import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

/// Titreşim — yalnızca Flutter paketleriyle (kendi Kotlin kodu yok).
class QiblaHaptics {
  QiblaHaptics._();

  static Future<void> vibrate(int ms) async {
    try {
      if (await Vibration.hasVibrator() == true) {
        await Vibration.vibrate(duration: ms);
        return;
      }
    } catch (_) {}
    try {
      await HapticFeedback.vibrate();
    } catch (_) {}
  }
}
