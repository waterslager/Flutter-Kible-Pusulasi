import 'dart:math' as math;

import 'qibla_config.dart';
import 'qibla_math.dart';

/// Uyarlamalı, dairesel düşük geçiren filtre.
/// Değer SARILMAMIŞ tutulur (359→0 sıçraması olmaz).
class HeadingFilter {
  double? _value;

  double? get value => _value;
  bool get hasValue => _value != null;

  /// Ham yönü besler. İlk okumaysa `true` döner.
  bool feed(double raw) {
    final cur = _value;
    if (cur == null) {
      _value = raw;
      return true;
    }
    final d = QiblaMath.angleDiff(raw, cur);
    final k = math.min(1.0, d.abs() / QiblaConfig.smoothRange);
    _value = cur +
        (QiblaConfig.smoothMin +
                (QiblaConfig.smoothMax - QiblaConfig.smoothMin) * k) *
            d;
    return false;
  }

  void reset() => _value = null;
}
