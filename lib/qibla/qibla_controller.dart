import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:true_compass/true_compass.dart' show MagneticDeclination;
import 'package:wakelock_plus/wakelock_plus.dart';

import 'heading_filter.dart';
import 'qibla_config.dart';
import 'qibla_location.dart';
import 'qibla_math.dart';
import 'qibla_haptics.dart';

enum QiblaPhase { idle, starting, running }

/// Pusulanın tüm mantığı (sensör, filtre, hizalanma, titreşim).
/// Arayüzden bağımsızdır: QiblaPage de, ana projedeki başka bir ekran da kullanabilir.
class QiblaController extends ChangeNotifier {
  QiblaController({QiblaLocationProvider? locationProvider})
      : _locationProvider = locationProvider ?? geolocatorLocationProvider {
    _loadPrefs();
  }

  static const _prefVib = 'kible.vib';

  final QiblaLocationProvider _locationProvider;
  final HeadingFilter _filter = HeadingFilter();
  final Stopwatch _clock = Stopwatch()..start();

  /// Pusula çizimi her karede buna bakar; metin/arayüz ise yalnızca değer değişince yenilenir.
  final ValueNotifier<int> repaint = ValueNotifier<int>(0);

  QiblaPhase _phase = QiblaPhase.idle;
  double? _qibla;
  double _declination = 0;
  bool _flat = true;
  bool _vibrationEnabled = true;
  bool _calibrationLow = false;
  bool _fieldWarning = false;
  double _fieldEma = 0; // µT, yumuşatılmış alan şiddeti
  double _fieldBadSince = -1; // ms
  bool _retry = false;
  bool _warn = false; // kalıcı uyarı varsa durum metni silinmez
  bool _paused = false;
  bool _disposed = false;
  String _status = 'Sensör başlatılmayı bekliyor.';
  bool _statusIsError = false;

  StreamSubscription<CompassEvent>? _compassSub;
  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<MagnetometerEvent>? _magSub;
  Timer? _sensorTimer;

  // Kare başına hesaplanan değerler
  double _heading = 0;
  double _diff = 0;
  double _needleAngle = 0;
  double _northAngle = 0;
  double _popLevel = 0;
  double _popScale = 1;
  double _popPhase0 = 0;
  bool _aligned = false;
  double _alignedSince = 0;
  bool _buzzedThisEntry = false;
  double _lastBuzz = -1e9;

  // Arayüzde en son gösterilen değerler (gereksiz yeniden çizimi önler)
  int _uiTenth = -1;
  int _uiDiff = -1;
  bool _uiRight = false;

  // ---- Arayüzün okuduğu değerler ----
  QiblaPhase get phase => _phase;
  double? get qibla => _qibla;
  bool get hasReading => _filter.hasValue && _qibla != null;
  double get heading => _heading;
  double get diff => _diff; // + → sağa dön
  double get needleAngle => _needleAngle;
  double get northAngle => _northAngle;
  double get popScale => _popScale;
  bool get aligned => _aligned;
  bool get calibrationLow => _calibrationLow;

  /// Yakında güçlü mıknatıs/metal var (alan şiddeti normal 25–65 µT dışında).
  bool get fieldWarning => _fieldWarning;
  bool get vibrationEnabled => _vibrationEnabled;
  bool get retry => _retry;
  String get status => _status;
  bool get statusIsError => _statusIsError;

