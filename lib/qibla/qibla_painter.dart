import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'kaaba_glyph.dart';
import 'qibla_config.dart';
import 'qibla_controller.dart';

/// SVG ile aynı koordinat sistemi (viewBox -165..165): çizimi merkeze alıp ölçekler.
void _applyViewBox(Canvas canvas, Size size) {
  canvas.translate(size.width / 2, size.height / 2);
  canvas.scale(size.shortestSide / 330);
}

/// Hareketsiz kısım: gölge + kadran + halka. RepaintBoundary içinde BİR KEZ çizilir,
/// sonraki karelerde yeniden boyanmaz (bulanık gölge en pahalı parçadır).
class QiblaFacePainter extends CustomPainter {
  const QiblaFacePainter();

  @override
  void paint(Canvas canvas, Size size) {
    _applyViewBox(canvas, size);

    canvas.drawCircle(
      Offset.zero,
      155,
      Paint()
        ..color = const Color(0x8C000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawCircle(
      Offset.zero,
      155,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF263D32), Color(0xFF14251E)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 155)),
    );
    canvas.drawCircle(
      Offset.zero,
      155,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = const Color(0xFF789184),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Hareketli kısım: harfler, iğne, Kâbe rozeti, merkez.
class QiblaCompassPainter extends CustomPainter {
  QiblaCompassPainter(this.c)
      : super(repaint: Listenable.merge([c.repaint, KaabaGlyph.instance])) {
    KaabaGlyph.ensureLoaded();
  }

  final QiblaController c;

  static const double _letterR = 126;
  static const double _badgeY = -123;

  // Harf düzenleri bir kez hesaplanır (renk değişince yenisi eklenir).
  static final Map<String, TextPainter> _textCache = {};

  @override
  void paint(Canvas canvas, Size size) {
    _applyViewBox(canvas, size);

    final st = c.visualState;
    final main = QiblaPalette.main(st);
    final soft = QiblaPalette.soft(st);
    final reading = c.hasReading;
    final u = reading ? c.northAngle : 0.0;

    // Harfler: telefonla ters yönde döner ama hep dik durur.
    const letters = [('N', 0.0), ('E', 90.0), ('S', 180.0), ('W', 270.0)];
    for (final (label, a) in letters) {
      final r = (a - u) * math.pi / 180;
      final isN = label == 'N';
      _text(
        canvas,
        label,
        Offset(_letterR * math.sin(r), -_letterR * math.cos(r)),
        isN ? 25 : 21,
        isN ? main : const Color(0xFFA8C2B3),
      );
    }

    if (reading) {
      final na = c.needleAngle * math.pi / 180;
      canvas.save();
      canvas.rotate(na);

      canvas.drawPath(
        Path()
          ..moveTo(0, -100)
          ..lineTo(12, 0)
          ..lineTo(0, -20)
          ..lineTo(-12, 0)
          ..close(),
        Paint()..color = main,
      );
      canvas.drawPath(
        Path()
          ..moveTo(0, 20)
          ..lineTo(12, 0)
          ..lineTo(0, 100)
          ..lineTo(-12, 0)
          ..close(),
        Paint()..color = soft,
      );

      // Kâbe rozeti: iğneyle döner, ama hep dik kalır.
      canvas.save();
      canvas.translate(0, _badgeY);
      canvas.rotate(-na);
      canvas.scale(c.popScale);
      canvas.drawCircle(Offset.zero, 20, Paint()..color = const Color(0xFF14251E));
      canvas.drawCircle(
        Offset.zero,
        20,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = main,
      );
      _kaaba(canvas, Offset.zero);
      canvas.restore();

      canvas.restore();
    } else {
      // Başlamadan önce: halkasız Kâbe üstte (orijinal görünüm).
      _kaaba(canvas, const Offset(0, _badgeY));
    }

    // Merkez
    canvas.drawCircle(Offset.zero, 11, Paint()..color = const Color(0xFFF5D76E));
    canvas.drawCircle(
      Offset.zero,
      11,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..color = Colors.white,
    );
  }

  /// Kâbe: emoji bitmap'i (orijinaldeki gibi kırpılmış ve tam ortalanmış);
  /// emoji fontu yoksa vektör yedek.
  void _kaaba(Canvas canvas, Offset center) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    final g = KaabaGlyph.instance.value;
    if (g != null) {
      canvas.drawImageRect(
        g.image,
        g.src,
        g.dest,
        Paint()..filterQuality = FilterQuality.high,
      );
    } else {
      void poly(List<double> p, int color) {
        final path = Path()..moveTo(p[0], p[1]);
        for (var i = 2; i < p.length; i += 2) {
          path.lineTo(p[i], p[i + 1]);
        }
        canvas.drawPath(path..close(), Paint()..color = Color(color));
      }

      poly([-13, -8, -4, -12, 13, -12, 4, -8], 0xFF868A96);
      poly([-13, -8, 4, -8, 4, 12, -13, 12], 0xFF5A5D68);
      poly([4, -8, 13, -12, 13, 8, 4, 12], 0xFF3B3D47);
      poly([-13, -4, 4, -4, 4, 0, -13, 0], 0xFFF2B630);
      poly([4, -4, 13, -8, 13, -4, 4, 0], 0xFFC98F19);
      poly([-6, 3, -1, 3, -1, 12, -6, 12], 0xFFF2B630);
    }
    canvas.restore();
  }

  void _text(Canvas canvas, String t, Offset center, double size, Color color) {
    final key = '$t|$size|${color.toARGB32()}';
    final tp = _textCache.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(
            fontSize: size,
            color: color,
            fontWeight: FontWeight.w700,
            fontFamily: QiblaConfig.fontFamily,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant QiblaCompassPainter old) => old.c != c;
}
