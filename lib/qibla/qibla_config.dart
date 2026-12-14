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

  static const Color bg = Color(0xFF101C18);
  static const Color good = Color(0xFF35E58B);
  static const Color goodSoft = Color(0xFFB9F5D4);
  static const Color bad = Color(0xFFE74C3C);
  static const Color badText = Color(0xFFFF7D6E);
  static const Color idle = Color(0xFF7F948A);
  static const Color idleText = Color(0xFFC9D8CF);
  static const Color needleLight = Color(0xFF9CCBFF); // ibrenin diğer (Kâbe'siz) yarısı: açık mavi
  static const Color title = Color(0xFF8FCBFF); // başlık: açık mavi
  static const Color target = Color(0xFF35E58B); // 'Kıble açısı' satırı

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

  static Color soft(QiblaVisualState s) =>
      s == QiblaVisualState.ok ? goodSoft : needleLight;
}
