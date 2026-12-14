import 'package:flutter/material.dart';

/// Ayarlar — orijinal index.html'deki CFG ile birebir aynı değerler.
class QiblaConfig {
  QiblaConfig._();

  static const double alignEnter = 3; // ° — içine girince "kıble yönünde"
  static const double alignExit = 6; // ° — dışına çıkınca biter (yanıp sönmeyi önler)
  static const double dwellMs = 120; // ms — titreşimden önce yönde kalma süresi
  static const double buzzCooldownMs = 1200; // ms — iki uyarı arası en az süre
  static const int buzzMs = 70; // ms — tek, çok kısa "tık"
  // Zamana dayalı yumuşatma (sensör hızından bağımsız): küçük hareketlerde yavaş/sakin,
  // büyük dönüşlerde hızlı takip. Daha duyarlı için sayıları küçültün.
  static const double tauSlowMs = 320; // ms — durağan/yavaş harekette
  static const double tauFastMs = 35; // ms — hızlı dönüşte
  static const double smoothRange = 40; // ° — bu farkta tauFast'a ulaşır
  static const double popPeriodMs = 2600; // ms — Kâbe halkasının ileri-geri turu
  static const double popAmount = 0.065; // ±%6,5
  static const double sensorTimeoutMs = 5000;

  /// Düşük kalibrasyon uyarısı için eşik (flutter_compass `accuracy`, derece cinsinden sapma).
  static const double calibrationWarnDeg = 30;

  /// Telefon yatay/dik geçişi (histerezis) — orijinaldeki 0.5 / 0.62.
  static const double flatExit = 0.5;
  static const double flatEnter = 0.62;

  /// Cihazın serif yazı tipi. Liberation Serif gömerseniz 'KibleSerif' yazın.
  static const String fontFamily = 'serif';
}

enum QiblaVisualState { idle, ok, bad }

class QiblaPalette {
  QiblaPalette._();

  // Uygulama zemini: çok koyu lacivert
  static const Color bg = Color(0xFF070F1D);
  static const Color bgCenter = Color(0xFF0F2342);

  static const Color good = Color(0xFF3FFB8E); // iğnenin yeşili (kıble yönünde)
  static const Color bad = Color(0xFFF2503F); // iğnenin kırmızısı
  static const Color badText = Color(0xFFFF5C4D); // "Sola/Sağa dön" ve sapma yazıları
  static const Color idle = Color(0xFF7F9BB8);
  static const Color idleText = Color(0xFFD3E4F7);
  static const Color needleIce = Color(0xFFBFE6FF); // iğnenin alt yarısı: buz mavisi
  static const Color letter = Color(0xFF4DB4FF); // E / S / W harfleri
  static const Color title = Color(0xFF8FCBFF); // başlık: açık mavi
  static const Color target = Color(0xFF3FFB8E); // 'Kıble açısı' satırı

  // Arayüz yazı/çizgi tonları (lacivert zemine göre)
  static const Color phoneLabel = Color(0xFF7CC4FF); // "Telefon yönü:" yazısı (gök mavisi)
  static const Color textSoft = Color(0xFFA9C0DB);
  static const Color noteDim = Color(0xFF6F89A8);
  static const Color noteDim2 = Color(0xFF8AA3C2);
  static const Color cardFill = Color(0xFF0F2744);
  static const Color cardBorder = Color(0xFF2E5C94);

  static Color main(QiblaVisualState s) => switch (s) {
        QiblaVisualState.ok => good,
        QiblaVisualState.bad => bad,
        QiblaVisualState.idle => idle,
      };

  static Color text(QiblaVisualState s) => switch (s) {
        QiblaVisualState.ok => good,
        QiblaVisualState.bad => badText,
        QiblaVisualState.idle => idleText,
      };

  /// İğnenin Kâbe'siz (alt) yarısı her durumda buz mavisi.
  static Color soft(QiblaVisualState s) => needleIce;
}
