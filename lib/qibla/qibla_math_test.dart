import 'package:flutter_test/flutter_test.dart';
import 'package:pusulasi/qibla/heading_filter.dart';
import 'package:pusulasi/qibla/qibla_math.dart';

void main() {
  test('İstanbul (Kadıköy) için kıble açısı ≈ 152°', () {
    expect(QiblaMath.bearing(40.9956, 29.1494), closeTo(152.0, 0.3));
  });

  test('angleDiff en kısa yönü verir', () {
    expect(QiblaMath.angleDiff(10, 350), closeTo(20, 1e-9));
    expect(QiblaMath.angleDiff(350, 10), closeTo(-20, 1e-9));
    expect(QiblaMath.angleDiff(151.9, 291.1), closeTo(-139.2, 1e-9)); // "Sola dön 139°"
  });

  test('filtre 359→1 geçişinde sıçramaz', () {
    final f = HeadingFilter()..feed(359, 0);
    f.feed(1, 20);
    expect(QiblaMath.angleDiff(f.value!, 359).abs(), lessThan(3));
  });
}
