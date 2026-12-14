import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'kaaba_glyph.dart';
import 'qibla_config.dart';
import 'qibla_controller.dart';

/// SVG ile aynı koordinat sistemi (viewBox -165..165): çizimi merkeze alıp ölçekler.
/// Yüz yarıçapı 155 birimdir (referans pusula resminde 477 px).
void _applyViewBox(Canvas canvas, Size size) {
  canvas.translate(size.width / 2, size.height / 2);
  canvas.scale(size.shortestSide / 330);
}

/// Hareketsiz kısım: gölge, lacivert kadran, merkez parıltısı, halkalar, çentikler.
/// RepaintBoundary içinde BİR KEZ çizilir, sonraki karelerde yeniden boyanmaz.
class QiblaFacePainter extends CustomPainter {
  const QiblaFacePainter();

  @override
  void paint(Canvas canvas, Size size) {
    _applyViewBox(canvas, size);
    const r = 155.0;
    final face = Rect.fromCircle(center: Offset.zero, radius: r);

    // Yumuşak gölge
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..color = const Color(0x99000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );

    // Kadran zemini: sol-üst koyu, sağ/alt biraz açık lacivert
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF071120),
            Color(0xFF081323),
            Color(0xFF0A1629),
            Color(0xFF0D1B35),
            Color(0xFF0A1930),
            Color(0xFF0A172C),
          ],
          stops: [0.0, 0.2, 0.35, 0.5, 0.7, 1.0],
        ).createShader(face),
    );

    // Merkezdeki camgöbeği parıltı
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          61.7,
          [
            const Color.fromRGBO(28, 95, 110, .70),
            const Color.fromRGBO(28, 95, 110, .63),
            const Color.fromRGBO(28, 95, 110, .44),
            const Color.fromRGBO(28, 95, 110, .24),
            const Color.fromRGBO(28, 95, 110, .09),
            const Color.fromRGBO(28, 95, 110, 0),
          ],
          [0.0, 0.21, 0.42, 0.63, 0.84, 1.0],
        ),
    );

    // Dış halkanın iç tarafındaki koyu şerit
    canvas.drawCircle(
      Offset.zero,
      150.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFF0A1832),
    );

    // Çentikler (10°'de bir): 30° ve 90° katları parlak mavi ve uzun, aradakiler kısa ve sönük
    for (var deg = 0; deg < 360; deg += 10) {
      final double r0;
      final double w;
      final Color col;
      if (deg % 90 == 0) {
        r0 = 138.8;
        w = 1.6;
        col = const Color(0xFF4AA6EA);
      } else if (deg % 30 == 0) {
        r0 = 138.8;
        w = 1.3;
        col = const Color(0xFF4AA6EA);
      } else {
        r0 = 141.6;
        w = 1.0;
        col = const Color(0xFF3E5C7C);
      }
      final a = deg * math.pi / 180;
      canvas.drawLine(
        Offset(r0 * math.sin(a), -r0 * math.cos(a)),
        Offset(147.4 * math.sin(a), -147.4 * math.cos(a)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..color = col,
      );
    }

    // İnce iç halka + yanındaki koyu çizgi
    canvas.drawCircle(
      Offset.zero,
      145.8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF040D21),
    );
    canvas.drawCircle(
      Offset.zero,
      147.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFF3A85C2),
    );

    // Dış halka: sol-üstte açık camgöbeği → sağ-altta koyu mavi
    canvas.drawCircle(
      Offset.zero,
      153.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF79D0FF), Color(0xFF2C86DE), Color(0xFF1560C4)],
          stops: [0.0, 0.45, 1.0],
        ).createShader(face),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _Sprite {
  const _Sprite(this.image, this.w, this.h);
  final ui.Image image;
  final double w; // birim cinsinden genişlik
  final double h;
}

/// Hareketli kısım: harfler (parıltılı), iğne, Kâbe rozeti, merkez.
class QiblaCompassPainter extends CustomPainter {
  QiblaCompassPainter(this.c)
      : super(repaint: Listenable.merge([c.repaint, KaabaGlyph.instance])) {
    KaabaGlyph.ensureLoaded();
  }

  final QiblaController c;

