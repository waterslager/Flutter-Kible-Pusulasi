import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'qibla_config.dart';
import 'qibla_haptics.dart';

/// Kalibrasyon yardımcısı (alttan açılan pencere).
///
/// Not: Telefonun manyetometresini kalibre eden şey 8 çizme HAREKETİDİR; Android bunu
/// sensör katmanında kendisi yapar. Bu pencere hareketin yeterli olup olmadığını ölçer:
/// telefon uzayda farklı yönlere döndükçe ilerleme dolar, her yeni yönde hafif bir "tık"
/// titreşimi verir ve alan şiddetini canlı gösterir.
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
  static const int _az = 12; // yatay dilim sayısı (30°)
  static const int _needed = 16; // tamamlanma için gereken farklı yön sayısı

  late final AnimationController _anim;
  StreamSubscription<MagnetometerEvent>? _sub;
  final Set<int> _bins = {};
  double _field = 0; // µT
  bool _done = false;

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
    final m = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    if (m < 1 || _done) return;
    _field = _field == 0 ? m : _field * 0.85 + m * 0.15;

    final nx = e.x / m, ny = e.y / m, nz = e.z / m;
    var az = math.atan2(ny, nx) * 180 / math.pi; // -180..180
    if (az < 0) az += 360;
    final a = (az / (360 / _az)).floor().clamp(0, _az - 1);
    final b = nz < -0.33 ? 0 : (nz > 0.33 ? 2 : 1); // 3 dikey bant
    final key = b * _az + a;

    var changed = false;
    if (_bins.add(key)) {
      changed = true;
      if (widget.vibration) QiblaHaptics.vibrate(12); // hafif "tık"
      if (_bins.length >= _needed) {
        _done = true;
        if (widget.vibration) QiblaHaptics.vibrate(140);
      }
    }
    if (changed || _bins.length < _needed) {
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_bins.length / _needed).clamp(0.0, 1.0);
    final fieldOk = _field >= 25 && _field <= 65;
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
                  builder: (_, __) =>
                      CustomPaint(painter: _EightPainter(_anim.value, _done)),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _done
                    ? 'Kalibrasyon tamam! Pusulanız hazır.'
                    : 'Telefonu havada yatay bir 8 çizer gibi, bileğinizi çevirerek hareket ettirin.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: _done ? QiblaPalette.good : QiblaPalette.textSoft,
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 10,
                  backgroundColor: const Color(0xFF16305A),
                  valueColor: AlwaysStoppedAnimation(
                      _done ? QiblaPalette.good : QiblaPalette.letter),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _field == 0
                    ? 'Manyetometre okunuyor…'
                    : 'Alan şiddeti: ${_field.toStringAsFixed(0)} µT'
                        '${fieldOk ? '  (normal)' : '  (olağan dışı — mıknatıs/metalden uzaklaşın)'}',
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
                    backgroundColor: _done ? QiblaPalette.good : QiblaPalette.cardBorder,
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
