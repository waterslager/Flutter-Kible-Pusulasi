import 'dart:math' as math;

import 'qibla_config.dart';
import 'qibla_math.dart';

/// Zamana dayalı, uyarlamalı, dairesel düşük geçiren filtre.
/// Sensör olay hızı (Hz) ne olursa olsun aynı hissi verir.
/// Değer SARILMAMIŞ tutulur (359→0 sıçraması olmaz).
class HeadingFilter {
  double? _value;
  double _lastMs = 0;

  double? get value => _value;
  bool get hasValue => _value != null;

  /// Ham yönü besler (`nowMs`: monoton saat, ms). İlk okumaysa `true` döner.
  bool feed(double raw, double nowMs) {
    final cur = _value;
    if (cur == null) {
      _value = raw;
      _lastMs = nowMs;
      return true;
    }
    final dt = (nowMs - _lastMs).clamp(1.0, 100.0);
    _lastMs = nowMs;
    final d = QiblaMath.angleDiff(raw, cur);
    final k = math.min(1.0, d.abs() / QiblaConfig.smoothRange);
    final tau =
        QiblaConfig.tauSlowMs + (QiblaConfig.tauFastMs - QiblaConfig.tauSlowMs) * k;
    _value = cur + (1 - math.exp(-dt / tau)) * d;
    return false;
  }

  void reset() => _value = null;
}