  QiblaVisualState get visualState => !hasReading
      ? QiblaVisualState.idle
      : (_aligned ? QiblaVisualState.ok : QiblaVisualState.bad);

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
    repaint.value++;
  }

  // ---- Tercihler ----
  Future<void> _loadPrefs() async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getBool(_prefVib);
      if (v != null) {
        _vibrationEnabled = v;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> setVibrationEnabled(bool v) async {
    _vibrationEnabled = v;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_prefVib, v);
    } catch (_) {}
  }

  void _setStatus(String msg, {bool error = false}) {
    _status = msg;
    _statusIsError = error;
  }

  // ---- Başlat / durdur ----
  Future<void> start() async {
    if (_phase != QiblaPhase.idle) return;
    _phase = QiblaPhase.starting;
    _warn = false;
    _retry = false;
    _sensorTimer?.cancel();
    _filter.reset();
    _aligned = false;
    _popLevel = 0;
    _setStatus('İzinler ve konum bekleniyor…');
    notifyListeners();

    try {
      final loc = await _locationProvider();
      _qibla = QiblaMath.bearing(loc.lat, loc.lon);
      await _loadDeclination(loc);
      _subscribeSensors();

      _phase = QiblaPhase.running;
      _paused = false;
      _enableWakelock(true);

      if (!_filter.hasValue) {
        if (!_warn) {
          _setStatus('Sensör bekleniyor… telefonu hafifçe hareket ettirin.');
        }
        _sensorTimer = Timer(
          Duration(milliseconds: QiblaConfig.sensorTimeoutMs.toInt()),
          _onSensorTimeout,
        );
      }
      notifyListeners();
    } on QiblaException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('Başlatılamadı.');
    }
  }

  void _fail(String message) {
    _cancelSensors();
    _enableWakelock(false);
    _phase = QiblaPhase.idle;
    _retry = true;
    _setStatus(message, error: true);
    notifyListeners();
  }

  void _onSensorTimeout() {
    _sensorTimer = null;
    if (_filter.hasValue) return;
    _fail('Sensör verisi alınamadı. Cihazın pusula sensörünü ve izinleri kontrol edin.');
  }

  /// Manyetik sapma: WMM2025 modeli saf Dart ile cihaz üzerinde hesaplanır (yerel kod yok).
  Future<void> _loadDeclination(QiblaLocation loc) async {
    _declination = 0;
    try {
      final d = MagneticDeclination.at(latitude: loc.lat, longitude: loc.lon);
      if (d.isFinite) {
        _declination = d;
        return;
      }
      throw StateError('geçersiz sapma');
    } catch (_) {
      _warn = true;
      _setStatus('Manyetik sapma alınamadı; yön birkaç derece kayık olabilir.',
          error: true);
    }
  }

  void _subscribeSensors() {
    final stream = FlutterCompass.events;
    if (stream == null) {
      throw const QiblaException('Bu cihazda pusula sensörü yok.');
    }
    _compassSub?.cancel();
    _compassSub = stream.listen(
      _onCompass,
      onError: (_) {
        if (!_filter.hasValue) _fail('Sensör verisi alınamadı.');
      },
    );

    // Telefonun yatay mı dik mi tutulduğunu anlamak için (yön kaynağı değişir).
    _accelSub?.cancel();
    try {
      _accelSub = accelerometerEventStream(
        samplingPeriod: SensorInterval.uiInterval,
      ).listen(_onAccel, onError: (_) {});
    } catch (_) {
      // ivmeölçer yoksa yatay varsayılır
    }

    // Manyetik alan şiddeti: yalnızca uyarı için (yön hesabını etkilemez).
    _magSub?.cancel();
    try {
      _magSub = magnetometerEventStream(
        samplingPeriod: SensorInterval.uiInterval,
      ).listen(_onMag, onError: (_) {});
    } catch (_) {}
  }

  void _cancelSensors() {
    _compassSub?.cancel();
    _compassSub = null;
    _accelSub?.cancel();
    _accelSub = null;
    _magSub?.cancel();
    _magSub = null;
    _sensorTimer?.cancel();
    _sensorTimer = null;
  }

  void stop({bool notify = true}) {
    _cancelSensors();
    _enableWakelock(false);
    _filter.reset(); // bayat okuma ekranda kalmasın
    _aligned = false;
    _popLevel = 0;
    _popScale = 1;
    _phase = QiblaPhase.idle;
    _paused = false;
    if (notify) notifyListeners();
  }

  /// Uygulama arka plana gidince pil için sensörleri bırak.
  void pauseSensors() {
    if (_phase != QiblaPhase.running || _paused) return;
    _paused = true;
    _cancelSensors();
    _enableWakelock(false);
  }

  void resumeSensors() {
    if (!_paused) return;
    _paused = false;
    try {
      _subscribeSensors();
      _enableWakelock(true);
    } catch (_) {
      _fail('Sensör yeniden başlatılamadı.');
    }
  }

  void _enableWakelock(bool on) {
    try {
      on ? WakelockPlus.enable() : WakelockPlus.disable();
    } catch (_) {}
  }

  // ---- Sensör olayları ----
  void _onAccel(AccelerometerEvent e) {
    final g = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    if (g < 1) return;
    final zUp = (e.z / g).abs();
    if (_flat && zUp < QiblaConfig.flatExit) {
      _flat = false;
    } else if (!_flat && zUp > QiblaConfig.flatEnter) {
      _flat = true;
    }
  }

  void _onMag(MagnetometerEvent e) {
    final m = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    if (m <= 0 || m.isNaN) return;
    _fieldEma = _fieldEma == 0 ? m : _fieldEma * 0.9 + m * 0.1;
    final now = _clock.elapsedMicroseconds / 1000.0;
    final bad = _fieldEma < 18 || _fieldEma > 75;
    var warn = _fieldWarning;
    if (bad) {
      if (_fieldBadSince < 0) _fieldBadSince = now;
      if (now - _fieldBadSince > 1500) warn = true; // 1,5 sn sürerse uyar
    } else {
      _fieldBadSince = -1;
      if (_fieldEma > 22 && _fieldEma < 70) warn = false; // histerezis
    }
    if (warn != _fieldWarning) {
      _fieldWarning = warn;
      notifyListeners();
    }
  }

  void _onCompass(CompassEvent e) {
    // Yatayken ekranın üst kenarı, dikken arka yüzün baktığı yön.
    final raw = _flat ? e.heading : (e.headingForCameraMode ?? e.heading);
    if (raw == null || raw.isNaN || raw.isInfinite) return;

    final low = e.accuracy != null &&
        e.accuracy!.isFinite &&
        e.accuracy! > QiblaConfig.calibrationWarnDeg;
    if (low != _calibrationLow) {
      _calibrationLow = low;
      notifyListeners();
    }

    final first = _filter.feed(QiblaMath.norm360(raw), _clock.elapsedMicroseconds / 1000.0);
    if (first) {
      _sensorTimer?.cancel();
      _sensorTimer = null;
      if (!_warn) _setStatus('');
      notifyListeners();
    }
  }

  // ---- Test modu (sensörsüz) ----
  void startDemo({double lat = 40.9956, double lon = 29.1494}) {
    _qibla = QiblaMath.bearing(lat, lon);
    _phase = QiblaPhase.running;
    _setStatus('');
    _filter.feed(100, _clock.elapsedMicroseconds / 1000.0);
    notifyListeners();
  }

  void demoFeed(double heading) =>
      _filter.feed(heading, _clock.elapsedMicroseconds / 1000.0);

  // ---- Kare başına (Ticker'dan çağrılır) ----
  void tick(double nowMs) {
    if (_disposed) return;
    final s = _filter.value;
    final q = _qibla;
    if (s == null || q == null) return;

    final u = s + _declination; // gerçek kuzeye göre yön
    _heading = QiblaMath.norm360(u);
    _diff = QiblaMath.angleDiff(q, _heading);
    final abs = _diff.abs();
    _needleAngle = q - u;
    _northAngle = u;

    final was = _aligned;
    _aligned = was ? abs <= QiblaConfig.alignExit : abs <= QiblaConfig.alignEnter;

    if (_aligned) {
      if (!was) {
        _alignedSince = nowMs;
        _buzzedThisEntry = false;
        _popPhase0 = nowMs;
      }
      if (!_buzzedThisEntry && nowMs - _alignedSince >= QiblaConfig.dwellMs) {
        _buzzedThisEntry = true;
        _alertUser(nowMs);
      }
    }

    // Kâbe halkası: yönündeyken yavaşça ileri-geri (yumuşak başlar ve biter).
    _popLevel += ((_aligned ? 1 : 0) - _popLevel) * 0.06;
    final ph = (nowMs - _popPhase0) / QiblaConfig.popPeriodMs * math.pi * 2;
    _popScale = 1 + QiblaConfig.popAmount * _popLevel * math.sin(ph);

    // Kadran her karede çizilir; metinler yalnızca görünen değer değişince.
    final tenth = (_heading * 10).round();
    final diffInt = abs.round();
    final right = _diff > 0;
    if (tenth != _uiTenth ||
        diffInt != _uiDiff ||
        right != _uiRight ||
        was != _aligned) {
      _uiTenth = tenth;
      _uiDiff = diffInt;
      _uiRight = right;
      notifyListeners(); // arayüz + kadran
    } else {
      repaint.value++; // yalnızca kadran
    }
  }

  void _alertUser(double nowMs) {
    if (nowMs - _lastBuzz < QiblaConfig.buzzCooldownMs) return;
    _lastBuzz = nowMs;
    if (_vibrationEnabled) QiblaHaptics.vibrate(QiblaConfig.buzzMs);
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelSensors();
    _enableWakelock(false);
    repaint.dispose();
    super.dispose();
  }
}
