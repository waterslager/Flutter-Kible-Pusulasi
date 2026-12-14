import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'qibla_config.dart';
import 'qibla_haptics.dart';

/// Kalibrasyon yardımcısı (alttan açılan pencere).
///
/// Not: Telefonun manyetometresini kalibre eden şey 8 çizme HAREKETİDİR; Android bunu
/// sensör katmanında kendisi yapar. Bu pencere şunu ölçer:
///  • Hareket: manyetik alan vektörünün telefona göre toplam dönüşü (derece). Her 60°'de
///    hafif bir "tık" titreşimi verilir; 540° dolunca hareket yeterlidir (birkaç saniye).
///  • Kalite: iyi kalibre bir sensörde alan ŞİDDETİ telefon dönerken de sabit kalır.
///    Son ~2,5 sn'deki şiddet dalgalanması (değişim katsayısı) %15'in altındaysa "kararlı".
Future<void> showQiblaCalibration(BuildContext context, {required bool vibration}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: QiblaPalette.bgCenter,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _CalibrationSheet(vibration: vibration),
  );
}

class _CalibrationSheet extends StatefulWidget {
  const _CalibrationSheet({required this.vibration});
  final bool vibration;

  @override
  State<_CalibrationSheet> createState() => _CalibrationSheetState();
}

class _CalibrationSheetState extends State<_CalibrationSheet>
    with SingleTickerProviderStateMixin {
  static const double _needDeg = 540; // gereken toplam dönüş
  static const double _maxDeg = 1080; // bu kadar döndüyse alan dalgalı olsa da bitir
  static const double _tickDeg = 60; // her 60°'de bir "tık"
  static const int _window = 40; // kalite penceresi (örnek sayısı)
  static const double _stableCv = 0.15; // şiddet dalgalanma eşiği

  late final AnimationController _anim;
  StreamSubscription<MagnetometerEvent>? _sub;
  final List<double> _mags = [];
  double _rot = 0; // toplam dönüş (derece)
  int _ticks = 0;
  double _field = 0; // µT (yumuşatılmış)
  double _cv = 1; // son pencere şiddet dalgalanması
  double? _px, _py, _pz; // önceki birim vektör
  bool _done = false;
  bool _doneUnstable = false;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(seconds: 4))
      ..repeat();
    try {
      _sub = magnetometerEventStream(samplingPeriod: SensorInterval.uiInterval)
          .listen(_onMag, onError: (_) {});
    } catch (_) {}
  }

  void _onMag(MagnetometerEvent e) {
    if (_done) return;
    final m = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    if (m < 1 || m.isNaN) return;
    _field = _field == 0 ? m : _field * 0.85 + m * 0.15;

    // Alan şiddeti dalgalanması (kalite)
    _mags.add(m);
    if (_mags.length > _window) _mags.removeAt(0);
    if (_mags.length >= 15) {
      final mean = _mags.reduce((a, b) => a + b) / _mags.length;
      var v = 0.0;
      for (final x in _mags) {
        v += (x - mean) * (x - mean);
      }
      _cv = math.sqrt(v / _mags.length) / mean;
    }

    // Hareket: ardışık birim vektörler arasındaki açı toplanır
    final nx = e.x / m, ny = e.y / m, nz = e.z / m;
    if (_px != null) {
      final dot = (nx * _px! + ny * _py! + nz * _pz!).clamp(-1.0, 1.0);
      final deg = math.acos(dot) * 180 / math.pi;
      if (deg > 0.8 && deg < 60) _rot += deg; // gürültü ve sıçramaları ele
    }
    _px = nx;
    _py = ny;
    _pz = nz;

    final t = (_rot / _tickDeg).floor();
    if (t > _ticks) {
      _ticks = t;
      if (widget.vibration && !_done) QiblaHaptics.vibrate(12); // hafif "tık"
    }

    final enough = _rot >= _needDeg;
    final stable = _mags.length >= 15 && _cv < _stableCv;
    if ((enough && stable) || _rot >= _maxDeg) {
      _done = true;
      _doneUnstable = !stable;
      if (widget.vibration) QiblaHaptics.vibrate(140);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_rot / _needDeg).clamp(0.0, 1.0);
    final fieldOk = _field >= 25 && _field <= 65;
    final stable = _mags.length >= 15 && _cv < _stableCv;
    final String message;
    final Color messageColor;
    if (_done && !_doneUnstable) {
      message = 'Kalibrasyon tamam! Pusulanız hazır.';
      messageColor = QiblaPalette.good;
    } else if (_done) {
      message =
          'Hareket tamamlandı ama alan dalgalı. Metal/mıknatıstan uzakta tekrar deneyin.';
      messageColor = const Color(0xFFF0C96B);
    } else if (progress >= 1 && !stable) {
      message = 'Hareket yeterli; alanın oturması için yavaşça devam edin…';
      messageColor = QiblaPalette.textSoft;
    } else {
      message =
          'Telefonu havada yatay bir 8 çizer gibi, bileğinizi çevirerek hareket ettirin.';
      messageColor = QiblaPalette.textSoft;
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: DefaultTextStyle.merge(
          style: const TextStyle(
            fontFamily: QiblaConfig.fontFamily,
            color: Colors.white,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Pusula Kalibrasyonu',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: QiblaPalette.title,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 150,
                width: double.infinity,
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (_, __) => CustomPaint(
                    painter: _EightPainter(_anim.value, _done && !_doneUnstable),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.4, color: messageColor),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 10,
                  backgroundColor: const Color(0xFF16305A),
                  valueColor: AlwaysStoppedAnimation(
                      _done && !_doneUnstable ? QiblaPalette.good : QiblaPalette.letter),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _field == 0
                    ? 'Manyetometre okunuyor…'
                    : 'Alan: ${_field.toStringAsFixed(0)} µT'
                        '${fieldOk ? '' : '  (olağan dışı)'}'
                        '   •   ${_mags.length < 15 ? 'ölçülüyor…' : (stable ? 'kararlı ✓' : 'dalgalı')}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: fieldOk ? QiblaPalette.textSoft : const Color(0xFFF0C96B),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: _done && !_doneUnstable
                        ? QiblaPalette.good
                        : QiblaPalette.cardBorder,
                    foregroundColor: QiblaPalette.bg,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    _done ? 'Tamam' : 'Kapat',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 8 (sonsuzluk) eğrisi ve üzerinde dolaşan nokta.
class _EightPainter extends CustomPainter {
  _EightPainter(this.t, this.done);
  final double t;
  final bool done;

  Offset _at(double u, Size s) {
    final a = s.width * 0.34, b = s.height * 0.36;
    final d = 1 + math.sin(u) * math.sin(u);
    return Offset(
      s.width / 2 + a * math.cos(u) / d * 1.5,
      s.height / 2 + b * math.sin(u) * math.cos(u) / d * 2.2,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (var i = 0; i <= 120; i++) {
      final p = _at(i / 120 * 2 * math.pi, size);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF2E5C94),
    );
    final p = _at(t * 2 * math.pi, size);
    canvas.drawCircle(
      p,
      9,
      Paint()
        ..color = (done ? QiblaPalette.good : QiblaPalette.letter).withValues(alpha: .5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(p, 6, Paint()..color = const Color(0xFFFFD500));
  }

  @override
  bool shouldRepaint(covariant _EightPainter old) => old.t != t || old.done != done;
}
