import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// 🕋 (U+1F54B) emojisini cihazın emoji fontundan çizer, görünen piksellerin sınırına kırpar
/// ve rozetin tam ortasına oturacak şekilde ölçekler — orijinal index.html'deki buildKaaba ile
/// aynı algoritma (sınır kutusu merkezi + görsel ağırlık merkezinin ortası).
///
/// Emoji çizilemezse (renksiz/boş çıktı) [instance] null kalır, painter vektör Kâbe'ye düşer.
class KaabaGlyph {
  KaabaGlyph._(this.image, this.src, this.dest);

  /// Tüm emoji bitmap'i.
  final ui.Image image;

  /// Bitmap içinde kırpılacak bölge.
  final Rect src;

  /// Rozet merkezi (0,0) alınarak yerleşecek hedef dikdörtgen (rozet birimleri, halka r=20).
  final Rect dest;

  /// Rozet içinde şeklin kaplayacağı en büyük kenar (halka r=20 → 27).
  static const double _fit = 27;

  static final ValueNotifier<KaabaGlyph?> instance = ValueNotifier(null);
  static bool _started = false;

  static Future<void> ensureLoaded() async {
    if (_started) return;
    _started = true;
    try {
      instance.value = await _build();
    } catch (_) {
      instance.value = null;
    }
  }

  static Future<KaabaGlyph?> _build() async {
    const n = 240;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final tp = TextPainter(
      text: const TextSpan(text: '\u{1F54B}', style: TextStyle(fontSize: 150)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset((n - tp.width) / 2, (n - tp.height) / 2));
    final img = await rec.endRecording().toImage(n, n);
    final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (bd == null) return null;
    final d = bd.buffer.asUint8List();

    var x0 = n, y0 = n, x1 = -1, y1 = -1; // yumuşak kenarlı tüm pikseller
    var sx0 = n, sy0 = n, sx1 = -1, sy1 = -1; // belirgin pikseller (gölge/saçak hariç)
    double sum = 0, mx = 0, my = 0;
    var colored = 0;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final i = (y * n + x) * 4;
        final a = d[i + 3];
        if (a < 24) continue;
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
        sum += a;
        mx += a * x;
        my += a * y;
        if (a >= 128) {
          if (x < sx0) sx0 = x;
          if (x > sx1) sx1 = x;
          if (y < sy0) sy0 = y;
          if (y > sy1) sy1 = y;
        }
        if (d[i] - d[i + 2] > 70) colored++; // altın şerit → gerçek renkli emoji
      }
    }
    if (x1 < 0 || sx1 < 0 || colored < 20) return null;

    // Küp altta ağır göründüğü için yalnızca sınır kutusu değil, ağırlık merkeziyle ortalanır.
    final cx = ((sx0 + sx1 + 1) / 2 + (mx / sum + 0.5)) / 2;
    final cy = ((sy0 + sy1 + 1) / 2 + (my / sum + 0.5)) / 2;

    final w = x1 - x0 + 1, h = y1 - y0 + 1;
    final k = _fit / ((sx1 - sx0 + 1) > (sy1 - sy0 + 1) ? (sx1 - sx0 + 1) : (sy1 - sy0 + 1));
    return KaabaGlyph._(
      img,
      Rect.fromLTWH(x0.toDouble(), y0.toDouble(), w.toDouble(), h.toDouble()),
      Rect.fromLTWH(-(cx - x0) * k, -(cy - y0) * k, w * k, h * k),
    );
  }
}
