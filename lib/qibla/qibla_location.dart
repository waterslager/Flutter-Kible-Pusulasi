import 'package:geolocator/geolocator.dart';

class QiblaLocation {
  const QiblaLocation(this.lat, this.lon, [this.altitude = 0]);
  final double lat;
  final double lon;
  final double altitude;
}

/// Kullanıcıya gösterilecek Türkçe mesajı taşıyan hata.
class QiblaException implements Exception {
  const QiblaException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Konum sağlayıcı. ANA PROJEYE ENTEGRASYONDA kendi şehir/konum kaynağınızı verin:
///   QiblaController(locationProvider: () async => QiblaLocation(enlem, boylam));
typedef QiblaLocationProvider = Future<QiblaLocation> Function();

/// Varsayılan: cihaz GPS'i (geolocator).
Future<QiblaLocation> geolocatorLocationProvider() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const QiblaException('Konum alınamadı. Konum servisini açıp tekrar deneyin.');
  }
  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied) {
    perm = await Geolocator.requestPermission();
  }
  if (perm == LocationPermission.denied ||
      perm == LocationPermission.deniedForever) {
    throw const QiblaException('Konum izni reddedildi. Uygulama ayarlarından izin verin.');
  }

  // Kıble açısı birkaç km'de neredeyse değişmez: taze bir son bilinen konum varsa beklemeden kullan.
  try {
    final last = await Geolocator.getLastKnownPosition();
    if (last != null &&
        DateTime.now().difference(last.timestamp).inHours < 6) {
      return QiblaLocation(last.latitude, last.longitude, last.altitude);
    }
  } catch (_) {}

  Position? pos;
  try {
    pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );
  } catch (_) {
    try {
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } catch (_) {
      pos = await Geolocator.getLastKnownPosition();
    }
  }
  if (pos == null) {
    throw const QiblaException('Konum alınamadı. Konum servisini açıp tekrar deneyin.');
  }
  return QiblaLocation(pos.latitude, pos.longitude, pos.altitude);
}
