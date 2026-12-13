import 'dart:math' as math;

/// Saf hesap fonksiyonları (Flutter'a bağımlı değil, test edilebilir).
class QiblaMath {
  QiblaMath._();

  static const double kaabaLat = 21.4225;
  static const double kaabaLon = 39.8262;

  static double toRad(double d) => d * math.pi / 180;
  static double toDeg(double r) => r * 180 / math.pi;

  /// 0..360 aralığına getirir.
  static double norm360(double a) => ((a % 360) + 360) % 360;

  /// target - current farkı, -180..180 aralığında. Pozitif → sağa dön.
  static double angleDiff(double target, double current) =>
      norm360(target - current + 540) - 180;

  /// Verilen konumdan Kâbe'ye gerçek kuzeye göre başlangıç açısı (0..360).
  static double bearing(double lat, double lon) {
    final p1 = toRad(lat);
    final p2 = toRad(kaabaLat);
    final dl = toRad(kaabaLon - lon);
    final y = math.sin(dl) * math.cos(p2);
    final x = math.cos(p1) * math.sin(p2) -
        math.sin(p1) * math.cos(p2) * math.cos(dl);
    return norm360(toDeg(math.atan2(y, x)));
  }
}