  static const double _letterR = 126;
  static const double _badgeY = -123;
  static const double _needle = 98; // iğne yarı uzunluğu
  static const double _halfW = 11.9; // iğne yarı genişliği
  static const double _sprite4 = 4; // harf sprite çözünürlük çarpanı

  // Parıltılı harfler bir kez görüntüye çevrilir (her karede bulanıklık hesaplanmaz).
  static final Map<String, _Sprite> _sprites = {};

  @override
  void paint(Canvas canvas, Size size) {
    _applyViewBox(canvas, size);

    final st = c.visualState;
    final main = QiblaPalette.main(st);
    final reading = c.hasReading;
    final u = reading ? c.northAngle : 0.0;

    // Harfler: telefonla ters yönde döner ama hep dik durur.
    const letters = [('N', 0.0), ('E', 90.0), ('S', 180.0), ('W', 270.0)];
    for (final (label, a) in letters) {
      final r = (a - u) * math.pi / 180;
      final isN = label == 'N';
      _letter(
        canvas,
        label,
        Offset(_letterR * math.sin(r), -_letterR * math.cos(r)),
        isN ? 25 : 21,
        isN ? main : QiblaPalette.letter,
      );
    }

    if (reading) {
      final na = c.needleAngle * math.pi / 180;
      canvas.save();
      canvas.rotate(na);

      // Üst yarı (Kâbe'ye bakan): yeşil ya da kırmızı degrade
      final topColors = st == QiblaVisualState.ok
          ? const [Color(0xFF42FD8F), Color(0xFF20DF84)]
          : const [Color(0xFFFF6A56), Color(0xFFD63A2C)];
      canvas.drawPath(
        Path()
          ..moveTo(0, -_needle)
          ..lineTo(_halfW, 0)
          ..lineTo(-_halfW, 0)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(
              const Offset(0, -_needle), Offset.zero, topColors),
      );
      // Alt yarı: buz mavisi
      canvas.drawPath(
        Path()
          ..moveTo(0, _needle)
          ..lineTo(_halfW, 0)
          ..lineTo(-_halfW, 0)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(0, _needle),
            const [Color(0xFFD9F0FF), Color(0xFFB4DEFF)],
          ),
      );

      // Kâbe rozeti: iğneyle döner, ama hep dik kalır.
      canvas.save();
      canvas.translate(0, _badgeY);
      canvas.rotate(-na);
      canvas.scale(c.popScale);
      // dış parıltı
      canvas.drawCircle(
        Offset.zero,
        20,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = main.withValues(alpha: .55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.2),
      );
      canvas.drawCircle(Offset.zero, 20, Paint()..color = const Color(0xFF0B1824));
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

    // Merkez: altın sarısı
    canvas.drawCircle(Offset.zero, 11, Paint()..color = const Color(0xFFFFD500));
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

  /// Parıltılı harf: önceden görüntüye çevrilip her karede hızlıca çizilir.
  void _letter(Canvas canvas, String t, Offset center, double size, Color color) {
    final key = '$t|$size|${color.toARGB32()}';
    final sp = _sprites.putIfAbsent(key, () {
      const s = _sprite4;
      final fs = size * s;
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(
            fontSize: fs,
            color: color,
            fontFamily: QiblaConfig.fontFamily,
            fontWeight: FontWeight.w400,
            height: 1,
            shadows: [
              Shadow(color: color.withValues(alpha: .85), blurRadius: fs * 0.30),
              Shadow(color: color.withValues(alpha: .55), blurRadius: fs * 0.70),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pad = fs * 0.9;
      final w = (tp.width + 2 * pad).ceil();
      final h = (tp.height + 2 * pad).ceil();
      final rec = ui.PictureRecorder();
      tp.paint(Canvas(rec), Offset(pad, pad));
      final img = rec.endRecording().toImageSync(w, h);
      return _Sprite(img, w / s, h / s);
    });
    canvas.drawImageRect(
      sp.image,
      Rect.fromLTWH(0, 0, sp.image.width.toDouble(), sp.image.height.toDouble()),
      Rect.fromCenter(center: center, width: sp.w, height: sp.h),
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(covariant QiblaCompassPainter old) => old.c != c;
}
